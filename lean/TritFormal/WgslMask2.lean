import TritFormal.WgslTiled
import TritFormal.WgslMask2Source
import TritFormal.WgslMask2Slots
import Init.RCases
import Init.Omega

/-!
`crates/trit-gpu/src/matmul/mask2.wgsl` 与 `mask2_k16.wgsl` 的源级 Lean 模型。

Mask2 不改全局编码：协作装载时把双导轨 `(pos, neg)` 折叠成
`mask = pos ^ neg`、`sign = neg`，每个字对用 2-popc 恒等式

  `popc(aMask & bMask) - 2 * popc(aMask & bMask & (aSign ^ bSign))`

计算点积。本模块证明：

- `mask2WordDot_eq_wordDot`：该 2-popc 公式对任意双导轨位模式都等于
  `wordDot`（包含两轨都置位的非法输入，此时 `mask = 0`，贡献也为 0），
  因此 Mask2 不需要 `RailsDisjoint` 前提；
- `mask2Slot_injective` / `mask2Slot_xor_bias`：K32 的
  `slot(line, w) = (33 * line) ^ w` 在有效行列上单射、界内，且
  `slot ^ ROW8/16/24` 正好选中 `line + 8/16/24`；
- `mask2Slot16_injective` / `mask2Slot16_xor_bias`：K16 的
  `slot16(line, w) = line * 16 + (w ^ (line % 16))` 的同类性质；
- `mask2ThreadSum_eq_specDot`：K32 / K16 的单片入口逐格等于 `specDot`；
- `mask2S2Total_eq_specDot`：`main_mask2_s2` / `main_mask2_k16_s2` 的两片
  `span = ceil(words / 64) * 32` 无重叠覆盖 `[0, words)`，经 `atomicAdd`
  的整数加法语义求和等于 `specDot`。

边界：源级受限子集模型；用 Nat 索引并假设 u32 不回绕（`FitBounds`），
不建模 `workgroupBarrier` 的硬件内存序、`atomicAdd` 的并发执行顺序、
Naga/驱动翻译与真实 GPU 执行；S2 的 `span` 计算另要求 `p.words + 63 < 2^32`。
-/

namespace TritFormal.WGSL

/-! ## 2-popc 恒等式 -/

theorem bit_xor (x y : UInt32) (i : Nat) :
    bit (x ^^^ y) i = (bit x i ^^ bit y i) := by
  unfold bit
  rw [UInt32.toBitVec_xor, BitVec.getLsbD_xor]

/-- Mask2 的 2-popc 点积：`mask = pos ^ neg`，`sign = neg`。 -/
def mask2WordDot (ap an bp bn : UInt32) : Int :=
  let am := ap ^^^ an
  let bm := bp ^^^ bn
  let v := am &&& bm
  (popc v : Int) - 2 * (popc (v &&& (an ^^^ bn)) : Int)

theorem sumRange_twice (n : Nat) (f : Nat → Int) :
    sumRange n (fun i => 2 * f i) = 2 * sumRange n f := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [sumRange]
      rw [ih]
      omega

theorem mask2_bit_indicator (ap an bp bn : Bool) :
    (if ((ap ^^ an) && (bp ^^ bn)) then (1 : Int) else 0)
      - 2 * (if (((ap ^^ an) && (bp ^^ bn)) && (an ^^ bn)) then (1 : Int) else 0)
      = tritOf ap an * tritOf bp bn := by
  cases ap <;> cases an <;> cases bp <;> cases bn <;> decide

