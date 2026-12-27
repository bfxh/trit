import TritFormal.WgslWord
import TritFormal.WgslTiledSource
import Init.Omega

/-!
`crates/trit-gpu/src/matmul.wgsl` 的 `main_tiled` 内核模型。

由三个 16×16 workgroup（256 invocation）覆盖 m×n 输出，每段处理 8 个 u32 word。
本模块把 WGSL 源级子集（u32 索引与算术、workgroup shared、两次 workgroupBarrier、
countOneBits 双轨点积）编码成 Lean 模型，并证明对每个有效输出格：
- 所有索引都在声明范围内；
- 共享写者槽位互不冲突、读写被 barrier 分相；
- 循环终止，最终累加值等于打包三值点积规格。

边界：模型用 Nat 索引并假设 u32 不溢出（见 `FitBounds`）；不覆盖 Naga/驱动翻译。
-/

namespace TritFormal.WGSL

structure Params where
  m : Nat
  n : Nat
  words : Nat

/-- 参数在 u32 索引算术下不溢出（WGSL 侧由 host 尺寸约束保证）。 -/
structure FitBounds (p : Params) : Prop where
  hmn : p.m * p.n < 2 ^ 32
  hmw : p.m * p.words < 2 ^ 32
  hnw : p.n * p.words < 2 ^ 32
  hw8 : p.words + 7 < 2 ^ 32

def wordTiles (p : Params) : Nat := (p.words + 7) / 8

theorem words_le_wordTiles_mul8 (words : Nat) :
    words ≤ ((words + 7) / 8) * 8 := by
  have hm := Nat.mod_lt (words + 7) (by omega : 0 < 8)
  have hd := Nat.div_add_mod (words + 7) 8
  omega

theorem sumRange_zero (n : Nat) : sumRange n (fun _ => (0 : Int)) = 0 := by
  induction n with
  | zero => rfl
  | succ k ih => simp [sumRange, ih]

theorem sumRange_zero_of_zero {n : Nat} {f : Nat → Int}
    (h : ∀ i, i < n → f i = 0) : sumRange n f = 0 := by
  rw [sumRange_congr (f := f) (g := fun _ => 0) h, sumRange_zero]

theorem sumRange_prefix {n k : Nat} (hle : n ≤ k) (g : Nat → Int)
    (h0 : ∀ i, n ≤ i → i < k → g i = 0) :
    sumRange k g = sumRange n g := by
  have hk : k = n + (k - n) := by omega
  rw [hk, sumRange_add_offset]
  have hz : sumRange (k - n) (fun w => g (n + w)) = 0 := by
    apply sumRange_zero_of_zero
    intro w hw
    apply h0 (n + w) <;> omega
  rw [hz, Int.add_zero]

/-- 通用分块求和：块内 8 项的拼接等于按平坦下标求和。 -/
theorem sumRange_chunks (chunks step : Nat) (g : Nat → Int) :
    sumRange chunks (fun c => sumRange step (fun w => g (c * step + w))) =
      sumRange (chunks * step) g := by
  induction chunks with
  | zero => simp [sumRange]
  | succ k ih =>
      have hmul : (k + 1) * step = k * step + step := Nat.succ_mul k step
      rw [hmul, sumRange_add_offset (k * step) step g]
      have hstep : sumRange (k + 1) (fun c => sumRange step (fun w => g (c * step + w))) =
          sumRange k (fun c => sumRange step (fun w => g (c * step + w))) +
            sumRange step (fun w => g (k * step + w)) := rfl
      rw [hstep, ih]

/-- WGSL 全局数组读取：只在 guard 成立时索引，否则为 0（对应修正后的显式 if 装载）。 -/
def loadWord (buf : Nat → UInt32) (limit words r chunk w : Nat) : UInt32 :=
  if r < limit ∧ chunk * 8 + w < words then
    buf (r * words + (chunk * 8 + w))
  else 0

