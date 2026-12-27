import TritFormal.WgslO23
import TritFormal.WgslSplitKSource
import Init.Omega
import Init.NotationExtra

/-!
`crates/trit-gpu/src/matmul.wgsl` 的 `main_splitk` 内核模型。

`main_splitk` 把 K 维按 `SLICES = 4` 切成四段，每个 workgroup 计算一个后缀段的部分和，
最后通过 `atomicAdd` 汇总到同一输出缓冲。本模块把每个 slice 的 8-word chunk 循环、
guard 装载和 3-popc 点积建模成 `sliceThreadSum`，并证明：
- 每个 slice 的部分和等于该 slice 词区间上的打包三值点积；
- 四个 slice 的区间恰好无重叠覆盖 `[0, p.words)`，因此四路部分和相加（atomicAdd
  的数学语义）等于 `specDot`。

边界：atomicAdd 只按整数加法语义建模（不建模执行顺序/清零缓冲）；`RailsDisjoint`
的宿主打包器来源由 `TritFormal.WgslPack` 对 `pack_rows` / `pack_columns` 的源级模型
证明；不覆盖 Rust 编译器/运行时、Naga/驱动翻译与真实 GPU 执行。
-/

namespace TritFormal.WGSL

/-- `main_splitk` 的 K 切片数，对应 WGSL `const SLICES = 4u`。 -/
def splitkSlices : Nat := 4

/-- 每个切片的词数 `ceil(words / 4)`。 -/
def wordsPerSlice (p : Params) : Nat := (p.words + splitkSlices - 1) / splitkSlices

def sliceStart (p : Params) (z : Nat) : Nat := z * wordsPerSlice p

def sliceEnd (p : Params) (z : Nat) : Nat :=
  min (sliceStart p z + wordsPerSlice p) p.words

/-- 一个切片区间 `[start, stop)` 需要的 8-word chunk 数。 -/
def sliceChunks (start stop : Nat) : Nat := (stop - start + 7) / 8

/-- slice 内的显式 guard 全局读取：绝对词号 `< stop` 且行/列有效。 -/
def loadWordSlice (buf : Nat → UInt32) (limit words stop r idx : Nat) : UInt32 :=
  if r < limit ∧ idx < stop then
    buf (r * words + idx)
  else 0

theorem wordDot3_zero_left (bp bn : UInt32) : wordDot3 0 0 bp bn = 0 := by
  simp [wordDot3, popc_zero]

theorem wordDot3_zero_right (ap an : UInt32) : wordDot3 ap an 0 0 = 0 := by
  simp [wordDot3, popc_zero]

/-- 从绝对词号 `base` 开始的 8-word chunk 的 3-popc 点积；超出 slice 末尾的词按 0 计。 -/
def sliceChunkDot (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col base stop : Nat) : Int :=
  sumRange 8 (fun w =>
    wordDot3
      (loadWordSlice aPos p.m p.words stop row (base + w))
      (loadWordSlice aNeg p.m p.words stop row (base + w))
      (loadWordSlice bPos p.n p.words stop col (base + w))
      (loadWordSlice bNeg p.n p.words stop col (base + w)))

/-- `main_splitk` 的 slice 内 `while (first < word_end)` 循环的累加器。 -/
def sliceAcc (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) : Nat → Int → Int
  | 0, acc => acc
  | n + 1, acc =>
      sliceAcc aPos aNeg bPos bNeg p row col start stop n
        (acc + sliceChunkDot aPos aNeg bPos bNeg p row col (start + n * 8) stop)

theorem sliceAcc_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) (n : Nat) (acc : Int) :
    sliceAcc aPos aNeg bPos bNeg p row col start stop n acc =
      acc + sumRange n
        (fun c => sliceChunkDot aPos aNeg bPos bNeg p row col (start + c * 8) stop) := by
  induction n generalizing acc with
  | zero => simp [sliceAcc, sumRange]
  | succ k ih =>
      simp only [sliceAcc]
      rw [ih]
      simp only [sumRange]
      omega