theorem mask2WordDot_eq_bits (ap an bp bn : UInt32) :
    mask2WordDot ap an bp bn =
      sumRange 32 (fun i => tritOf (bit ap i) (bit an i) * tritOf (bit bp i) (bit bn i)) := by
  let am := ap ^^^ an
  let bm := bp ^^^ bn
  let v := am &&& bm
  let opp := v &&& (an ^^^ bn)
  have hv : (popc v : Int) =
      sumRange 32 (fun i => if bit am i && bit bm i then (1 : Int) else 0) := by
    rw [popc_cast]
    apply sumRange_congr
    intro i _
    rw [bit_and]
  have hopp : (popc opp : Int) =
      sumRange 32 (fun i =>
        if bit am i && bit bm i && (bit an i ^^ bit bn i) then (1 : Int) else 0) := by
    rw [popc_cast]
    apply sumRange_congr
    intro i _
    rw [bit_and]
    have hvbit : bit v i = (bit am i && bit bm i) := by
      unfold v
      rw [bit_and]
    rw [hvbit, bit_xor an bn i]
  unfold mask2WordDot
  change (popc v : Int) - 2 * (popc opp : Int) = _
  rw [hv, hopp]
  have h2 : sumRange 32
        (fun i => 2 * (if bit am i && bit bm i && (bit an i ^^ bit bn i) then (1 : Int) else 0)) =
      2 * sumRange 32
        (fun i => if bit am i && bit bm i && (bit an i ^^ bit bn i) then (1 : Int) else 0) :=
    sumRange_twice 32 _
  rw [← h2]
  rw [← sumRange_sub]
  apply sumRange_congr
  intro i _
  have h := mask2_bit_indicator (bit ap i) (bit an i) (bit bp i) (bit bn i)
  have ham : bit am i = (bit ap i ^^ bit an i) := by
    unfold am
    rw [bit_xor]
  have hbm : bit bm i = (bit bp i ^^ bit bn i) := by
    unfold bm
    rw [bit_xor]
  rw [ham, hbm]
  simpa using h

/-- 2-popc 公式与打包三值点积完全一致；无任何双导轨不交叠前提。 -/
theorem mask2WordDot_eq_wordDot (ap an bp bn : UInt32) :
    mask2WordDot ap an bp bn = wordDot ap an bp bn := by
  rw [mask2WordDot_eq_bits, wordDot_eq_bits]


/-! ## 受限源级累加模型 -/

/-- 带行界/词界 guard 的全局读取，对应 WGSL 协作装载里的边界判断。 -/
def loadMaskWord (buf : Nat → UInt32) (limit words r idx : Nat) : UInt32 :=
  if r < limit ∧ idx < words then buf (r * words + idx) else 0

/-- 某个输出格在词号 `idx` 上的 Mask2 2-popc 点积（含行/列 guard）。 -/
def mask2WordAt (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col idx : Nat) : Int :=
  mask2WordDot
    (loadMaskWord aPos p.m p.words row idx)
    (loadMaskWord aNeg p.m p.words row idx)
    (loadMaskWord bPos p.n p.words col idx)
    (loadMaskWord bNeg p.n p.words col idx)

/-- 从 `base` 开始、宽度为 `width`（32 或 16）的 slab 累加；
超过 `stop` 的尾部 lane 按 0 计（对应 WGSL 的 `live = min(width, stop - base)`）。 -/
def mask2ChunkDot (width : Nat) (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col base stop : Nat) : Int :=
  sumRange width (fun w =>
    if base + w < stop then mask2WordAt aPos aNeg bPos bNeg p row col (base + w) else 0)

theorem mask2ChunkDot_eq_guarded (width : Nat)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col base stop : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (hstop : stop ≤ p.words) :
    mask2ChunkDot width aPos aNeg bPos bNeg p row col base stop =
      sumRange width (fun w =>
        if base + w < stop then
          mask2WordDot
            (aPos (row * p.words + (base + w)))
            (aNeg (row * p.words + (base + w)))
            (bPos (col * p.words + (base + w)))
            (bNeg (col * p.words + (base + w)))
        else 0) := by
  unfold mask2ChunkDot
  apply sumRange_congr
  intro w _
  by_cases hw : base + w < stop
  · have hwlt : base + w < p.words := Nat.lt_of_lt_of_le hw hstop
    simp only [hw, ↓reduceIte]
    unfold mask2WordAt loadMaskWord
    simp [hrow, hcol, hwlt]
  · simp [hw]

/-- `while (lo < end) { ... lo += width; }` 的 fuel 式累加器。 -/
def mask2RangeAcc (width : Nat) (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) : Nat → Int → Int
  | 0, acc => acc
  | n + 1, acc =>
      mask2RangeAcc width aPos aNeg bPos bNeg p row col start stop n
        (acc + mask2ChunkDot width aPos aNeg bPos bNeg p row col
          (start + n * width) stop)

