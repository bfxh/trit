import TritFormal.WSPGaugeDsl

open TritFormal.WSP
open TritFormal.WSP.GaugeDsl

/-!
# 结构级 gauge 规则差分锚点（Lean 侧）

前半段是固定 XOR 网上的 6 条规则；中段在固定三层网上枚举所有合法的
`swap-adjacent-row` / `negate-row` / `set-scale` 位置，并加 3 条 `seq`
组合；末段是 `normalize_rule` 在同一张三层网上生成的规范化序列，最后是
`canonicalize` 的固定最小代表。输出 `RULE` / `CASE` 行，Rust 侧
`crates/trit-wspace/examples/gauge_rule_dump.rs` 输出同一格式；
`scripts/wsp_gauge_align.py` 只做逐行字符串比较，不放前向逻辑。

这不是任意网络的正确性证明；任意网络的前向不变由
`WSPGaugeDsl.GaugeRule.forward_eq` 在 Lean 里证明，本文件只提供
可执行实现的固定读数。
-/

namespace GaugeDump

def trits : List Trit := [.False, .Unknown, .True]

def allInputs2 : List (List Trit) :=
  trits.flatMap fun a => trits.map fun b => [a, b]

def allInputs3 : List (List Trit) :=
  trits.flatMap fun a =>
    trits.flatMap fun b =>
      trits.map fun c => [a, b, c]

def tritChar : Trit → Char
  | .False => '-'
  | .Unknown => '0'
  | .True => '+'

def encode (xs : List Trit) : String :=
  String.ofList (xs.map tritChar)

def fixedRules : List (String × GaugeRule) :=
  [ ("swap-adjacent 0", .swapAdjacent 0),
    ("swap-adjacent-row 0 0", .swapAdjacentRow 0 0),
    ("negate-row 0 0", .negateRow 0 0),
    ("set-scale 0 0 2.5", .setScale 0 0 (5 / 2 : Rat)),
    ("seq (swap-adjacent 0) (negate-row 0 0)",
      .seq (.swapAdjacent 0) (.negateRow 0 0)),
    ("seq (seq (swap-adjacent 0) (negate-row 0 0)) (set-scale 0 0 2.5)",
      .seq (.seq (.swapAdjacent 0) (.negateRow 0 0))
        (.setScale 0 0 (5 / 2 : Rat))) ]

def threeLayer0 : Layer where
  rows := 3
  cols := 3
  w := [[.False, .Unknown, .True],
        [.Unknown, .True, .False],
        [.True, .False, .Unknown]]
  b := [.Unknown, .False, .True]
  s := [1, 1, 1]

def threeLayer1 : Layer where
  rows := 2
  cols := 3
  w := [[.True, .False, .Unknown],
        [.False, .Unknown, .True]]
  b := [.True, .Unknown]
  s := [1, 1]

def threeLayer2 : Layer where
  rows := 1
  cols := 2
  w := [[.True, .False]]
  b := [.Unknown]
  s := [1]

def threeNet : Net where
  layers := [threeLayer0, threeLayer1, threeLayer2]

/-- Rust `canonicalize` 在 `threeNet` 上的最小代表，用于固定表示唯一性锚点。 -/
def canonicalLayer0 : Layer where
  rows := 3
  cols := 3
  w := [[.False, .Unknown, .True],
        [.False, .True, .Unknown],
        [.Unknown, .False, .True]]
  b := [.Unknown, .False, .True]
  s := [1, 1, 1]

def canonicalLayer1 : Layer where
  rows := 2
  cols := 3
  w := [[.False, .False, .Unknown],
        [.False, .Unknown, .False]]
  b := [.Unknown, .False]
  s := [1, 1]

def canonicalLayer2 : Layer where
  rows := 1
  cols := 2
  w := [[.False, .False]]
  b := [.Unknown]
  s := [1]

def canonicalNet : Net where
  layers := [canonicalLayer0, canonicalLayer1, canonicalLayer2]

def swapRules : List (String × GaugeRule) :=
  [ ("swap-adjacent 0", GaugeRule.swapAdjacent 0) ]