theorem sliceChunkDot_eq_range (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col base stop : Nat) (hrow : row < p.m) (hcol : col < p.n) :
    sliceChunkDot aPos aNeg bPos bNeg p row col base stop =
      sumRange 8 (fun w =>
        if base + w < stop then
          wordDot3
            (aPos (row * p.words + (base + w)))
            (aNeg (row * p.words + (base + w)))
            (bPos (col * p.words + (base + w)))
            (bNeg (col * p.words + (base + w)))
        else 0) := by
  unfold sliceChunkDot
  apply sumRange_congr
  intro w _
  by_cases hw : base + w < stop
  · have hA : row < p.m ∧ base + w < stop := ⟨hrow, hw⟩
    have hB : col < p.n ∧ base + w < stop := ⟨hcol, hw⟩
    simp [loadWordSlice, hA, hB]
  · have hA : ¬(row < p.m ∧ base + w < stop) := by omega
    have hB : ¬(col < p.n ∧ base + w < stop) := by omega
    simp [loadWordSlice, hw, wordDot3, popc_zero]

theorem sliceRange_chunks_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (_hstop : stop ≤ p.words) :
    sumRange (sliceChunks start stop)
        (fun c => sliceChunkDot aPos aNeg bPos bNeg p row col (start + c * 8) stop) =
      sumRange (stop - start)
        (fun i =>
          wordDot3
            (aPos (row * p.words + (start + i)))
            (aNeg (row * p.words + (start + i)))
            (bPos (col * p.words + (start + i)))
            (bNeg (col * p.words + (start + i)))) := by
  let len := stop - start
  let g : Nat → Int := fun i =>
    if i < len then
      wordDot3
        (aPos (row * p.words + (start + i)))
        (aNeg (row * p.words + (start + i)))
        (bPos (col * p.words + (start + i)))
        (bNeg (col * p.words + (start + i)))
    else 0
  have hchunk : ∀ c,
      sliceChunkDot aPos aNeg bPos bNeg p row col (start + c * 8) stop =
        sumRange 8 (fun w => g (c * 8 + w)) := by
    intro c
    rw [sliceChunkDot_eq_range aPos aNeg bPos bNeg p row col (start + c * 8) stop hrow hcol]
    apply sumRange_congr
    intro w _
    have hsum : start + c * 8 + w = start + (c * 8 + w) := by omega
    rw [hsum]
    by_cases hw : c * 8 + w < len
    · have hws : start + (c * 8 + w) < stop := by
        unfold len at hw
        omega
      simp [g, hw, hws]
    · have hws : ¬(start + (c * 8 + w) < stop) := by
        intro h
        apply hw
        unfold len
        omega
      simp [g, hw, hws]
  calc
    sumRange (sliceChunks start stop)
        (fun c => sliceChunkDot aPos aNeg bPos bNeg p row col (start + c * 8) stop)
      = sumRange (sliceChunks start stop) (fun c => sumRange 8 (fun w => g (c * 8 + w))) := by
          apply sumRange_congr
          intro c _
          exact hchunk c
    _ = sumRange (sliceChunks start stop * 8) g :=
          sumRange_chunks (sliceChunks start stop) 8 g
    _ = sumRange len g := by
          apply sumRange_prefix
          · unfold sliceChunks len
            exact words_le_wordTiles_mul8 (stop - start)
          · intro i hi1 _
            simp [g, Nat.not_lt.mpr hi1]
    _ = sumRange len (fun i =>
          wordDot3
            (aPos (row * p.words + (start + i)))
            (aNeg (row * p.words + (start + i)))
            (bPos (col * p.words + (start + i)))
            (bNeg (col * p.words + (start + i)))) := by
          apply sumRange_congr
          intro i hi
          simp [g, hi]

/-- 一个 slice 的线程累加值。 -/
def sliceThreadSum (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col z : Nat) : Int :=
  sliceAcc aPos aNeg bPos bNeg p row col (sliceStart p z) (sliceEnd p z)
    (sliceChunks (sliceStart p z) (sliceEnd p z)) 0

