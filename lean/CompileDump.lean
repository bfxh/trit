import TritFormal.WSPLogicCompileAnyOut

open TritFormal.WSP
open TritFormal.WSP.Logic

/-!
# `compile` 权重转储（Lean 侧）

从 stdin 读一批 DFA 规格，按 `compile` 生成网络，输出逐层权重与偏置的整数流。
与 `benchmarks/wsp-internal-logic/src/bin/compile_dump.rs` 的输出逐 token 对齐；
`scripts/wsp_compile_refine.py` 负责生成语料并比对。

输入格式（空行忽略）：

```text
N
DFA k start maxLen
<accept 的 k 个 0/1 字符>
<k 行，每行两个目标状态：delta[q][0] delta[q][1]>
... 共 N 组
```

输出格式（每组）：

```text
<层数>
每层：
<rows> <cols>
<rows*cols 个权重整数，空格分隔>
<rows 个偏置整数，空格分隔>
```
-/

namespace CompileDump

def stripCR (s : String) : String :=
  String.ofList (s.toList.filter fun c => c ≠ '\r')

def tokens (s : String) : List String :=
  (stripCR s).splitOn " " |>.filter fun t => t ≠ ""

def parseDelta (n : Nat) (lines : List String) : Option (List (Nat × Nat)) :=
  match n, lines with
  | 0, _ => some []
  | n + 1, line :: rest => do
      let ts := tokens line
      match ts with
      | a :: b :: [] => do
          let x ← a.toNat?
          let y ← b.toNat?
          let tail ← parseDelta n rest
          pure ((x, y) :: tail)
      | _ => none
  | _, [] => none

def parseCase (lines : List String) : Option ((Dfa × Nat) × List String) :=
  match lines with
  | header :: acceptLine :: rest => do
      let ts := tokens header
      match ts with
      | op :: ks :: ss :: ms :: [] =>
          if op ≠ "DFA" then none else do
            let k ← ks.toNat?
            let start ← ss.toNat?
            let maxLen ← ms.toNat?
            let accept := acceptLine.toList.map (fun c => c == '1')
            let delta ← parseDelta k rest
            let d : Dfa := { start := start, accept := accept, delta := delta }
            pure ((d, maxLen), rest.drop k)
      | _ => none
  | _ => none

def parseAll : List String → Option (List (Dfa × Nat))
  | [] => none
  | first :: rest => do
      let n ← first.toNat?
      let rec go : Nat → List String → Option (List (Dfa × Nat))
        | 0, _ => some []
        | n + 1, ls => do
            let (c, rest) ← parseCase ls
            let cs ← go n rest
            pure (c :: cs)
      go n rest

def printCase (c : Dfa × Nat) : IO Unit := do
  let net := compile c.1 c.2
  IO.println s!"{net.layers.length}"
  for l in net.layers do
    IO.println s!"{Layer.rows l} {Layer.cols l}"
    IO.println (String.intercalate " " ((Layer.w l).flatten.map Trit.toInt |>.map toString))
    IO.println (String.intercalate " " ((Layer.b l).map Trit.toInt |>.map toString))

end CompileDump

def main : IO Unit := do
  let stdin ← IO.getStdin
  let s ← stdin.readToEnd
  let lines := s.splitOn "\n" |>.map CompileDump.stripCR |>.filter fun l => l ≠ ""
  match CompileDump.parseAll lines with
  | none =>
      IO.eprintln "compile_dump: 输入解析失败"
      IO.Process.exit 1
  | some cases =>
      for c in cases do
        CompileDump.printCase c
