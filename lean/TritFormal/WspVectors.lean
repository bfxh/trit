/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply`）
-/
import TritFormal.WspCore

namespace WspVectors

open WTrit

/-- 一条 `SetTrit` + 一条 `SetBias` 的 Rust 侧结果。`none` 表示越界被拒。 -/
structure Case where
  /-- 用例名。 -/
  name : String
  /-- 行数。 -/
  rows : Nat
  /-- 列数。 -/
  cols : Nat
  /-- 权重，行主序。 -/
  w : List WTrit
  /-- 偏置。 -/
  b : List WTrit
  /-- 权重行号。 -/
  row : Nat
  /-- 权重列号。 -/
  col : Nat
  /-- 目标权重。 -/
  to : WTrit
  /-- Rust 侧写权重后的整层权重。 -/
  expectedW : Option (List WTrit)
  /-- 偏置行号。 -/
  biasRow : Nat
  /-- 目标偏置。 -/
  biasTo : WTrit
  /-- Rust 侧写偏置后的整层偏置。 -/
  expectedB : Option (List WTrit)
  deriving DecidableEq, Repr

/-- Lean 模型重算，与 Rust 期望逐字段比。 -/
def Case.agree (c : Case) : Bool :=
  let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b }
  (c.expectedW == (L.setTrit c.row c.col c.to).map (fun L' => L'.w)) &&
  (c.expectedB == (L.setBias c.biasRow c.biasTo).map (fun L' => L'.b))

/-- Rust 侧 `Trit::sign_of` 的整数读数：`(输入, 输出的 i8)`。 -/
def signCases : List (Int × Int) := [
(-9, -1), (-1, -1), (0, 0), (1, 1), (4, 1), (127, 1), (-128, -1)]

/-- Rust 侧跑出来的用例。 -/
def cases : List Case := [
  { name := "set_trit_corner", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 0, col := 0, to := .pos,
    expectedW := some [.pos, .zero, .pos, .pos, .neg, .zero],
    biasRow := 0, biasTo := .neg, expectedB := some [.neg, .pos] },
  { name := "set_trit_inner", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 1, col := 2, to := .neg,
    expectedW := some [.neg, .zero, .pos, .pos, .neg, .neg],
    biasRow := 1, biasTo := .zero, expectedB := some [.zero, .zero] },
  { name := "set_trit_col_oob", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 0, col := 3, to := .pos,
    expectedW := none,
    biasRow := 0, biasTo := .pos, expectedB := some [.pos, .pos] },
  { name := "set_trit_row_oob", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 2, col := 0, to := .pos,
    expectedW := none,
    biasRow := 2, biasTo := .pos, expectedB := none },
  { name := "set_trit_narrow", rows := 3, cols := 1, w := [.pos, .neg, .zero], b := [.neg, .zero, .pos],
    row := 2, col := 0, to := .pos,
    expectedW := some [.pos, .neg, .pos],
    biasRow := 0, biasTo := .pos, expectedB := some [.pos, .zero, .pos] }

]

/-- 模型与 Rust 向量逐条一致：`decide` 穷举这些有限用例。 -/
theorem vectors_agree : cases.all Case.agree = true := by decide

/-- `signOf` 的整数读数与 Rust `sign_of` 一致。 -/
theorem sign_agree :
    signCases.all (fun (n, r) => WTrit.toInt (WTrit.signOf n) == r) = true := by
  decide

end WspVectors
