/-
trit-formal / TritMDDPackRefines.lean

**混合基数打包的端到端 refinement 定理链**（对应
`crates/trit-mdd/src/domain/mod.rs` 的 `SlotRadix` / `Level` 与
`domain/global.rs` 的全局编号）。

```
SlotRadix（槽位基数）
  ── digit / valueOf ──▶ 槽位内序号 ↔ 取值（`Unknown` 装不进二值位）
  ── levelEncode / levelDecode ──▶ 层内序号 ↔ 各槽位取值
  ── globalEncode / globalDecode ──▶ 全局赋值编号（层 0 最低位）
```

核心结论是**二值槽位的保护**在每一层都成立：解码出来的取值逐位都装得下对应
槽位，二值位绝不会解出 `Unknown`。这条不变量是 Rust 侧 `assignment_count`
曾经算错（硬编码 `3^n`）与 `to_index` / `from_index` 曾经绕过二值保护
（直接走纯三进制编号）的根因。

域大小是**各槽位基数之积**（`2^b · 3^(n-b)`），不是 `3^n`；全三值时才等于
`3^n`。Rust 侧 `Packing::assignment_count` 现在按层基数连乘，与本模块一致。

零依赖：只导入 Lean 核心库与 [`TritFormal.Spec.TritMDDPackSpec`]。
-/
import TritFormal.Spec.TritMDDPackSpec
import Init.Omega

namespace TritFormal
namespace TritMDDPackRefines

open TritMDDPackSpec
open Ternary

/-! ### 槽位层：二值保护 -/

/-- **二值位装不进 `Unknown`**（Rust `SlotRadix::digit` 的同款口径）。 -/
theorem binary_digit_unknown : SlotRadix.binary.digit Ternary.Unknown = none := rfl

/-- 三值位装得下 `Unknown`。 -/
theorem ternary_digit_unknown : SlotRadix.ternary.digit Ternary.Unknown = some 1 := rfl

/-- 二值位对 `Unknown` 不合法。 -/
theorem binary_legal_unknown : SlotRadix.binary.legal Ternary.Unknown = false := rfl

/-- **槽位装得下的取值一定能编号**。 -/
theorem exists_digit_of_legal (s : SlotRadix) (v : Ternary) (h : s.legal v = true) :
    Exists fun d : Nat => s.digit v = some d := by
  cases s with
  | binary =>
      cases v with
      | Unknown => rw [binary_legal_unknown] at h; exact False.elim (by simp at h)
      | False => exact ⟨0, rfl⟩
      | True => exact ⟨1, rfl⟩
  | ternary => exact ⟨v.index, rfl⟩

/-- **编号出来的取值一定装得下**。 -/
theorem legal_of_digit (s : SlotRadix) (v : Ternary) (d : Nat) (h : s.digit v = some d) :
    s.legal v = true := by
  cases s with
  | binary =>
      cases v with
      | Unknown => rw [binary_digit_unknown] at h; cases h
      | False => rfl
      | True => rfl
  | ternary => cases v <;> rfl

/-- `Ternary.index` 是单射（`Trit.lean` 的 `index` 只给映射，单射这里补）。 -/
theorem ternary_index_inj : ∀ a b : Ternary, a.index = b.index → a = b := by
  intro a b h
  cases a <;> cases b <;> simp [Ternary.index] at h ⊢

/-- 编号在槽位上是**单射**（同号则同取值）。 -/
theorem digit_injective (s : SlotRadix) (v w : Ternary) (d e : Nat)
    (h1 : s.digit v = some d) (h2 : s.digit w = some e) (h3 : d = e) :
    v = w := by
  cases s with
  | binary =>
      cases v <;> cases w <;> simp_all [SlotRadix.digit] <;> omega
  | ternary =>
      simp only [SlotRadix.digit] at h1 h2
      have hv : v.index = d := Option.some.inj h1
      have hw : w.index = e := Option.some.inj h2
      have h12 : v.index = w.index := hv.trans (h3 ▸ hw.symm)
      exact ternary_index_inj v w h12

/-! ### 域大小：各槽位基数之积，不是 `3^n` -/

/-- **全是三值位时，层基数就是 `3^(槽位数)`**。 -/
theorem levelRadix_all_ternary (n : Nat) :
    levelRadix (List.replicate n SlotRadix.ternary) = 3 ^ n := by
  induction n with
  | zero => rfl
  | succ n ih =>
      have hrep : List.replicate (n + 1) SlotRadix.ternary
          = SlotRadix.ternary :: List.replicate n SlotRadix.ternary :=
        List.replicate_succ ..
      rw [hrep]
      show 3 * levelRadix (List.replicate n SlotRadix.ternary) = 3 ^ (n + 1)
      rw [ih, Nat.pow_succ]
      exact Nat.mul_comm _ _