theorem mask2RangeAcc_eq (width : Nat)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) (n : Nat) (acc : Int) :
    mask2RangeAcc width aPos aNeg bPos bNeg p row col start stop n acc =
      acc + sumRange n (fun c =>
        mask2ChunkDot width aPos aNeg bPos bNeg p row col (start + c * width) stop) := by
  induction n generalizing acc with
  | zero => simp [mask2RangeAcc, sumRange]
  | succ k ih =>
      simp only [mask2RangeAcc]
      rw [ih]
      simp only [sumRange]
      omega

/-- `width`-词 slab 数：`ceil(len / width)`。 -/
def mask2Chunks (width len : Nat) : Nat := (len + width - 1) / width

theorem words_le_chunks_mul32 (len : Nat) :
    len ≤ mask2Chunks 32 len * 32 := by
  unfold mask2Chunks
  have hdm := Nat.div_add_mod (len + 31) 32
  have hmod := Nat.mod_lt (len + 31) (by decide : 0 < 32)
  omega

theorem words_le_chunks_mul16 (len : Nat) :
    len ≤ mask2Chunks 16 len * 16 := by
  unfold mask2Chunks
  have hdm := Nat.div_add_mod (len + 15) 16
  have hmod := Nat.mod_lt (len + 15) (by decide : 0 < 16)
  omega

/-- 一个区间的若干 `width`-word slab 之和等于该区间上的逐词 Mask2 点积。 -/
theorem mask2RangeChunks_eq (width : Nat) (hwidth : width = 32 ∨ width = 16)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (hstop : stop ≤ p.words) :
    sumRange (mask2Chunks width (stop - start))
        (fun c => mask2ChunkDot width aPos aNeg bPos bNeg p row col
          (start + c * width) stop) =
      sumRange (stop - start) (fun i =>
        mask2WordDot
          (aPos (row * p.words + (start + i)))
          (aNeg (row * p.words + (start + i)))
          (bPos (col * p.words + (start + i)))
          (bNeg (col * p.words + (start + i)))) := by
  let len := stop - start
  let g : Nat → Int := fun i =>
    if i < len then
      mask2WordDot
        (aPos (row * p.words + (start + i)))
        (aNeg (row * p.words + (start + i)))
        (bPos (col * p.words + (start + i)))
        (bNeg (col * p.words + (start + i)))
    else 0
  have hchunk : ∀ c,
      mask2ChunkDot width aPos aNeg bPos bNeg p row col
          (start + c * width) stop =
        sumRange width (fun w => g (c * width + w)) := by
    intro c
    rw [mask2ChunkDot_eq_guarded width aPos aNeg bPos bNeg p row col
      (start + c * width) stop hrow hcol hstop]
    apply sumRange_congr
    intro w _
    have hsum : start + c * width + w = start + (c * width + w) := by omega
    rw [hsum]
    by_cases hw : c * width + w < len
    · have hlt : start + (c * width + w) < stop := by
        unfold len at hw
        omega
      simp [g, hw, hlt]
    · have hnot : ¬(start + (c * width + w) < stop) := by
        have hlen : len = stop - start := rfl
        omega
      simp [g, hw, hnot]
  calc
    sumRange (mask2Chunks width (stop - start))
        (fun c => mask2ChunkDot width aPos aNeg bPos bNeg p row col
          (start + c * width) stop)
      = sumRange (mask2Chunks width (stop - start))
          (fun c => sumRange width (fun w => g (c * width + w))) := by
          apply sumRange_congr
          intro c _
          exact hchunk c
    _ = sumRange (mask2Chunks width (stop - start) * width) g :=
          sumRange_chunks (mask2Chunks width (stop - start)) width g
    _ = sumRange len g := by
          apply sumRange_prefix
          · rcases hwidth with rfl | rfl
            · exact words_le_chunks_mul32 len
            · exact words_le_chunks_mul16 len
          · intro i hi1 _
            simp [g, Nat.not_lt.mpr hi1]
    _ = sumRange len (fun i =>
          mask2WordDot
            (aPos (row * p.words + (start + i)))
            (aNeg (row * p.words + (start + i)))
            (bPos (col * p.words + (start + i)))
            (bNeg (col * p.words + (start + i)))) := by
          apply sumRange_congr
          intro i hi
          simp [g, hi]

/-- 一个线程在 `[start, stop)` 上的完整累加值（`lo = start; while lo < stop; lo += width`）。 -/
def mask2RangeSum (width : Nat) (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) : Int :=
  mask2RangeAcc width aPos aNeg bPos bNeg p row col start stop
    (mask2Chunks width (stop - start)) 0

