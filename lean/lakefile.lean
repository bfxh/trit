import Lake
open Lake DSL

/-- trit-formal：主库三值语义与平衡三进制的 Lean 4 验证锚点。
零依赖、离线构建；与 `verus/`（trit-verified，Verus）互为独立第二证明系统。 -/
package «trit_formal»

/-- 收集源码树中所有 `import Init.*` 根模块（跳过 `.lake`/`.git`）。 -/
private partial def collectInitRoots (dir : System.FilePath) (acc : List String) :
    IO (List String) := do
  let mut out := acc
  for ent in ← System.FilePath.readDir dir do
    let p := ent.path
    if ← p.isDir then
      unless ent.fileName == ".lake" || ent.fileName == ".git" do
        out ← collectInitRoots p out
    else if ent.fileName.endsWith ".lean" then
      let text ← IO.FS.readFile p
      for rawLine in text.splitOn "\n" do
        let line := rawLine.replace "\r" ""
        let words := line.splitOn " "
        if words.head? == some "import" then
          for w in words.tail do
            if w.startsWith "Init." then
              out := w :: out
  pure out

/-- 沿工具链 `.ilean` 的 `directImports` 对 `Init.*` 根求传递闭包。 -/
private partial def initClosureGo (leanLibDir : System.FilePath) :
    List String → List String → IO (List String)
  | [], seen => pure seen
  | m :: rest, seen => do
    if seen.contains m then
      initClosureGo leanLibDir rest seen
    else
      let base := leanLibDir / System.FilePath.mk (m.replace "." "/")
      let ilean := System.FilePath.mk (base.toString ++ ".ilean")
      if !(← ilean.pathExists) then
        throw (IO.userError s!"missing Init ilean: {ilean}")
      let text ← IO.FS.readFile ilean
      let deps ← match Lean.Json.parse text with
        | .error e => throw (IO.userError s!"bad Init ilean {ilean}: {e}")
        | .ok j =>
          match j.getObj? with
          | .error e => throw (IO.userError s!"bad Init ilean {ilean}: {e}")
          | .ok o =>
            match o.get? "directImports" with
            | some (.arr xs) =>
              pure <| xs.toList.filterMap fun x =>
                match x.getArr? with
                | .ok a =>
                  match a[0]? with
                  | some (Lean.Json.str n) => if n != "Init" && n.startsWith "Init." then some n else none
                  | _ => none
                | .error _ => none
            | some _ => pure []
            | none => pure []
      initClosureGo leanLibDir (deps ++ rest) (m :: seen)

/-- 只镜像源码实际需要的 `Init` 模块闭包：优先硬链接，跨文件系统等情况退回普通文件复制。 -/
private def mirrorInitClosure (leanLibDir dst : System.FilePath) (mods : List String) :
    IO Unit := do
  let exts := [".olean", ".olean.server", ".olean.private", ".ir", ".ir.sig"]
  for m in mods do
    let rel := System.FilePath.mk (m.replace "." "/")
    let srcBase := leanLibDir / rel
    let dstBase := dst / rel
    for ext in exts do
      let src := System.FilePath.mk (srcBase.toString ++ ext)
      if ← src.pathExists then
        let dstPath := System.FilePath.mk (dstBase.toString ++ ext)
        match dstPath.parent with
        | some parent => IO.FS.createDirAll parent
        | none => pure ()
        try
          IO.FS.hardLink src dstPath
        catch _ =>
          IO.FS.writeBinFile dstPath (← IO.FS.readBinFile src)

/-- 生成精简 `Init.olean`：扫描源码中的 `import Init.*`，沿工具链 `.ilean` 求传递闭包，
只把这些 `Init` 子模块产物镜像到构建输出目录，再用 `lean/scripts/prelude_init.lean`
（显式导入所需 `Init.*` 子模块）生成本地 `Init.lean` 并编译覆盖默认 `Init` 聚合模块。
随后所有模块的隐式 `import Init` 只加载实际用到的部分，证明文本与内核检查完全不变。 -/
target preludeInit pkg : Unit := do
  let lean ← getLean
  let leanLibDir ← getLeanLibDir
  let leanPath ← getLeanPath
  let libDir := pkg.dir / ".lake" / "build" / "lib" / "lean"
  let irDir := pkg.dir / ".lake" / "build" / "ir"
  let srcFile := pkg.dir / "scripts" / "prelude_init.lean"
  let job ← Job.async do
    setTrace (← computeTrace (TextFilePath.mk srcFile))
    let olean := libDir / "Init.olean"
    let stampFile := libDir / "Init.stamp"
    let mirrorStampFile := libDir / "Init.mirror.stamp"
    let srcText ← IO.FS.readFile srcFile
    let toolchainStamp := s!"{leanLibDir}\n{← IO.FS.readFile (pkg.dir / "lean-toolchain")}"
    let stamp := s!"{toolchainStamp}\n{srcText}"
    IO.FS.createDirAll libDir
    IO.FS.createDirAll irDir
    let roots := (← collectInitRoots pkg.dir []).toArray.qsort (fun a b => a < b)
    let rootsKey := String.intercalate "\n" roots.toList
    let mirrorStamp := s!"{toolchainStamp}\n{rootsKey}"
    let mirrorReady ← if (← mirrorStampFile.pathExists) && (← (libDir / "Init" / "Prelude.olean").pathExists) then do
        pure ((← IO.FS.readFile mirrorStampFile) == mirrorStamp)
      else
        pure false
    unless mirrorReady do
      let closure ← initClosureGo leanLibDir roots.toList []
      if ← (libDir / "Init").pathExists then
        IO.FS.removeDirAll (libDir / "Init")
      mirrorInitClosure leanLibDir libDir closure
      IO.FS.writeFile mirrorStampFile mirrorStamp
    let upToDate ← if (← olean.pathExists) && (← stampFile.pathExists) then do
        pure ((← IO.FS.readFile stampFile) == stamp)
      else
        pure false
    unless upToDate do
      -- 源文件放在构建目录里编译，模块名才是 `Init`（路径相对编译根目录）。
      IO.FS.writeFile (libDir / "Init.lean") srcText
      proc {
        cmd := lean.toString
        args := #[
          "Init.lean",
          "-o", olean.toString,
          "-i", (libDir / "Init.ilean").toString,
          "-c", (irDir / "Init.c").toString
        ]
        cwd := some libDir
        env := #[("LEAN_PATH", leanPath.toString)]
      }
      -- 中间源文件不留在源码扫描面里；刷新只依赖 `Init.stamp` 与 `lean/scripts/prelude_init.lean`。
      IO.FS.removeFile (libDir / "Init.lean")
      IO.FS.writeFile stampFile stamp
  return job

/-- 库根模块 `TritFormal.lean`；子模块经 imports 传递编译。 -/
@[default_target]
lean_lib «TritFormal» where
  extraDepTargets := #[`preludeInit]