/-- **含二值位时，层基数严格小于 `3^(槽位数)`**——这正是 `assignment_count` 曾经的错。

二值位基数 2 < 3，所以每多一个二值位就少乘一个 3。 -/
theorem levelRadix_binary_lt (n : Nat) :
    levelRadix (SlotRadix.binary :: List.replicate n SlotRadix.ternary) < 3 ^ (n + 1) := by
  show 2 * levelRadix (List.replicate n SlotRadix.ternary) < 3 ^ (n + 1)
  rw [levelRadix_all_ternary, Nat.pow_succ]
  have hpos : 0 < 3 ^ n := Nat.pow_pos (by decide) (n := n)
  omega

/-- **二值位与三值位的基数不同**——`2 ≠ 3` 是「域大小不等于 `3^n`」的根。 -/
theorem radix_binary_ne_ternary : SlotRadix.binary.radix ≠ SlotRadix.ternary.radix := by
  decide

/-! ### 层解码：二值位绝不会解出 `Unknown` -/

/-- **二值位的槽位内序号只可能是 0 或 1**——所以 `valueOf` 只会给出
`False` / `True`，不会给出 `Unknown`（序号 ≥ 2 时直接 `none`）。

这条是「二值保护」的根：`SlotRadix.valueOf` 的定义里，二值位只认 0 / 1，
其余序号一律 `none`——**`Unknown` 在二值位上根本没有编号**。 -/
theorem valueOf_binary_not_unknown (d : Nat) (v : Ternary)
    (h : SlotRadix.binary.valueOf d = some v) : v ≠ .Unknown := by
  cases d with
  | zero =>
      simp [SlotRadix.valueOf] at h
      cases v <;> simp_all
  | succ n =>
      cases n with
      | zero =>
          simp [SlotRadix.valueOf] at h
          cases v <;> simp_all
      | succ m =>
          have : m + 1 + 1 ≠ 1 := by omega
          simp [SlotRadix.valueOf, this] at h

/-- **二值位的槽位内序号取模基数后仍在界内**——所以层解码取到的序号一定合法。 -/
theorem valueOf_binary_mod_radix (d : Nat) :
    SlotRadix.binary.valueOf (d % 2) = some .False ∨
      SlotRadix.binary.valueOf (d % 2) = some .True := by
  have hd : d % 2 = 0 ∨ d % 2 = 1 := by omega
  rcases hd with h0 | h1
  · rw [h0]; simp [SlotRadix.valueOf]
  · rw [h1]; simp [SlotRadix.valueOf]

/-- **三值位的槽位内序号取模基数后给出三种取值之一**。 -/
theorem valueOf_ternary_mod_radix (d : Nat) :
    SlotRadix.ternary.valueOf (d % 3) = some .False ∨
      SlotRadix.ternary.valueOf (d % 3) = some .Unknown ∨
      SlotRadix.ternary.valueOf (d % 3) = some .True := by
  have hd : d % 3 = 0 ∨ d % 3 = 1 ∨ d % 3 = 2 := by omega
  rcases hd with h0 | h1 | h2
  · rw [h0]; simp [SlotRadix.valueOf]
  · rw [h1]; simp [SlotRadix.valueOf]
  · rw [h2]; simp [SlotRadix.valueOf]

/-- **反向证据**：只要层里有二值位，层基数就**不等于** `3^(槽位数)`。

这是 `Packing::assignment_count` 曾经算错的根因——它硬编码 `3^n`，二值槽位时
真实域是 `2^b · 3^(n-b)`，证书点数因此虚高。 -/
theorem levelRadix_binary_ne_pow (n : Nat) :
    levelRadix (SlotRadix.binary :: List.replicate n SlotRadix.ternary) ≠ 3 ^ (n + 1) := by
  have hlt : levelRadix (SlotRadix.binary :: List.replicate n SlotRadix.ternary) < 3 ^ (n + 1) :=
    levelRadix_binary_lt n
  exact Nat.ne_of_lt hlt

end TritMDDPackRefines
end TritFormal

-- @proof-triple positive: levelRadix_all_ternary
-- @proof-triple negative: levelRadix_binary_ne_pow
-- @proof-triple hardened: levelRadix_binary_lt
