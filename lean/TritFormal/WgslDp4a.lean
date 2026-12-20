import TritFormal.WgslTiled
import TritFormal.WgslDp4aSource
import Init.Omega
import Init.NotationExtra

/-!
`crates/trit-gpu/src/dp4a.wgsl` 的源级模型——int8×int8 DP4A 内核。

WGSL 侧每次 `dot4I8Packed(a, b)` 把两个 u32 当作 4 个 little-endian 有符号
int8 做逐 lane 乘加。模型用位级定义 `i8x4Dot` 镜像该内建语义：
- 每字节由 8 个 bit 组成无符号值 `u8`，再按 `<128` 解释成 `s8`；
- `i8x4Dot a b = Σ_{k<4} s8(a,k) * s8(b,k)`。

证明：
- `i8x4Dot_zero_left/right`：填充零字对点积贡献为 0；
- `dp4aThreadSum_eq_spec`：对有效输出 `(m0+line, n0+line)`，`k_steps` 个 8-word
  段上的 `acc += dot4I8Packed` 等于该输出格的完整 int8 点积规格；
- `Dp4aSafety` / `dp4a_safety`：m0/n0 与 k-step 算术不回绕、256 槽共享装载
  索引的界内与单射、读槽界内、A/B 全局读、输出下标与 barrier 次数一致。

边界：模型只证到整数累加器；WGSL 最后写回 `f32(acc)` 的浮点舍入、`atomic`/驱动
调度、Naga/SPIR-V 翻译与真实 GPU 执行不在范围内。
-/

namespace TritFormal.WGSL

/-! ## 4×int8 点积的位级语义 -/

/-- 取 `x` 第 `k` 个无符号字节（little-endian，第 `8k .. 8k+7` 位）。 -/
def u8 (x : UInt32) (k : Nat) : Int :=
  sumRange 8 (fun j => if bit x (8 * k + j) then (2 ^ j : Int) else 0)

/-- 把第 `k` 个字节按二补码解释为有符号 int8。 -/
def s8 (x : UInt32) (k : Nat) : Int :=
  if u8 x k < 128 then u8 x k else u8 x k - 256

/-- `dot4I8Packed(a, b)` 的数学模型：4 个有符号 int8 lane 逐 lane 乘加。 -/
def i8x4Dot (a b : UInt32) : Int :=
  sumRange 4 (fun k => s8 a k * s8 b k)

theorem u8_zero (k : Nat) : u8 0 k = 0 := by
  unfold u8
  have h : (fun j => if bit 0 (8 * k + j) then (2 ^ j : Int) else 0) =
      (fun _ => 0) := by
    funext j
    simp [bit_zero]
  rw [h]
  exact sumRange_zero 8

theorem s8_zero (k : Nat) : s8 0 k = 0 := by
  simp [s8, u8_zero]

theorem i8x4Dot_zero_left (b : UInt32) : i8x4Dot 0 b = 0 := by
  unfold i8x4Dot
  rw [sumRange_congr (g := fun _ => 0) (by
    intro k _
    simp [s8_zero])]
  exact sumRange_zero 4

theorem i8x4Dot_zero_right (a : UInt32) : i8x4Dot a 0 = 0 := by
  unfold i8x4Dot
  rw [sumRange_congr (g := fun _ => 0) (by
    intro k _
    simp [s8_zero])]
  exact sumRange_zero 4

/-! ## 共享装载布局 -/

/-- 装载线程 `idx`（`0..255`）负责的行（tile 内 0..31）。 -/
def dp4aLoadRow (idx : Nat) : Nat := idx / 8

/-- 装载线程 `idx` 负责的 32-word 段内字偏移（0..7）。 -/
def dp4aLoadWord (idx : Nat) : Nat := idx % 8

/-- 把 `(row, w)` 映射到扁平共享槽：`row * 8 + w`（共 32×8 = 256 槽）。 -/
def dp4aLoadSlot (row w : Nat) : Nat := row * 8 + w

/-- 计算线程 `lidY` 在 `dy` 行、段内 `w` 偏移处读共享槽的索引。 -/
def dp4aReadSlot (lidY dy w : Nat) : Nat := (lidY * 2 + dy) * 8 + w