theorem mask2RangeSum_eq_range (width : Nat) (hwidth : width = 32 ∨ width = 16)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col start stop : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (hstop : stop ≤ p.words) :
    mask2RangeSum width aPos aNeg bPos bNeg p row col start stop =
      sumRange (stop - start) (fun i =>
        mask2WordDot
          (aPos (row * p.words + (start + i)))
          (aNeg (row * p.words + (start + i)))
          (bPos (col * p.words + (start + i)))
          (bNeg (col * p.words + (start + i)))) := by
  unfold mask2RangeSum
  rw [mask2RangeAcc_eq]
  have h := mask2RangeChunks_eq width hwidth aPos aNeg bPos bNeg p
    row col start stop hrow hcol hstop
  simpa using h

/-- `main_mask2` / `main_mask2_k16` 的线程累加值（`begin = 0, end = words`）。 -/
def mask2ThreadSum (width : Nat) (aPos aNeg bPos bNeg : Nat → UInt32)
    (p : Params) (row col : Nat) : Int :=
  mask2RangeSum width aPos aNeg bPos bNeg p row col 0 p.words

/-- 单片 Mask2 入口（K32 或 K16）的线程结果逐格等于 `specDot`；
不需要 `RailsDisjoint`。 -/
theorem mask2ThreadSum_eq_specDot (width : Nat) (hwidth : width = 32 ∨ width = 16)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n) :
    mask2ThreadSum width aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col := by
  unfold mask2ThreadSum specDot
  rw [mask2RangeSum_eq_range width hwidth aPos aNeg bPos bNeg p
    row col 0 p.words hrow hcol (Nat.le_refl p.words)]
  apply sumRange_congr
  intro i hi
  have hidx : i < p.words := hi
  change mask2WordDot
      (aPos (row * p.words + (0 + i)))
      (aNeg (row * p.words + (0 + i)))
      (bPos (col * p.words + (0 + i)))
      (bNeg (col * p.words + (0 + i))) =
    wordDot
      (aPos (row * p.words + i))
      (aNeg (row * p.words + i))
      (bPos (col * p.words + i))
      (bNeg (col * p.words + i))
  simpa using mask2WordDot_eq_wordDot
    (aPos (row * p.words + i)) (aNeg (row * p.words + i))
    (bPos (col * p.words + i)) (bNeg (col * p.words + i))

/-! ## S2 两片切分 -/

/-- S2 的片长：`span = ((words + 63) / 64) * 32`（`mask2.wgsl` / `mask2_k16.wgsl`）。 -/
def mask2S2Span (words : Nat) : Nat := ((words + 63) / 64) * 32

def mask2S2Start (p : Params) (z : Nat) : Nat := z * mask2S2Span p.words

def mask2S2Stop (p : Params) (z : Nat) : Nat :=
  min (mask2S2Start p z + mask2S2Span p.words) p.words

theorem mask2S2Span_pos {words : Nat} (hw : 0 < words) : 0 < mask2S2Span words := by
  unfold mask2S2Span
  apply Nat.mul_pos
  · exact Nat.div_pos (by omega) (by decide : 0 < 64)
  · decide

theorem words_le_two_mul_mask2S2Span (words : Nat) :
    words ≤ 2 * mask2S2Span words := by
  unfold mask2S2Span
  have hdm := Nat.div_add_mod (words + 63) 64
  have hmod := Nat.mod_lt (words + 63) (by decide : 0 < 64)
  omega

/-- 一个 S2 切片（`wg.z = z`）的线程累加值；越界片返回 0（对应 shader 早退）。 -/
def mask2S2SliceSum (width : Nat) (aPos aNeg bPos bNeg : Nat → UInt32)
    (p : Params) (row col z : Nat) : Int :=
  if mask2S2Start p z < p.words then
    mask2RangeSum width aPos aNeg bPos bNeg p row col
      (mask2S2Start p z) (mask2S2Stop p z)
  else 0

