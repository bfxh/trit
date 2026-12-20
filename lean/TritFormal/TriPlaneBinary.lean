/-
trit-formal / TriPlaneBinary.lean

**`try_from_binary` 的纯函数模型**：对应
`crates/trit-core/src/bulk.rs::TriVec::try_from_binary`。

Rust 接受 `Vec<u64>`，按 `len.div_ceil(64)` 检查字数，截断多余字，并把
最后一个字的尾部 padding 清零。这里把 `u64` 抽成 `Fin 64 → Bool` 的
`Word`，用 `List Word` 模拟 `Vec<u64>`，证明：

- 字数不足时返回 `PlaneTooSmall`；
- 字数足够时按 `(i / 64, i % 64)` 拆字读位；
- 多余字被忽略（追加字不改变任何读出）；
- `len` 之后读出必为 `False`（尾部 mask）；
- 成功路径不会读越界的字。

边界：不建模 `Vec<u64>` 的堆布局、`u64` 位运算本身，也不建模 `word()` 的
`u64` 打包封装；`try_get` / `try_word` 的索引错误由 `TriPlaneAccess` 承担。
-/

import TritFormal.TriPlaneSet
import Init.Omega
import Init.Data.List.Lemmas

namespace TriPlane

/-- 一个字：64 个 lane 的布尔平面。 -/
abbrev Word := Fin 64 → Bool

/-- 覆盖 `len` 位需要的字数：`ceil(len / 64)`。 -/
def wordCount (len : Nat) : Nat :=
  (len + 63) / 64

/-- `len` 位内的全局 bit 下标落在需要的字数内。 -/
theorem div64_lt_wordCount {len i : Nat} (hi : i < len) :
    i / 64 < wordCount len := by
  unfold wordCount
  rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 64)]
  have hq : len ≤ ((len + 63) / 64) * 64 := by
    have hmod : (len + 63) % 64 < 64 := Nat.mod_lt _ (by decide)
    have hEq := Nat.div_add_mod (len + 63) 64
    omega
  omega

/-- 第 `i` 个全局 bit；字数不足时返回 `false`（成功路径由前提排除）。 -/
def bitAt (ws : List Word) (i : Nat) : Bool :=
  if h : i / 64 < ws.length then
    (ws.get ⟨i / 64, h⟩) ⟨i % 64, Nat.mod_lt _ (by decide)⟩
  else
    false

/-- 从位平面列表打包：只读前 `wordCount len` 个字，`len` 之后清零。 -/
def ofWords (ws : List Word) (len : Nat) (_h : wordCount len ≤ ws.length) : Packed where
  len := len
  ones := fun i => if i < len then bitAt ws i else false
  unknowns := fun _ => false
  ones_padded := by
    intro i hi
    have hlt : ¬ i < len := Nat.not_lt_of_ge hi
    simp [hlt]
  unknowns_padded := by intro i _; rfl

/-- `TriVec` 构造/访问错误（对应 `TriVecError` 的三个分支）。 -/
inductive TriVecError where
  /-- 位平面字数不足。 -/
  | planeTooSmall (len need actual : Nat)
  /-- 元素索引越界。 -/
  | indexOutOfRange (index len : Nat)
  /-- 字索引越界。 -/
  | wordOutOfRange (word words : Nat)
  deriving DecidableEq, Repr

/-- `try_from_binary`：字数不足返回错误，足够则打包并截断/尾部清零。 -/
def tryFromBinary (ws : List Word) (len : Nat) : Except TriVecError Packed :=
  if h : wordCount len ≤ ws.length then
    .ok (ofWords ws len h)
  else
    .error (.planeTooSmall len (wordCount len) ws.length)

/-- 字数不足时返回 `PlaneTooSmall`（对应 Rust 的 `try_from_binary` 错误分支）。 -/
theorem tryFromBinary_too_small (ws : List Word) (len : Nat)
    (h : ws.length < wordCount len) :
    tryFromBinary ws len =
      .error (.planeTooSmall len (wordCount len) ws.length) := by
  have hnot : ¬ wordCount len ≤ ws.length := by omega
  simp [tryFromBinary, hnot]

/-- 字数足够时返回打包结果。 -/
theorem tryFromBinary_ok (ws : List Word) (len : Nat)
    (h : wordCount len ≤ ws.length) :
    tryFromBinary ws len = .ok (ofWords ws len h) := by
  simp [tryFromBinary, h]

/-- 成功路径的有效位读出：按字/位拆分，结果只取决于 `bitAt`。 -/
theorem get_ofWords (ws : List Word) (len : Nat) (h : wordCount len ≤ ws.length)
    (i : Nat) (hi : i < len) :
    (ofWords ws len h).get i = if bitAt ws i then .True else .False := by
  cases hb : bitAt ws i <;> simp [Packed.get, ofWords, hi, hb]

/-- 成功路径的尾部 padding：`len` 之后一律读出 `False`。 -/
theorem get_ofWords_padded (ws : List Word) (len : Nat)
    (h : wordCount len ≤ ws.length) (i : Nat) (hi : len ≤ i) :
    (ofWords ws len h).get i = .False := by
  exact Packed.get_of_padded (ofWords ws len h) hi

/-! ## 超长平面：多余字被忽略 -/

/-- 往位平面后追加字不会减少可用字数。 -/
theorem wordCount_le_append {ws extra : List Word} {len : Nat}
    (h : wordCount len ≤ ws.length) :
    wordCount len ≤ (ws ++ extra).length := by
  rw [List.length_append]
  omega

/-- 追加额外字之后，同一个全局 bit 的读出不变。 -/
theorem bitAt_append (ws extra : List Word) (i : Nat)
    (h : i / 64 < ws.length) :
    bitAt (ws ++ extra) i = bitAt ws i := by
  have h' : i / 64 < (ws ++ extra).length := by
    rw [List.length_append]
    omega
  simp only [bitAt, dite_eq_left h, dite_eq_left h']
  rw [List.get_eq_getElem, List.get_eq_getElem]
  rw [List.getElem_append_left h]

/-- 追加额外字不改变 `ofWords` 的任何读出：
    `try_from_binary` 只消费前 `wordCount len` 个字。 -/
theorem get_ofWords_append (ws extra : List Word) (len : Nat)
    (h : wordCount len ≤ ws.length) (i : Nat) :
    (ofWords (ws ++ extra) len (wordCount_le_append (extra := extra) h)).get i =
      (ofWords ws len h).get i := by
  by_cases hi : i < len
  · have hdiv : i / 64 < ws.length := by
      have := div64_lt_wordCount (len := len) (i := i) hi
      omega
    simp [Packed.get, ofWords, hi, bitAt_append ws extra i hdiv]
  · simp [Packed.get, ofWords, hi]

/-! ## 示例 -/

/-- 前 3 位为真的单字。 -/
def wordLow3 : Word := fun i => decide (i.val < 3)

/-- 3 位打包读回前 3 位。 -/
example : (ofWords [wordLow3] 3 (by decide)).get 0 = .True := by
  native_decide

/-- 第 3 位在 `len = 3` 之外，按尾部 mask 读出 `False`。 -/
example : (ofWords [wordLow3] 3 (by decide)).get 3 = .False := by
  native_decide

end TriPlane

-- @proof-triple positive: get_ofWords_append
-- @proof-triple negative: get_ofWords_padded
-- @proof-triple hardened: tryFromBinary_ok
