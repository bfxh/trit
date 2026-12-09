import TritFormal.WSPGaugeDsl

open TritFormal.WSP
open TritFormal.WSP.GaugeDsl

/-!
# 结构级 gauge 规则差分锚点（Lean 侧）

固定 XOR 网、固定规则集，输出 `RULE` / `CASE` 行；Rust 侧
`crates/trit-wspace/examples/gauge_rule_dump.rs` 输出同一格式。
`scripts/wsp_gauge_align.py` 只做逐行字符串比较，不放前向逻辑。

这不是任意网络的正确性证明；任意网络的前向不变由
`WSPGaugeDsl.GaugeRule.forward_eq` 在 Lean 里证明，本文件只提供
可执行实现的固定读数。
-/

namespace GaugeDump

def trits : List Trit := [.False, .Unknown, .True]

def allInputs2 : List (List Trit) :=
  trits.flatMap fun a => trits.map fun b => [a, b]

def tritChar : Trit → Char
  | .False => '-'
  | .Unknown => '0'
  | .True => '+'

def encode (xs : List Trit) : String :=
  String.ofList (xs.map tritChar)

def rules : List (String × GaugeRule) :=
  [ ("swap-adjacent 0", .swapAdjacent 0),
    ("swap-adjacent-row 0 0", .swapAdjacentRow 0 0),
    ("negate-row 0 0", .negateRow 0 0),
    ("set-scale 0 0 2.5", .setScale 0 0 (5 / 2 : Rat)),
    ("seq (swap-adjacent 0) (negate-row 0 0)",
      .seq (.swapAdjacent 0) (.negateRow 0 0)),
    ("seq (seq (swap-adjacent 0) (negate-row 0 0)) (set-scale 0 0 2.5)",
      .seq (.seq (.swapAdjacent 0) (.negateRow 0 0))
        (.setScale 0 0 (5 / 2 : Rat))) ]

end GaugeDump

def main : IO Unit := do
  for (text, rule) in GaugeDump.rules do
    IO.println s!"RULE {text}"
    let applied := rule.apply xorNet
    for input in GaugeDump.allInputs2 do
      IO.println s!"CASE {GaugeDump.encode input} {GaugeDump.encode (Net.forward applied input)}"