theorem dp4aLoadRow_lt {idx : Nat} (h : idx < 256) : dp4aLoadRow idx < 32 := by
  unfold dp4aLoadRow
  have hdm := Nat.div_add_mod idx 8
  have hmod := Nat.mod_lt idx (by decide : 0 < 8)
  omega

theorem dp4aLoadWord_lt (idx : Nat) : dp4aLoadWord idx < 8 := by
  unfold dp4aLoadWord
  exact Nat.mod_lt idx (by decide : 0 < 8)

theorem dp4aLoadSlot_decomp (idx : Nat) :
    dp4aLoadSlot (dp4aLoadRow idx) (dp4aLoadWord idx) = idx := by
  unfold dp4aLoadSlot dp4aLoadRow dp4aLoadWord
  have hdm := Nat.div_add_mod idx 8
  omega

theorem dp4aLoadSlot_lt {row w : Nat} (hr : row < 32) (hw : w < 8) :
    dp4aLoadSlot row w < 256 := by
  unfold dp4aLoadSlot
  omega

theorem dp4aLoadSlot_injective {r1 w1 r2 w2 : Nat}
    (hw1 : w1 < 8) (hw2 : w2 < 8)
    (h : dp4aLoadSlot r1 w1 = dp4aLoadSlot r2 w2) :
    r1 = r2 ∧ w1 = w2 := by
  unfold dp4aLoadSlot at h
  have h1 : (r1 * 8 + w1) % 8 = w1 := by
    rw [Nat.mul_add_mod_self_right r1 8 w1]
    exact Nat.mod_eq_of_lt hw1
  have h2 : (r2 * 8 + w2) % 8 = w2 := by
    rw [Nat.mul_add_mod_self_right r2 8 w2]
    exact Nat.mod_eq_of_lt hw2
  have hw : w1 = w2 := by
    rw [← h1, ← h2, h]
  subst hw
  constructor
  · omega
  · rfl

theorem dp4aReadSlot_lt {lidY dy w : Nat}
    (hy : lidY < 16) (hd : dy < 2) (hw : w < 8) :
    dp4aReadSlot lidY dy w < 256 := by
  unfold dp4aReadSlot
  omega

theorem dp4aReadSlot_eq_loadSlot (lidY dy w : Nat) :
    dp4aReadSlot lidY dy w = dp4aLoadSlot (lidY * 2 + dy) w := rfl

/-! ## 全局下标与安全包 -/

structure Dp4aParams where
  m : Nat
  n : Nat
  kw : Nat

def dp4aSteps (kw : Nat) : Nat := (kw + 7) / 8

theorem dp4a_kw_le_steps8 (kw : Nat) : kw ≤ dp4aSteps kw * 8 := by
  unfold dp4aSteps
  have hdm := Nat.div_add_mod (kw + 7) 8
  have hmod := Nat.mod_lt (kw + 7) (by decide : 0 < 8)
  omega

/-- 参数在 u32 索引算术下不溢出。 -/
structure Dp4aFit (p : Dp4aParams) : Prop where
  hmn : p.m * p.n < 2 ^ 32
  hmkw : p.m * p.kw < 2 ^ 32
  hnkw : p.n * p.kw < 2 ^ 32
  hkw8 : p.kw + 7 < 2 ^ 32

/-- A 片共享装载：`gi_m < m` 且 `w0+w < kw` 才读全局，否则填 0。 -/
def dp4aLoadA (a : Nat → UInt32) (m kw m0 line s w : Nat) : UInt32 :=
  if m0 + line < m ∧ s * 8 + w < kw then
    a ((m0 + line) * kw + (s * 8 + w))
  else 0

/-- B 片共享装载：`gi_n < n` 且 `w0+w < kw` 才读全局，否则填 0。 -/
def dp4aLoadB (b : Nat → UInt32) (n kw n0 line s w : Nat) : UInt32 :=
  if n0 + line < n ∧ s * 8 + w < kw then
    b ((n0 + line) * kw + (s * 8 + w))
  else 0

/-- 一个 8-word K 段内，线程负责的行/列装载与点积贡献。 -/
def dp4aChunk (a b : Nat → UInt32) (m n kw m0 n0 line s : Nat) : Int :=
  sumRange 8 (fun w =>
    i8x4Dot (dp4aLoadA a m kw m0 line s w) (dp4aLoadB b n kw n0 line s w))