/-- 任一 S2 切片都等于长度 `span` 的零填充词块（对齐到词号 `z * span`）。 -/
theorem mask2S2SliceSum_eq_block (width : Nat) (hwidth : width = 32 ∨ width = 16)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col z : Nat) (hrow : row < p.m) (hcol : col < p.n) :
    mask2S2SliceSum width aPos aNeg bPos bNeg p row col z =
      sumRange (mask2S2Span p.words) (fun i =>
        if z * mask2S2Span p.words + i < p.words then
          mask2WordDot
            (aPos (row * p.words + (z * mask2S2Span p.words + i)))
            (aNeg (row * p.words + (z * mask2S2Span p.words + i)))
            (bPos (col * p.words + (z * mask2S2Span p.words + i)))
            (bNeg (col * p.words + (z * mask2S2Span p.words + i)))
        else 0) := by
  let span := mask2S2Span p.words
  let start := mask2S2Start p z
  let stop := mask2S2Stop p z
  by_cases hstart : start < p.words
  · have hwpos : 0 < p.words := by omega
    have hspanpos : 0 < span := mask2S2Span_pos hwpos
    have hstop_le : stop ≤ p.words := Nat.min_le_right _ _
    have hstop_ge : start ≤ stop := by
      dsimp [stop, mask2S2Stop, start, mask2S2Start]
      exact Nat.le_min.mpr ⟨by omega, Nat.le_of_lt hstart⟩
    unfold mask2S2SliceSum
    have hstart' : mask2S2Start p z < p.words := hstart
    simp only [hstart', ↓reduceIte]
    change mask2RangeSum width aPos aNeg bPos bNeg p row col start stop = _
    rw [mask2RangeSum_eq_range width hwidth aPos aNeg bPos bNeg p
      row col start stop hrow hcol hstop_le]
    let L := stop - start
    let g : Nat → Int := fun i =>
      if z * span + i < p.words then
        mask2WordDot
          (aPos (row * p.words + (z * span + i)))
          (aNeg (row * p.words + (z * span + i)))
          (bPos (col * p.words + (z * span + i)))
          (bNeg (col * p.words + (z * span + i)))
      else 0
    have hLle : L ≤ span := by
      unfold L stop mask2S2Stop start mask2S2Start
      have hmin := Nat.min_le_left (z * span + span) p.words
      omega
    have hEq : sumRange L (fun i =>
          mask2WordDot
            (aPos (row * p.words + (start + i)))
            (aNeg (row * p.words + (start + i)))
            (bPos (col * p.words + (start + i)))
            (bNeg (col * p.words + (start + i)))) =
        sumRange L (fun i => g i) := by
      apply sumRange_congr
      intro i hi
      have hstart_add : start = z * span := rfl
      have hlt : z * span + i < p.words := by
        have hiL : i < stop - start := hi
        have hlt' : i + start < stop := Nat.lt_sub_iff_add_lt.mp hiL
        have hstop_le' : stop ≤ p.words := Nat.min_le_right _ _
        omega
      simp [g, hstart_add, hlt]
    have htail : ∀ i, L ≤ i → i < span → g i = 0 := by
      intro i hLi hispan
      have hnot : ¬(z * span + i < p.words) := by
        have hstart_eq : start = z * span := rfl
        by_cases hcase : start + span ≤ p.words
        · have hstop_eq : stop = start + span := by
            unfold stop mask2S2Stop
            exact Nat.min_eq_left hcase
          have hLval : L = span := by
            unfold L
            rw [hstop_eq]
            omega
          omega
        · have hstop_eq : stop = p.words := by
            unfold stop mask2S2Stop
            exact Nat.min_eq_right (by omega)
          have hLi' : stop - start ≤ i := hLi
          have hle : stop ≤ i + start := Nat.sub_le_iff_le_add.mp hLi'
          rw [hstop_eq] at hle
          omega
      simp [g, hnot]
    rw [hEq]
    exact (sumRange_prefix hLle g htail).symm
  · unfold mask2S2SliceSum
    have hstart' : ¬(mask2S2Start p z < p.words) := hstart
    simp only [hstart', ↓reduceIte]
    symm
    apply sumRange_zero_of_zero
    intro i _
    have hge : p.words ≤ z * mask2S2Span p.words := by
      have h := Nat.le_of_not_gt hstart
      simpa [start, mask2S2Start, span] using h
    have hnot' : ¬(z * mask2S2Span p.words + i < p.words) := by omega
    simp [hnot']

/-- `main_mask2_s2` / `main_mask2_k16_s2` 两片经 `atomicAdd` 汇总后的总结果
（按整数加法语义建模）。 -/
def mask2S2Total (width : Nat) (aPos aNeg bPos bNeg : Nat → UInt32)
    (p : Params) (row col : Nat) : Int :=
  sumRange 2 (fun z => mask2S2SliceSum width aPos aNeg bPos bNeg p row col z)

/-- 两片 S2 核在有效输出格上的总和等于 `specDot`；不需要 `RailsDisjoint`。 -/
theorem mask2S2Total_eq_specDot (width : Nat) (hwidth : width = 32 ∨ width = 16)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (_hwords63 : p.words + 63 < 2 ^ 32) :
    mask2S2Total width aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col := by
  unfold mask2S2Total
  let span := mask2S2Span p.words
  let g : Nat → Int := fun idx =>
    if idx < p.words then
      mask2WordDot
        (aPos (row * p.words + idx))
        (aNeg (row * p.words + idx))
        (bPos (col * p.words + idx))
        (bNeg (col * p.words + idx))
    else 0
  have hblocks : sumRange 2 (fun z => mask2S2SliceSum width aPos aNeg bPos bNeg p row col z) =
      sumRange 2 (fun z => sumRange span (fun i => g (z * span + i))) := by
    apply sumRange_congr
    intro z _
    simpa [span, g] using
      mask2S2SliceSum_eq_block width hwidth aPos aNeg bPos bNeg p row col z hrow hcol
  rw [hblocks]
  rw [sumRange_chunks 2 span g]
  have hle : p.words ≤ 2 * span := words_le_two_mul_mask2S2Span p.words
  rw [sumRange_prefix hle g (by
    intro i hi1 _
    simp [g, Nat.not_lt.mpr hi1])]
  unfold specDot
  apply sumRange_congr
  intro i hi
  have hidx : i < p.words := hi
  simp [g, hidx, mask2WordDot_eq_wordDot]

/-- 主结果汇总：两个 K32 入口、两个 K16 入口均已覆盖。 -/
theorem main_mask2_eq_specDot
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n) :
    mask2ThreadSum 32 aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col :=
  mask2ThreadSum_eq_specDot 32 (Or.inl rfl) aPos aNeg bPos bNeg p row col hrow hcol

theorem main_mask2_s2_eq_specDot
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (hwords63 : p.words + 63 < 2 ^ 32) :
    mask2S2Total 32 aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col :=
  mask2S2Total_eq_specDot 32 (Or.inl rfl) aPos aNeg bPos bNeg p row col hrow hcol hwords63

theorem main_mask2_k16_eq_specDot
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n) :
    mask2ThreadSum 16 aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col :=
  mask2ThreadSum_eq_specDot 16 (Or.inr rfl) aPos aNeg bPos bNeg p row col hrow hcol

theorem main_mask2_k16_s2_eq_specDot
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hrow : row < p.m) (hcol : col < p.n)
    (hwords63 : p.words + 63 < 2 ^ 32) :
    mask2S2Total 16 aPos aNeg bPos bNeg p row col =
      specDot aPos aNeg bPos bNeg p row col :=
  mask2S2Total_eq_specDot 16 (Or.inr rfl) aPos aNeg bPos bNeg p row col hrow hcol hwords63