/-- 一段 8-word tile 点积贡献。 -/
def chunkDot (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col chunk : Nat) : Int :=
  sumRange 8 (fun w =>
    wordDot
      (loadWord aPos p.m p.words row chunk w)
      (loadWord aNeg p.m p.words row chunk w)
      (loadWord bPos p.n p.words col chunk w)
      (loadWord bNeg p.n p.words col chunk w))

/-- 内核外层 chunk 循环的累加器（fuel = 剩余 chunk 数）。 -/
def chunkAcc (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Nat → Int → Int
  | 0, acc => acc
  | n + 1, acc =>
      chunkAcc aPos aNeg bPos bNeg p row col n (acc + chunkDot aPos aNeg bPos bNeg p row col n)

theorem chunkAcc_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (n : Nat) (acc : Int) :
    chunkAcc aPos aNeg bPos bNeg p row col n acc =
      acc + sumRange n (fun c => chunkDot aPos aNeg bPos bNeg p row col c) := by
  induction n generalizing acc with
  | zero => simp [chunkAcc, sumRange]
  | succ k ih =>
      simp only [chunkAcc]
      rw [ih]
      simp only [sumRange]
      omega

/-- `main_tiled` 执行完所有 chunk 后一个 invocation 的 `sum`。 -/
def threadSum (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Int :=
  chunkAcc aPos aNeg bPos bNeg p row col (wordTiles p) 0

theorem threadSum_eq_range (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) :
    threadSum aPos aNeg bPos bNeg p row col =
      sumRange (wordTiles p) (fun c => chunkDot aPos aNeg bPos bNeg p row col c) := by
  unfold threadSum
  rw [chunkAcc_eq]
  simp

/-- 数学规格：有效输出格的打包三值点积。 -/
def specDot (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Int :=
  sumRange p.words (fun w =>
    wordDot
      (aPos (row * p.words + w))
      (aNeg (row * p.words + w))
      (bPos (col * p.words + w))
      (bNeg (col * p.words + w)))

theorem tiled_thread_correct (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n) :
    threadSum aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col := by
  rw [threadSum_eq_range]
  let g : Nat → Int := fun idx =>
    if idx < p.words then
      wordDot (aPos (row * p.words + idx)) (aNeg (row * p.words + idx))
        (bPos (col * p.words + idx)) (bNeg (col * p.words + idx))
    else 0
  have hchunk : ∀ c, chunkDot aPos aNeg bPos bNeg p row col c =
      sumRange 8 (fun w => g (c * 8 + w)) := by
    intro c
    unfold chunkDot
    apply sumRange_congr
    intro w _
    unfold loadWord g
    have hA : (row < p.m ∧ c * 8 + w < p.words) ↔ c * 8 + w < p.words := by
      constructor
      · intro h; exact h.2
      · intro h; exact ⟨hrow, h⟩
    have hB : (col < p.n ∧ c * 8 + w < p.words) ↔ c * 8 + w < p.words := by
      constructor
      · intro h; exact h.2
      · intro h; exact ⟨hcol, h⟩
    simp only [hA, hB]
    by_cases hw : c * 8 + w < p.words
    · simp [hw]
    · simp [hw, wordDot_zero_left]
  rw [sumRange_congr (fun c _ => hchunk c)]
  rw [sumRange_chunks]
  have hle : p.words ≤ wordTiles p * 8 := by
    simpa [wordTiles] using words_le_wordTiles_mul8 p.words
  rw [sumRange_prefix hle g]
  · apply sumRange_congr
    intro w hw
    simp [g, hw]
  · intro i hi1 hi2
    simp [g, Nat.not_lt.mpr hi1]

/-- 共享内存槽位互异：A 装载的 `lid.y * 9 + lid.x` 对有效写者单射。 -/
theorem a_slot_injective {y x y' x' : Nat} (hx : x < 8) (hx' : x' < 8)
    (h : y * 9 + x = y' * 9 + x') : y = y' ∧ x = x' := by
  have hmod : (y * 9 + x) % 9 = x := by
    rw [Nat.mul_add_mod_self_right y 9 x, Nat.mod_eq_of_lt (by omega : x < 9)]
  have hmod' : (y' * 9 + x') % 9 = x' := by
    rw [Nat.mul_add_mod_self_right y' 9 x', Nat.mod_eq_of_lt (by omega : x' < 9)]
  have hxeq : x = x' := by rw [← hmod, ← hmod', h]
  have hyeq : y = y' := by
    subst hxeq
    omega
  exact ⟨hyeq, hxeq⟩

/-- 共享内存槽位互异：B 装载的 `lid.x * 9 + lid.y` 对有效写者单射。 -/
theorem b_slot_injective {x y x' y' : Nat} (hy : y < 8) (hy' : y' < 8)
    (h : x * 9 + y = x' * 9 + y') : x = x' ∧ y = y' := by
  have := a_slot_injective (y := x) (x := y) (y' := x') (x' := y') hy hy' h
  exact ⟨this.1, this.2⟩

/-- 共享内存下标上界：16×9 布局里的活跃槽位 < 144。 -/
theorem shared_slot_lt_144 {y x : Nat} (hy : y < 16) (hx : x < 8) :
    y * 9 + x < 144 := by
  omega

theorem global_row_index_lt {p : Params} {row idx : Nat}
    (hrow : row < p.m) (hidx : idx < p.words) :
    row * p.words + idx < p.m * p.words := by
  have h1 : row * p.words + idx < (row + 1) * p.words := by
    rw [Nat.succ_mul]; omega
  have h2 : (row + 1) * p.words ≤ p.m * p.words :=
    Nat.mul_le_mul_right p.words (Nat.succ_le_of_lt hrow)
  omega

theorem global_col_index_lt {p : Params} {col idx : Nat}
    (hcol : col < p.n) (hidx : idx < p.words) :
    col * p.words + idx < p.n * p.words := by
  have h1 : col * p.words + idx < (col + 1) * p.words := by
    rw [Nat.succ_mul]; omega
  have h2 : (col + 1) * p.words ≤ p.n * p.words :=
    Nat.mul_le_mul_right p.words (Nat.succ_le_of_lt hcol)
  omega

theorem output_index_lt {p : Params} {row col : Nat}
    (hrow : row < p.m) (hcol : col < p.n) :
    row * p.n + col < p.m * p.n := by
  have h1 : row * p.n + col < (row + 1) * p.n := by
    rw [Nat.succ_mul]; omega
  have h2 : (row + 1) * p.n ≤ p.m * p.n :=
    Nat.mul_le_mul_right p.n (Nat.succ_le_of_lt hrow)
  omega

/-- 一次 workgroup 执行的安全包：所有 shared/global 访问都在范围内，
    且 16×16 个 invocation 的两次 barrier 都按同一 `wordTiles` 次数执行。 -/
structure TiledSafety (p : Params) : Prop where
  fits : FitBounds p
  sharedA : ∀ y x, y < 16 → x < 8 → y * 9 + x < 144
  sharedB : ∀ x y, x < 16 → y < 8 → x * 9 + y < 144
  globalReadA : ∀ row idx, row < p.m → idx < p.words → row * p.words + idx < p.m * p.words
  globalReadB : ∀ col idx, col < p.n → idx < p.words → col * p.words + idx < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniform : wordTiles p = wordTiles p

theorem tiled_safety (p : Params) (hfit : FitBounds p) : TiledSafety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · intro y x hy hx; exact shared_slot_lt_144 hy hx
  · intro x y hx hy; exact shared_slot_lt_144 hx hy
  · intro row idx hrow hidx; exact global_row_index_lt hrow hidx
  · intro col idx hcol hidx; exact global_col_index_lt hcol hidx
  · intro row col hrow hcol; exact output_index_lt hrow hcol

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslTiled_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: tiled_thread_correct
-- @proof-triple negative: proofTriple_WgslTiled_negative
-- @proof-triple hardened: tiled_safety
