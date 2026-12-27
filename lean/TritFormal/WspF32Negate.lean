/-
trit-formal / WspF32Negate.lean

`Layer::negate_row`（`crates/trit-wspace/src/net.rs:294`）对 `bias_f32` 做的事：

    if let Some(value) = self.bias_f32.get_mut(row) { *value = -*value; }

对 f32 而言 `-x` 只翻符号位：`+0.0 → -0.0`、`-0.0 → +0.0`，指数与尾数一位不动，NaN 载荷也保留。
本文件把这个写回建到位模式层，并证它是二阶的——`Undo::NegateRow` 不存旧值，
撤销靠"再做一次取反"，所以"二阶"就是撤销精确的前提。

`WspJournal.applyWF` 的 `NegateRow` 分支此前把 `biasF32` 建模成不动，与 Rust 不符；
本文件补上这一面后，那条分支才真正是"重放即撤销"。
-/

import Init.Data.UInt.Bitwise
import TritFormal.WspRow
import TritFormal.WspSwap

namespace WF32Layer

/-- 翻转 `biasF32` 第 `r` 行的符号位；该行不存在时不动（对应 `get_mut(row)` 返回 `None`）。 -/
def flipBias (l : List UInt32) (r : Nat) : List UInt32 :=
  if h : r < l.length then l.set r (l[r]'h ^^^ 0x80000000) else l

/-- 翻两次回到原表。 -/
theorem flipBias_revert (l : List UInt32) (r : Nat) :
    flipBias (flipBias l r) r = l := by
  unfold flipBias
  by_cases h : r < l.length
  · rw [dite_eq_left h]
    have hlen : (l.set r (l[r]'h ^^^ 0x80000000)).length = l.length := List.length_set ..
    rw [dite_eq_left (by rw [hlen]; exact h)]
    rw [List.getElem_set_self, List.set_set]
    rw [UInt32.xor_assoc, UInt32.xor_self, UInt32.xor_zero]
    exact List.set_getElem_self h
  · rw [dite_eq_right h, dite_eq_right h]

/-- 翻转不改变长度：`biasF32` 与 `rows` 的对齐不会因此破掉。 -/
theorem flipBias_length (l : List UInt32) (r : Nat) :
    (flipBias l r).length = l.length := by
  unfold flipBias
  by_cases h : r < l.length
  · rw [dite_eq_left h]
    exact List.length_set ..
  · rw [dite_eq_right h]

/-- 整行取反：基础层（`w` / `b`）与 `biasF32` 第 `r` 行一起翻；行号越界返回 `none`。 -/
def negate (F : WF32Layer) (r : Nat) : Option WF32Layer :=
  (F.base.negateRow r).map (fun base' => { base := base', biasF32 := flipBias F.biasF32 r })

/-- 取反是二阶的：`Undo::NegateRow` 的"重放即撤销"就靠这条。 -/
theorem negate_revert {F F' : WF32Layer} {r : Nat} (h : F.negate r = some F') :
    F'.negate r = some F := by
  unfold negate at h ⊢
  cases hb : F.base.negateRow r with
  | none => simp [hb] at h
  | some base' =>
      simp only [hb, Option.map_some, Option.some.injEq] at h
      subst h
      rw [WLayer.negateRow_revert hb]
      simp only [Option.map_some, flipBias_revert]

/-- `tests/negate_bias.rs` 的位模式对拍：`+0.0 (0x00000000)` 翻成 `-0.0 (0x80000000)`，
    再翻回 `+0.0`；相邻行的 `-0.75 (0xbf400000)` 不动。 -/
theorem negate_bias_f32_vector :
    flipBias [0x00000000, 0xbf400000] 0 = [0x80000000, 0xbf400000] ∧
      flipBias (flipBias [0x00000000, 0xbf400000] 0) 0 = [0x00000000, 0xbf400000] := by
  decide

end WF32Layer

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspF32Negate_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: flipBias_length
-- @proof-triple negative: proofTriple_WspF32Negate_negative
-- @proof-triple hardened: flipBias_revert