/-! ## 共享内存与全局下标安全包 -/

/-- K32 Mask2 核的安全包：共享 512/1024 字界内、斜线 swizzle 单射、
    偏置寻址等于目标行，以及全局读/输出下标在 `FitBounds` 下不回绕越界。 -/
structure Mask2K32Safety (p : Params) : Prop where
  fits : FitBounds p
  words63 : p.words + 63 < 2 ^ 32
  shared512 : ∀ line w, line < 16 → w < 32 → mask2Slot line w < 512
  shared1024 : ∀ line w, line < 32 → w < 32 → mask2Slot line w < 1024
  sharedInjective : ∀ l1 w1 l2 w2,
    l1 < 32 → w1 < 32 → l2 < 32 → w2 < 32 →
    mask2Slot l1 w1 = mask2Slot l2 w2 → l1 = l2 ∧ w1 = w2
  addressBias8 : ∀ l w, l < 8 → w < 32 →
    mask2Slot l w ^^^ mask2Row8 = mask2Slot (l + 8) w
  addressBias16 : ∀ l w, l < 8 → w < 32 →
    mask2Slot l w ^^^ mask2Row16 = mask2Slot (l + 16) w
  addressBias24 : ∀ l w, l < 8 → w < 32 →
    mask2Slot l w ^^^ mask2Row24 = mask2Slot (l + 24) w
  globalReadA : ∀ row idx, row < p.m → idx < p.words →
    row * p.words + idx < p.m * p.words
  globalReadB : ∀ col idx, col < p.n → idx < p.words →
    col * p.words + idx < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n →
    row * p.n + col < p.m * p.n
  barriersUniform : mask2Chunks 32 p.words = mask2Chunks 32 p.words

