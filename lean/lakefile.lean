import Lake
open Lake DSL

/-- trit-formal：主库三值语义与平衡三进制的 Lean 4 验证锚点。
零依赖、离线构建；与 `verus/`（trit-verified，Verus）互为独立第二证明系统。 -/
package «trit_formal»

/-- Lean 加载/编译导入模块需要这五种产物；只有 `.ilean`（IDE 索引）不镜像。 -/
private def isInitArtifact (name : String) : Bool :=
  name.endsWith ".olean" || name.endsWith ".olean.server" ||
    name.endsWith ".olean.private" || name.endsWith ".ir" || name.endsWith ".ir.sig"

/-- 把工具链 `Init/` 的所需产物镜像进构建目录：优先硬链接（同一文件系统时几乎零拷贝），
跨文件系统等情况退回普通文件复制。 -/
private partial def mirrorInitDir (src dst : System.FilePath) : IO Unit := do
  IO.FS.createDirAll dst
  for ent in ← System.FilePath.readDir src do
    let srcPath := ent.path
    let dstPath := dst / ent.fileName
    if ← srcPath.isDir then
      mirrorInitDir srcPath dstPath
    else if isInitArtifact ent.fileName then
      try
        IO.FS.hardLink srcPath dstPath
      catch _ =>
        IO.FS.writeBinFile dstPath (← IO.FS.readBinFile srcPath)

/-- 生成精简 `Init.olean`：把工具链的 `Init/` 子模块产物镜像到构建输出目录，
再用 `scripts/prelude_init.lean`（显式导入所需 `Init.*` 子模块）生成本地 `Init.lean`
并编译覆盖默认 `Init` 聚合模块。随后所有模块的隐式 `import Init` 只加载实际用到的
部分，证明文本与内核检查完全不变。 -/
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
    let mirrorReady ← if (← mirrorStampFile.pathExists) && (← (libDir / "Init" / "Prelude.olean").pathExists) then do
        pure ((← IO.FS.readFile mirrorStampFile) == toolchainStamp)
      else
        pure false
    unless mirrorReady do
      if ← (libDir / "Init").pathExists then
        IO.FS.removeDirAll (libDir / "Init")
      mirrorInitDir (leanLibDir / "Init") (libDir / "Init")
      IO.FS.writeFile mirrorStampFile toolchainStamp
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
      -- 中间源文件不留在源码扫描面里；刷新只依赖 `Init.stamp` 与 `scripts/prelude_init.lean`。
      IO.FS.removeFile (libDir / "Init.lean")
      IO.FS.writeFile stampFile stamp
  return job

/-- 库根模块 `TritFormal.lean`；子模块经 imports 传递编译。 -/
@[default_target]
lean_lib «TritFormal» where
  extraDepTargets := #[`preludeInit]