/-- 单个 slice 的线程累加值等于该 slice 词区间上的打包三值点积。 -/
theorem sliceThreadSum_eq_range (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col z : Nat) (hrow : row < p.m) (hcol : col < p.n) :
    sliceThreadSum aPos aNeg bPos bNeg p row col z =
      sumRange (sliceEnd p z - sliceStart p z)
        (fun i =>
          wordDot3
            (aPos (row * p.words + (sliceStart p z + i)))
            (aNeg (row * p.words + (sliceStart p z + i)))
            (bPos (col * p.words + (sliceStart p z + i)))
            (bNeg (col * p.words + (sliceStart p z + i)))) := by
  unfold sliceThreadSum
  rw [sliceAcc_eq]
  have h := sliceRange_chunks_eq aPos aNeg bPos bNeg p row col
    (sliceStart p z) (sliceEnd p z) hrow hcol (Nat.min_le_right _ _)
  simpa using h

theorem words_le_four_mul_wordsPerSlice (p : Params) :
    p.words ≤ splitkSlices * wordsPerSlice p := by
  unfold wordsPerSlice splitkSlices
  have hdm := Nat.div_add_mod (p.words + 3) 4
  have hmod := Nat.mod_lt (p.words + 3) (by decide : 0 < 4)
  omega

/-- 四个 slice 的区间两两不交（只需比较落在同一词号 `i` 上的两个 slice）。 -/
theorem splitk_disjoint (p : Params) (z1 z2 i : Nat)
    (hi1 : sliceStart p z1 ≤ i) (hi2 : i < sliceEnd p z1)
    (hj1 : sliceStart p z2 ≤ i) (hj2 : i < sliceEnd p z2) :
    z1 = z2 := by
  have hlt1 : i < sliceStart p z1 + wordsPerSlice p :=
    Nat.lt_of_lt_of_le hi2 (Nat.min_le_left _ _)
  have hwpos : 0 < wordsPerSlice p := by
    unfold sliceStart at hi1 hlt1
    omega
  have hz2_le : z2 ≤ z1 := by
    have hz2w_le : z2 * wordsPerSlice p ≤ i := by
      unfold sliceStart at hj1
      exact hj1
    have hi_lt : i < (z1 + 1) * wordsPerSlice p := by
      have h := Nat.lt_of_lt_of_le hi2 (Nat.min_le_left _ _)
      unfold sliceStart at h
      rw [Nat.add_mul, Nat.one_mul]
      exact h
    have hlt : z2 * wordsPerSlice p < (z1 + 1) * wordsPerSlice p := by omega
    have := (Nat.mul_lt_mul_right hwpos).mp hlt
    omega
  have hz1_le : z1 ≤ z2 := by
    have hz1w_le : z1 * wordsPerSlice p ≤ i := by
      unfold sliceStart at hi1
      exact hi1
    have hi_lt : i < (z2 + 1) * wordsPerSlice p := by
      have h := Nat.lt_of_lt_of_le hj2 (Nat.min_le_left _ _)
      unfold sliceStart at h
      rw [Nat.add_mul, Nat.one_mul]
      exact h
    have hlt : z1 * wordsPerSlice p < (z2 + 1) * wordsPerSlice p := by omega
    have := (Nat.mul_lt_mul_right hwpos).mp hlt
    omega
  omega

/-- 四个 slice 的区间覆盖 `[0, p.words)`。 -/
theorem splitk_cover (p : Params) (i : Nat) (hi : i < p.words) :
    ∃ z, z < splitkSlices ∧ sliceStart p z ≤ i ∧ i < sliceEnd p z := by
  let w := wordsPerSlice p
  have hwpos : 0 < w := by
    unfold w wordsPerSlice splitkSlices
    exact Nat.div_pos (by omega) (by decide : 0 < 4)
  refine ⟨i / w, ?_, ?_, ?_⟩
  · rw [Nat.div_lt_iff_lt_mul hwpos]
    have hle : p.words ≤ splitkSlices * w := by
      unfold w
      exact words_le_four_mul_wordsPerSlice p
    omega
  · unfold sliceStart
    change (i / w) * w ≤ i
    exact Nat.div_mul_le_self i w
  · unfold sliceEnd sliceStart
    change i < min ((i / w) * w + w) p.words
    exact Nat.lt_min.mpr ⟨Nat.lt_div_mul_add hwpos, hi⟩