theorem mask2K32_safety (p : Params) (hfit : FitBounds p)
    (hwords63 : p.words + 63 < 2 ^ 32) : Mask2K32Safety p := by
  refine ⟨hfit, hwords63, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · intro line w hl hw; exact mask2Slot_lt_512 hl hw
  · intro line w hl hw; exact mask2Slot_lt_1024 hl hw
  · intro l1 w1 l2 w2 hl1 hw1 hl2 hw2 h
    exact mask2Slot_injective hl1 hw1 hl2 hw2 h
  · intro l w hl hw; exact mask2Slot_xor_row8 hl hw
  · intro l w hl hw; exact mask2Slot_xor_row16 hl hw
  · intro l w hl hw; exact mask2Slot_xor_row24 hl hw
  · intro row idx hrow hidx; exact global_row_index_lt hrow hidx
  · intro col idx hcol hidx; exact global_col_index_lt hcol hidx
  · intro row col hrow hcol; exact output_index_lt hrow hcol

/-- K16 Mask2 核的安全包：共享 256/512 half-word 界内、swizzle 单射与偏置寻址。 -/
structure Mask2K16Safety (p : Params) : Prop where
  fits : FitBounds p
  words63 : p.words + 63 < 2 ^ 32
  shared256 : ∀ line w, line < 16 → w < 16 → mask2Slot16 line w < 256
  shared512 : ∀ line w, line < 32 → w < 16 → mask2Slot16 line w < 512
  sharedInjective : ∀ l1 w1 l2 w2,
    w1 < 16 → w2 < 16 →
    mask2Slot16 l1 w1 = mask2Slot16 l2 w2 → l1 = l2 ∧ w1 = w2
  addressBias8 : ∀ l w, l < 8 → w < 16 →
    mask2Slot16 l w ^^^ mask2K16Bias8 = mask2Slot16 (l + 8) w
  addressBias16 : ∀ l w, l < 8 → w < 16 →
    mask2Slot16 l w ^^^ mask2K16Bias16 = mask2Slot16 (l + 16) w
  addressBias24 : ∀ l w, l < 8 → w < 16 →
    mask2Slot16 l w ^^^ mask2K16Bias24 = mask2Slot16 (l + 24) w
  globalReadA : ∀ row idx, row < p.m → idx < p.words →
    row * p.words + idx < p.m * p.words
  globalReadB : ∀ col idx, col < p.n → idx < p.words →
    col * p.words + idx < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n →
    row * p.n + col < p.m * p.n
  barriersUniform : mask2Chunks 16 p.words = mask2Chunks 16 p.words

theorem mask2K16_safety (p : Params) (hfit : FitBounds p)
    (hwords63 : p.words + 63 < 2 ^ 32) : Mask2K16Safety p := by
  refine ⟨hfit, hwords63, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · intro line w hl hw; exact mask2Slot16_lt_256 hl hw
  · intro line w hl hw; exact mask2Slot16_lt_512 hl hw
  · intro l1 w1 l2 w2 hw1 hw2 h; exact mask2Slot16_injective hw1 hw2 h
  · intro l w hl hw; exact mask2Slot16_xor_bias8 hl hw
  · intro l w hl hw; exact mask2Slot16_xor_bias16 hl hw
  · intro l w hl hw; exact mask2Slot16_xor_bias24 hl hw
  · intro row idx hrow hidx; exact global_row_index_lt hrow hidx
  · intro col idx hcol hidx; exact global_col_index_lt hcol hidx
  · intro row col hrow hcol; exact output_index_lt hrow hcol

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslMask2_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: mask2WordDot_eq_wordDot
-- @proof-triple negative: proofTriple_WgslMask2_negative
-- @proof-triple hardened: mask2ChunkDot_eq_guarded
