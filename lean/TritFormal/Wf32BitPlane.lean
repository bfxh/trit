/-
trit-formal / Wf32BitPlane.lean

**WF32 位平面解码语义**：把 `matmul_wf32*.wgsl` 里的两种三值权重编码形式化，并证明
「编码 → 解码」在合法 trit 上逐位还原、逐项点积相等；非法码（双导轨 `11` / 2-bit 码 `3`）
会被解码成 0，因而编码不是单射（负向定理），需要 `IsTrit` / `ValidCode` 前提才能得到加固后的 soundness。

- 双导轨（现有 `a_pos`/`a_neg`）：`val = bit(pos,b) - bit(neg,b)`。
- 2-bit 打包（`Wf32Packed` 内核）：`code = (w >>> 2b) & 3`，`val = (code & 1) - (code >>> 1)`。
- 字级：`encBits n f` 用按位或拼出 `n` 个位；`encBits_testBit` 证明第 `i<n` 位读出恰好是 `f i`。
-/
import Init.Omega

namespace Wf32BitPlane

/-- 用 `n` 个位拼一个机器字：`encBits n f = Σ_{i<n} f i · 2^i`（实现为按位或）。 -/
def encBits : Nat → (Nat → Bool) → Nat
  | 0, _ => 0
  | n + 1, f => encBits n f ||| (if f n then 1 <<< n else 0)

theorem encBits_lt (n : Nat) (f : Nat → Bool) : encBits n f < 2 ^ n := by
  induction n with
  | zero => simp [encBits]
  | succ n ih =>
    rw [encBits]
    refine Nat.or_lt_two_pow (Nat.lt_trans ih (Nat.pow_lt_pow_right (by decide) (Nat.lt_succ_self n))) ?_
    by_cases h : f n = true
    · simp only [h, ↓reduceIte, Nat.one_shiftLeft]
      exact Nat.pow_lt_pow_right (by decide) (Nat.lt_succ_self n)
    · simp only [h, Bool.false_eq_true, ↓reduceIte]
      exact Nat.two_pow_pos (n + 1)

theorem encBits_testBit (n : Nat) (f : Nat → Bool) {i : Nat} (hi : i < n) :
    (encBits n f).testBit i = f i := by
  induction n with
  | zero => omega
  | succ n ih =>
    rw [encBits, Nat.testBit_or]
    by_cases hin : i < n
    · have h1 : (encBits n f).testBit i = f i := ih hin
      have h2 : (if f n then 1 <<< n else 0).testBit i = false := by
        by_cases h : f n = true
        · simp only [h, ↓reduceIte, Nat.one_shiftLeft, Nat.testBit_two_pow]
          rw [decide_eq_false_iff_not]
          omega
        · simp only [h, Bool.false_eq_true, ↓reduceIte]
          exact Nat.zero_testBit i
      rw [h1, h2, Bool.or_false]
    · have hieq : i = n := by omega
      rw [hieq]
      have h1 : (encBits n f).testBit n = false := Nat.testBit_lt_two_pow (encBits_lt n f)
      have h2 : (if f n then 1 <<< n else 0).testBit n = f n := by
        cases h : f n
        · simp
        · simp [Nat.one_shiftLeft]
      rw [h1, h2, Bool.false_or]

/-- 一个位的双导轨对：`(pos, neg)`。合法编码不会两位同时为 1。 -/
abbrev Rail := Bool × Bool

/-- WGSL 双导轨解码：`f32(bit(ap,b)) - f32(bit(an,b))`。 -/
def decodeDual (r : Rail) : Int :=
  (if r.1 then 1 else 0) - (if r.2 then 1 else 0)

/-- WGSL 2-bit 打包码的直接解码：`code & 1 - code >>> 1`，`code ∈ {0,1,2,3}`。 -/
def decodePackedCode (c : Nat) : Int :=
  ((c &&& 1 : Nat) : Int) - ((c >>> 1 : Nat) : Int)

/-- 合法 trit：-1、0、+1。 -/
def IsTrit (t : Int) : Prop := t = -1 ∨ t = 0 ∨ t = 1

/-- 双导轨编码：+1 → (1,0)，-1 → (0,1)，其余 (0,0)。 -/
def encDual (t : Int) : Rail := (decide (t = 1), decide (t = -1))

/-- 2-bit 打包码：+1 → 1，-1 → 2，其余 0（保留 3，但编码器不产生它）。 -/
def codeOf (t : Int) : Nat := if t = 1 then 1 else if t = -1 then 2 else 0

/-- 解码器实际使用的合法码：只允许 0、1、2。 -/
def ValidCode (c : Nat) : Prop := c = 0 ∨ c = 1 ∨ c = 2

theorem decodeDual_enc (t : Int) (ht : IsTrit t) : decodeDual (encDual t) = t := by
  rcases ht with rfl | rfl | rfl <;> decide

theorem decodePackedCode_enc (t : Int) (ht : IsTrit t) : decodePackedCode (codeOf t) = t := by
  rcases ht with rfl | rfl | rfl <;> decide

/-- **2-bit 码合法性 soundness**：任何合法码都解成 +1 / 0 / -1，且与打包语义一致。 -/
theorem decodePackedCode_valid (c : Nat) (hc : ValidCode c) :
    decodePackedCode c = (if c = 1 then 1 else 0) - (if c = 2 then 1 else 0) := by
  rcases hc with rfl | rfl | rfl <;> decide