def swapRules1 : List (String × GaugeRule) :=
  [ ("swap-adjacent 1", GaugeRule.swapAdjacent 1) ]

def swapRowRules0 : List (String × GaugeRule) :=
  (List.range 2).map fun r =>
    (s!"swap-adjacent-row 0 {r}", GaugeRule.swapAdjacentRow 0 r)

def negateRules0 : List (String × GaugeRule) :=
  (List.range 3).map fun r =>
    (s!"negate-row 0 {r}", GaugeRule.negateRow 0 r)

def scaleRules0 : List (String × GaugeRule) :=
  (List.range 3).map fun r =>
    (s!"set-scale 0 {r} 2.5", GaugeRule.setScale 0 r (5 / 2 : Rat))

def swapRowRules1 : List (String × GaugeRule) :=
  [ ("swap-adjacent-row 1 0", GaugeRule.swapAdjacentRow 1 0) ]

def negateRules1 : List (String × GaugeRule) :=
  (List.range 2).map fun r =>
    (s!"negate-row 1 {r}", GaugeRule.negateRow 1 r)

def scaleRules1 : List (String × GaugeRule) :=
  (List.range 2).map fun r =>
    (s!"set-scale 1 {r} 0.5", GaugeRule.setScale 1 r (1 / 2 : Rat))

def seqRules : List (String × GaugeRule) :=
  [ ("seq (swap-adjacent-row 0 1) (negate-row 0 2)",
      GaugeRule.seq (GaugeRule.swapAdjacentRow 0 1) (GaugeRule.negateRow 0 2)),
    ("seq (negate-row 0 0) (set-scale 0 1 0.5)",
      GaugeRule.seq (GaugeRule.negateRow 0 0)
        (GaugeRule.setScale 0 1 (1 / 2 : Rat))),
    ("seq (swap-adjacent 1) (negate-row 1 0)",
      GaugeRule.seq (GaugeRule.swapAdjacent 1) (GaugeRule.negateRow 1 0)) ]

def sweepRules : List (String × GaugeRule) :=
  swapRules ++ swapRowRules0 ++ negateRules0 ++ scaleRules0
    ++ swapRules1 ++ swapRowRules1 ++ negateRules1 ++ scaleRules1 ++ seqRules

/-- `normalize_rule` 在固定三层网上生成的规范化序列。 -/
def normalizeRule : GaugeRule :=
  .seq
    (.seq
      (.seq
        (.seq (.negateRow 0 0) (.swapAdjacentRow 0 0))
        (.swapAdjacentRow 0 1))
      (.negateRow 1 0))
    (.swapAdjacentRow 1 0)

def normalizeRules : List (String × GaugeRule) :=
  [ ("seq (seq (seq (seq (negate-row 0 0) (swap-adjacent-row 0 0)) (swap-adjacent-row 0 1)) (negate-row 1 0)) (swap-adjacent-row 1 0)",
      normalizeRule) ]

def dumpRules (net : Net) (inputs : List (List Trit))
    (rules : List (String × GaugeRule)) : IO Unit := do
  for (text, rule) in rules do
    IO.println s!"RULE {text}"
    let applied := rule.apply net
    for input in inputs do
      IO.println s!"CASE {encode input} {encode (Net.forward applied input)}"

def dumpNet (net : Net) (inputs : List (List Trit)) (text : String) : IO Unit := do
  IO.println s!"RULE {text}"
  for input in inputs do
    IO.println s!"CASE {encode input} {encode (Net.forward net input)}"

end GaugeDump

def main : IO Unit := do
  GaugeDump.dumpRules xorNet GaugeDump.allInputs2 GaugeDump.fixedRules
  GaugeDump.dumpRules GaugeDump.threeNet GaugeDump.allInputs3 GaugeDump.sweepRules
  GaugeDump.dumpRules GaugeDump.threeNet GaugeDump.allInputs3 GaugeDump.normalizeRules
  GaugeDump.dumpNet GaugeDump.canonicalNet GaugeDump.allInputs3 "canonical-net"