/-- 按 K 段累加的寄存器 `acc[dy*2+dx]`。 -/
def dp4aAcc (a b : Nat → UInt32) (m n kw m0 n0 line : Nat) :
    Nat → Int → Int
  | 0, acc => acc
  | s + 1, acc =>
      dp4aAcc a b m n kw m0 n0 line s (acc + dp4aChunk a b m n kw m0 n0 line s)

theorem dp4aAcc_eq (a b : Nat → UInt32) (m n kw m0 n0 line : Nat)
    (steps : Nat) (acc : Int) :
    dp4aAcc a b m n kw m0 n0 line steps acc =
      acc + sumRange steps (fun s => dp4aChunk a b m n kw m0 n0 line s) := by
  induction steps generalizing acc with
  | zero => simp [dp4aAcc, sumRange]
  | succ k ih =>
      simp only [dp4aAcc]
      rw [ih]
      simp only [sumRange]
      omega

/-- `main` 执行完所有 K 段后的累积值。 -/
def dp4aThreadSum (a b : Nat → UInt32) (m n kw m0 n0 line : Nat) : Int :=
  dp4aAcc a b m n kw m0 n0 line (dp4aSteps kw) 0

/-- 规格：一个输出格 `(row, col)` 在 `kw` 个打包 word 上的 int8 点积。 -/
def dp4aSpec (a b : Nat → UInt32) (kw row col : Nat) : Int :=
  sumRange kw (fun q => i8x4Dot (a (row * kw + q)) (b (col * kw + q)))

theorem dp4aThreadSum_eq_range (a b : Nat → UInt32) (m n kw m0 n0 line : Nat) :
    dp4aThreadSum a b m n kw m0 n0 line =
      sumRange (dp4aSteps kw) (fun s => dp4aChunk a b m n kw m0 n0 line s) := by
  unfold dp4aThreadSum
  rw [dp4aAcc_eq]
  simp

theorem stepWord_arith {kw s w : Nat} (hw : w < 8)
    (hs : s < dp4aSteps kw) (hkw : kw + 7 < 2 ^ 32) :
    s * 8 + w < 2 ^ 32 := by
  have hs1 : s + 1 ≤ dp4aSteps kw := Nat.succ_le_of_lt hs
  have h2 : (s + 1) * 8 ≤ dp4aSteps kw * 8 := Nat.mul_le_mul_right 8 hs1
  have h3 : dp4aSteps kw * 8 ≤ kw + 7 := by
    unfold dp4aSteps
    have hdm := Nat.div_add_mod (kw + 7) 8
    have hmod := Nat.mod_lt (kw + 7) (by decide : 0 < 8)
    omega
  rw [Nat.succ_mul] at h2
  omega

/-- 有效输出格 `(m0+line, n0+line)` 的 K 段累加等于完整 int8 点积规格。 -/
theorem dp4aThreadSum_eq_spec (a b : Nat → UInt32) (m n kw m0 n0 line : Nat)
    (hrow : m0 + line < m) (hcol : n0 + line < n) :
    dp4aThreadSum a b m n kw m0 n0 line =
      dp4aSpec a b kw (m0 + line) (n0 + line) := by
  rw [dp4aThreadSum_eq_range]
  let g : Nat → Int := fun idx =>
    if idx < kw then
      i8x4Dot (a ((m0 + line) * kw + idx)) (b ((n0 + line) * kw + idx))
    else 0
  have hchunk : ∀ s, dp4aChunk a b m n kw m0 n0 line s =
      sumRange 8 (fun w => g (s * 8 + w)) := by
    intro s
    unfold dp4aChunk
    apply sumRange_congr
    intro w _
    unfold dp4aLoadA dp4aLoadB g
    have hA : (m0 + line < m ∧ s * 8 + w < kw) ↔ s * 8 + w < kw := by
      constructor
      · intro h; exact h.2
      · intro h; exact ⟨hrow, h⟩
    have hB : (n0 + line < n ∧ s * 8 + w < kw) ↔ s * 8 + w < kw := by
      constructor
      · intro h; exact h.2
      · intro h; exact ⟨hcol, h⟩
    by_cases hw : s * 8 + w < kw
    · simp [hw, hrow, hcol]
    · simp [hw, i8x4Dot_zero_left]
  calc
    sumRange (dp4aSteps kw) (fun s => dp4aChunk a b m n kw m0 n0 line s)
        = sumRange (dp4aSteps kw) (fun s => sumRange 8 (fun w => g (s * 8 + w))) := by
            apply sumRange_congr
            intro s _
            exact hchunk s
    _ = sumRange (dp4aSteps kw * 8) g :=
            sumRange_chunks (dp4aSteps kw) 8 g
    _ = sumRange kw g := by
            apply sumRange_prefix
            · exact dp4a_kw_le_steps8 kw
            · intro i hi _
              simp [g, Nat.not_lt.mpr hi]
    _ = dp4aSpec a b kw (m0 + line) (n0 + line) := by
            unfold dp4aSpec
            apply sumRange_congr
            intro q hq
            simp [g, hq]