/-- **位平面字级还原**：由 32 个 bool 位拼出的字，读出第 `b<32` 位原样还原。 -/
theorem dualWord_decode (pos neg : Nat → Bool) (b : Nat) (hb : b < 32) :
    decodeDual ((encBits 32 pos).testBit b, (encBits 32 neg).testBit b) =
      decodeDual (pos b, neg b) := by
  rw [encBits_testBit 32 pos hb, encBits_testBit 32 neg hb]

/-- 2-bit 打包字：第 `b` 个 trit 占第 `2b`（低位）与 `2b+1`（高位）两位。 -/
def encPackedWord (lo hi : Nat → Bool) : Nat :=
  encBits 64 (fun i => if i % 2 = 0 then lo (i / 2) else hi (i / 2))

/-- 打包字第 `b<32` 个 trit 的两条位读出还原为 `(lo b, hi b)`；于是
`(encPackedWord lo hi >>> (2*b)) &&& 3` 的语义就是 `2*hi b + lo b`。 -/
theorem packedWord_decode (lo hi : Nat → Bool) (b : Nat) (hb : b < 32) :
    (encPackedWord lo hi).testBit (2 * b) = lo b ∧
    (encPackedWord lo hi).testBit (2 * b + 1) = hi b := by
  constructor
  · rw [encPackedWord, encBits_testBit 64 _ (by omega)]
    have hdiv0 : 2 * b / 2 = b := by omega
    simp [hdiv0]
  · rw [encPackedWord, encBits_testBit 64 _ (by omega)]
    have hodd : ¬ (2 * b + 1) % 2 = 0 := by omega
    have hdiv1 : (2 * b + 1) / 2 = b := by omega
    simp [hdiv1]

/-- 反向：合法 trit 的码值恰好等于两条位之和 `lo + 2*hi`。 -/
theorem codeOf_eq_packed (t : Int) (ht : IsTrit t) :
    codeOf t = (if t = 1 then 1 else 0) + 2 * (if t = -1 then 1 else 0) := by
  rcases ht with rfl | rfl | rfl <;> decide

/-- `zip` 里元素的第一个分量来自第一个列表（核心库没有 `mem_zip`）。 -/
theorem mem_fst_of_mem_zip {α β : Type} {a : α} {b : β} {l₁ : List α} {l₂ : List β}
    (h : (a, b) ∈ l₁.zip l₂) : a ∈ l₁ := by
  induction l₁ generalizing l₂ with
  | nil => simp at h
  | cons x xs ih =>
    cases l₂ with
    | nil => simp at h
    | cons y ys =>
      simp only [List.zip_cons_cons, List.mem_cons] at h
      rcases h with heq | htl
      · have ha : a = x := congrArg Prod.fst heq
        subst ha
        exact List.mem_cons_self ..
      · exact List.mem_cons_of_mem _ (ih htl)

/-- **点积等价**：逐个 trit 解码后的加权和等于原 trit 加权和（双导轨版本）。 -/
def dotDual (trits xs : List Int) : Int :=
  ((trits.zip xs).map fun p => decodeDual (encDual p.1) * p.2).sum

def dotPlain (trits xs : List Int) : Int :=
  ((trits.zip xs).map fun p => p.1 * p.2).sum

theorem dotDual_eq_dotPlain (trits xs : List Int)
    (ht : ∀ t ∈ trits, IsTrit t) : dotDual trits xs = dotPlain trits xs := by
  unfold dotDual dotPlain
  congr 1
  apply List.map_congr_left
  intro p hp
  have hmem : p.1 ∈ trits := mem_fst_of_mem_zip hp
  rw [decodeDual_enc p.1 (ht p.1 hmem)]

/-- **点积等价（2-bit 打包）**：逐码解码等价于逐 trit 加权和。 -/
def dotPacked (trits xs : List Int) : Int :=
  ((trits.zip xs).map fun p => decodePackedCode (codeOf p.1) * p.2).sum

theorem dotPacked_eq_dotPlain (trits xs : List Int)
    (ht : ∀ t ∈ trits, IsTrit t) : dotPacked trits xs = dotPlain trits xs := by
  unfold dotPacked dotPlain
  congr 1
  apply List.map_congr_left
  intro p hp
  have hmem : p.1 ∈ trits := mem_fst_of_mem_zip hp
  rw [decodePackedCode_enc p.1 (ht p.1 hmem)]

-- @proof-triple positive: dotDual_eq_dotPlain
-- @proof-triple negative: illegal_codes_collide
-- @proof-triple hardened: decodePackedCode_valid

/-- **负向定理**：非法码确实会被解码成 0，且与合法码 0 输出相同 —— 解码不是单射；
缺少 `IsTrit` / `ValidCode` 前提时「编码→解码还原」不成立。 -/
theorem illegal_codes_collide :
    decodeDual (true, true) = decodeDual (false, false) ∧
    (true, true) ≠ (false, false) ∧
    decodePackedCode 3 = decodePackedCode 0 ∧
    (3 : Nat) ≠ 0 := by
  decide

/-- 具体反例：对非法 trit 值 2，`decodeDual (encDual 2) = 0 ≠ 2`。 -/
theorem decodeDual_not_restore_of_not_trit : decodeDual (encDual 2) ≠ 2 := by decide

end Wf32BitPlane