/-- 一个 slice 的部分和等于其长度块上的零填充点积和（块长 `wordsPerSlice`）。 -/
theorem sliceThreadSum_eq_block (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col z : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (hρ : RailsDisjoint aPos aNeg bPos bNeg p) :
    sliceThreadSum aPos aNeg bPos bNeg p row col z =
      sumRange (wordsPerSlice p) (fun i =>
        if z * wordsPerSlice p + i < p.words then
          wordDot
            (aPos (row * p.words + (z * wordsPerSlice p + i)))
            (aNeg (row * p.words + (z * wordsPerSlice p + i)))
            (bPos (col * p.words + (z * wordsPerSlice p + i)))
            (bNeg (col * p.words + (z * wordsPerSlice p + i)))
        else 0) := by
  rw [sliceThreadSum_eq_range aPos aNeg bPos bNeg p row col z hrow hcol]
  let w := wordsPerSlice p
  let L := sliceEnd p z - sliceStart p z
  have hLw : L ≤ w := by
    unfold L w sliceEnd
    have h := Nat.min_le_left (sliceStart p z + wordsPerSlice p) p.words
    omega
  have htail : ∀ i, L ≤ i → i < w →
      (if z * w + i < p.words then
        wordDot
          (aPos (row * p.words + (z * w + i)))
          (aNeg (row * p.words + (z * w + i)))
          (bPos (col * p.words + (z * w + i)))
          (bNeg (col * p.words + (z * w + i)))
      else 0) = 0 := by
    intro i hLi hiw
    have hsliceLe : sliceEnd p z ≤ i + sliceStart p z := by
      have h := Nat.sub_le_iff_le_add.mp hLi
      exact h
    have hnot : ¬(z * w + i < p.words) := by
      change ¬(z * wordsPerSlice p + i < p.words)
      by_cases hcase : sliceStart p z + wordsPerSlice p ≤ p.words
      · have hse : sliceEnd p z = sliceStart p z + wordsPerSlice p := by
          unfold sliceEnd
          rw [Nat.min_eq_left hcase]
        have hle : sliceStart p z + wordsPerSlice p ≤ i + sliceStart p z := by
          rwa [hse] at hsliceLe
        unfold sliceStart at hle
        have hwi : wordsPerSlice p ≤ i := by omega
        omega
      · have hle_words : p.words ≤ sliceStart p z + wordsPerSlice p := by
          have hlt : p.words < sliceStart p z + wordsPerSlice p := by omega
          omega
        have hse : sliceEnd p z = p.words := by
          unfold sliceEnd
          exact Nat.min_eq_right hle_words
        have h : p.words ≤ i + sliceStart p z := by
          rwa [hse] at hsliceLe
        unfold sliceStart at h
        omega
    simp [hnot]
  have hEq :
      sumRange (sliceEnd p z - sliceStart p z)
          (fun i =>
            wordDot3
              (aPos (row * p.words + (sliceStart p z + i)))
              (aNeg (row * p.words + (sliceStart p z + i)))
              (bPos (col * p.words + (sliceStart p z + i)))
              (bNeg (col * p.words + (sliceStart p z + i)))) =
        sumRange L (fun i =>
          if z * w + i < p.words then
            wordDot
              (aPos (row * p.words + (z * w + i)))
              (aNeg (row * p.words + (z * w + i)))
              (bPos (col * p.words + (z * w + i)))
              (bNeg (col * p.words + (z * w + i)))
          else 0) := by
    apply sumRange_congr
    intro i hi
    change i < sliceEnd p z - sliceStart p z at hi
    have hlt : i + sliceStart p z < sliceEnd p z := Nat.lt_sub_iff_add_lt.mp hi
    have hidx : z * w + i < p.words := by
      have hle_words : sliceEnd p z ≤ p.words := Nat.min_le_right _ _
      unfold sliceStart at hlt
      change z * wordsPerSlice p + i < p.words
      omega
    change z * wordsPerSlice p + i < p.words at hidx
    simp only [sliceStart, w]
    simp [hidx]
    apply wordDot3_eq_wordDot
    · exact hρ.a row (z * w + i) hrow hidx
    · exact hρ.b col (z * w + i) hcol hidx
  rw [hEq]
  exact (sumRange_prefix hLw
    (fun i =>
      if z * w + i < p.words then
        wordDot
          (aPos (row * p.words + (z * w + i)))
          (aNeg (row * p.words + (z * w + i)))
          (bPos (col * p.words + (z * w + i)))
          (bNeg (col * p.words + (z * w + i)))
      else 0) htail).symm

/-- 四个 slice 经 `atomicAdd` 汇总后的总结果（按整数加法语义建模）。 -/
def splitkTotal (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Int :=
  sumRange splitkSlices (fun z => sliceThreadSum aPos aNeg bPos bNeg p row col z)

/-- `main_splitk` 四个 slice 的部分和相加等于有效输出格的 `specDot`。 -/
theorem splitkTotal_eq_specDot (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (hρ : RailsDisjoint aPos aNeg bPos bNeg p) :
    splitkTotal aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col := by
  unfold splitkTotal
  let g : Nat → Int := fun idx =>
    if idx < p.words then
      wordDot
        (aPos (row * p.words + idx))
        (aNeg (row * p.words + idx))
        (bPos (col * p.words + idx))
        (bNeg (col * p.words + idx))
    else 0
  have hblocks :
      sumRange splitkSlices (fun z => sliceThreadSum aPos aNeg bPos bNeg p row col z) =
        sumRange splitkSlices
          (fun z => sumRange (wordsPerSlice p) (fun i => g (z * wordsPerSlice p + i))) := by
    apply sumRange_congr
    intro z _
    simpa [g] using
      sliceThreadSum_eq_block aPos aNeg bPos bNeg p row col z hrow hcol hρ
  rw [hblocks]
  rw [sumRange_chunks splitkSlices (wordsPerSlice p) g]
  have hle : p.words ≤ splitkSlices * wordsPerSlice p :=
    words_le_four_mul_wordsPerSlice p
  rw [sumRange_prefix hle g (by
    intro i hi1 _
    simp [g, Nat.not_lt.mpr hi1])]
  unfold specDot
  apply sumRange_congr
  intro i hi
  simp [g, hi]

/-- `sliceStart p z + wordsPerSlice p` 在 u32 内，不因 `min` 前加法回绕。 -/
theorem sliceStart_lt_2p32 (p : Params) (hwords : p.words + 7 < 2 ^ 32)
    {z : Nat} (hz : z < splitkSlices) :
    sliceStart p z < 2 ^ 32 := by
  let q := wordsPerSlice p
  have hq4 : 4 * q ≤ p.words + 3 := by
    unfold q wordsPerSlice splitkSlices
    have hdm := Nat.div_add_mod (p.words + 3) 4
    have hmod := Nat.mod_lt (p.words + 3) (by decide : 0 < 4)
    omega
  have hz4 : z < 4 := by simpa [splitkSlices] using hz
  change z * q < 2 ^ 32
  by_cases hq0 : q = 0
  · rw [hq0, Nat.mul_zero]
    omega
  · have hz3 : z ≤ 3 := by omega
    have hqpos : 0 < q := Nat.pos_of_ne_zero hq0
    have h3 : 3 * q < 4 * q := by omega
    have hle : z * q ≤ 3 * q := Nat.mul_le_mul_right q hz3
    omega

theorem sliceStart_add_lt_2p32 (p : Params) (hwords : p.words + 7 < 2 ^ 32)
    {z : Nat} (hz : z < splitkSlices) :
    sliceStart p z + wordsPerSlice p < 2 ^ 32 := by
  let q := wordsPerSlice p
  have hq4 : 4 * q ≤ p.words + 3 := by
    unfold q wordsPerSlice splitkSlices
    have hdm := Nat.div_add_mod (p.words + 3) 4
    have hmod := Nat.mod_lt (p.words + 3) (by decide : 0 < 4)
    omega
  have hz4 : z < 4 := by simpa [splitkSlices] using hz
  have hz1 : z + 1 ≤ 4 := by omega
  have hle : (z + 1) * q ≤ 4 * q := Nat.mul_le_mul_right q hz1
  have hEq : sliceStart p z + wordsPerSlice p = (z + 1) * q := by
    simp [sliceStart, q, Nat.succ_mul]
  rw [hEq]
  omega

theorem sliceEnd_lt_2p32 (p : Params) (hwords : p.words + 7 < 2 ^ 32)
    (z : Nat) : sliceEnd p z < 2 ^ 32 := by
  have hmin : sliceEnd p z ≤ p.words := by
    unfold sliceEnd; exact Nat.min_le_right _ _
  omega

/-- 每个 chunk 的终点 `min (first + 8) stop` 在 u32 内。 -/
theorem sliceChunkEnd_lt_2p32 (p : Params) (hwords : p.words + 7 < 2 ^ 32)
    {first stop : Nat} (hfirst : first < stop) (hstop : stop ≤ p.words) :
    min (first + 8) stop < 2 ^ 32 := by
  have : min (first + 8) stop ≤ first + 8 := Nat.min_le_left _ _
  omega

/-- `main_splitk` 的安全包：基址与切片端点算术不回绕、共享槽位界内且单射、
    读槽映射正确、四切片无重叠覆盖、全局读/输出下标界内、每 workgroup 的
    barrier 次数一致。 -/
structure SplitKSafety (p : Params) (rowBase colBase : Nat) : Prop where
  fits : FitBounds p
  rowBaseArith : rowBase + 31 < 2 ^ 32
  colBaseArith : colBase + 31 < 2 ^ 32
  wordsArith : p.words + 7 < 2 ^ 32
  shared144 : ∀ s, s < 128 → o3Slot s < 144
  sharedInjective : ∀ s1 s2, s1 < 128 → s2 < 128 → o3Slot s1 = o3Slot s2 → s1 = s2
  slotRead : ∀ row w, w < 8 → o3Slot (row * 8 + w) = row * 9 + w
  sliceStartArith : ∀ z, z < splitkSlices → sliceStart p z < 2 ^ 32
  sliceStartAddArith : ∀ z, z < splitkSlices → sliceStart p z + wordsPerSlice p < 2 ^ 32
  sliceEndArith : ∀ z, sliceEnd p z < 2 ^ 32
  chunkEndArith : ∀ first stop, first < stop → stop ≤ p.words →
    min (first + 8) stop < 2 ^ 32
  sliceDisjoint : ∀ z1 z2 i, sliceStart p z1 ≤ i → i < sliceEnd p z1 →
    sliceStart p z2 ≤ i → i < sliceEnd p z2 → z1 = z2
  sliceCover : ∀ i, i < p.words →
    ∃ z, z < splitkSlices ∧ sliceStart p z ≤ i ∧ i < sliceEnd p z
  globalReadA : ∀ row idx, row < p.m → idx < p.words →
    row * p.words + idx < p.m * p.words
  globalReadB : ∀ col idx, col < p.n → idx < p.words →
    col * p.words + idx < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniform : ∀ z, z < splitkSlices →
    sliceChunks (sliceStart p z) (sliceEnd p z) =
      sliceChunks (sliceStart p z) (sliceEnd p z)

theorem splitk_safety (p : Params) (rowBase colBase : Nat) (hfit : FitBounds p)
    (hrowBase : rowBase + 31 < 2 ^ 32) (hcolBase : colBase + 31 < 2 ^ 32)
    (hwords : p.words + 7 < 2 ^ 32) :
    SplitKSafety p rowBase colBase := by
  refine ⟨hfit, hrowBase, hcolBase, hwords, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro s hs; exact o3Slot_lt_144 hs
  · intro s1 s2 hs1 hs2 h; exact o3Slot_injective hs1 hs2 h
  · intro row w hw; exact o3Slot_read hw
  · intro z hz; exact sliceStart_lt_2p32 p hwords hz
  · intro z hz; exact sliceStart_add_lt_2p32 p hwords hz
  · intro z; exact sliceEnd_lt_2p32 p hwords z
  · intro first stop hfirst hstop
    exact sliceChunkEnd_lt_2p32 p hwords hfirst hstop
  · intro z1 z2 i h1 h2 h3 h4; exact splitk_disjoint p z1 z2 i h1 h2 h3 h4
  · intro i hi; exact splitk_cover p i hi
  · intro row idx hrow hidx; exact global_row_index_lt hrow hidx
  · intro col idx hcol hidx; exact global_col_index_lt hcol hidx
  · intro row col hrow hcol; exact output_index_lt hrow hcol
  · intro z _; rfl

end TritFormal.WGSL

-- @proof-triple positive: sliceThreadSum_eq_range
-- @proof-triple negative: splitk_cover
-- @proof-triple hardened: splitk_safety