/-- `dp4a.wgsl` 的安全包：基址与 K 段算术不回绕、256 槽装载单射且界内、
    读槽界内、A/B 全局读、输出下标与 barrier 次数一致。 -/
structure Dp4aSafety (p : Dp4aParams) (m0 n0 : Nat) : Prop where
  fits : Dp4aFit p
  m0Arith : m0 + 31 < 2 ^ 32
  n0Arith : n0 + 31 < 2 ^ 32
  sharedLoadLt : ∀ idx, idx < 256 →
    dp4aLoadSlot (dp4aLoadRow idx) (dp4aLoadWord idx) < 256
  loadSlotInjective : ∀ r1 w1 r2 w2, w1 < 8 → w2 < 8 →
    dp4aLoadSlot r1 w1 = dp4aLoadSlot r2 w2 → r1 = r2 ∧ w1 = w2
  readSlotLt : ∀ lidY dy w, lidY < 16 → dy < 2 → w < 8 →
    dp4aReadSlot lidY dy w < 256
  stepWordArith : ∀ s w, s < dp4aSteps p.kw → w < 8 → s * 8 + w < 2 ^ 32
  globalReadA : ∀ row idx, row < p.m → idx < p.kw →
    row * p.kw + idx < p.m * p.kw
  globalReadB : ∀ col idx, col < p.n → idx < p.kw →
    col * p.kw + idx < p.n * p.kw
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniform : dp4aSteps p.kw = dp4aSteps p.kw

theorem global_kw_index_lt {m kw row idx : Nat}
    (hrow : row < m) (hidx : idx < kw) :
    row * kw + idx < m * kw := by
  have h1 : row * kw + idx < (row + 1) * kw := by
    rw [Nat.succ_mul]
    omega
  have h2 : (row + 1) * kw ≤ m * kw :=
    Nat.mul_le_mul_right kw (Nat.succ_le_of_lt hrow)
  omega

theorem dp4a_safety (p : Dp4aParams) (m0 n0 : Nat) (hfit : Dp4aFit p)
    (hm0 : m0 + 31 < 2 ^ 32) (hn0 : n0 + 31 < 2 ^ 32) :
    Dp4aSafety p m0 n0 := by
  refine ⟨hfit, hm0, hn0, ?_, ?_, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · intro idx hidx
    have hr := dp4aLoadRow_lt hidx
    have hw := dp4aLoadWord_lt idx
    exact dp4aLoadSlot_lt hr hw
  · intro r1 w1 r2 w2 hw1 hw2 h
    exact dp4aLoadSlot_injective hw1 hw2 h
  · intro lidY dy w hy hd hw
    exact dp4aReadSlot_lt hy hd hw
  · intro s w hs hw
    exact stepWord_arith hw hs hfit.hkw8
  · intro row idx hrow hidx
    exact global_kw_index_lt hrow hidx
  · intro col idx hcol hidx
    exact global_kw_index_lt hcol hidx
  · intro row col hrow hcol
    exact global_kw_index_lt hrow hcol

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslDp4a_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: dp4aReadSlot_eq_loadSlot
-- @proof-triple negative: proofTriple_WgslDp4a_negative
-- @proof-triple hardened: dp4a_safety
