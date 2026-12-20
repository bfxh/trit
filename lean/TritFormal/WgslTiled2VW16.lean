import TritFormal.WgslTiled24
import TritFormal.WgslTiled2VW16Source
import Init.Omega
import Init.NotationExtra

/-!
`crates/trit-gpu/src/matmul.wgsl` 的剩余两个 2×2 变体：

- `main_tiled2v`：16×16 tile、8×8 workgroup、每线程 2×2 输出，8-word 段；
  共享内存把 pos/neg 打包成 `vec2<u32>`（128 槽），语义上仍是四张平面；
- `main_tiled2w16`：同结构，把 K 段从 8 word 换成 16 word（256 槽，4 个槽/线程）。

两者都沿用 `WgslTiled24.tiled2Row` / `tiled2Col` 的输出映射和 `WgslWord.wordDot`
的 4-popc 点积。模型把段宽参数化为 `width`，证明每个有效输出格累加值 = `specDot`；
另证明共享槽位装载/读取下标界与读槽的 `(line, word)` 布局。边界同前：u32 索引
按数学 Nat 建模（`FitBounds`），不覆盖 Naga/驱动翻译与真实 GPU 执行。
-/

namespace TritFormal.WGSL

/-- 段宽为 `width` 的 chunk 数 `ceil(words / width)`。 -/
def wideTiles (p : Params) (width : Nat) : Nat := (p.words + width - 1) / width

theorem words_le_wideTiles_mul (words width : Nat) (hwidth : 0 < width) :
    words ≤ ((words + width - 1) / width) * width := by
  have hd := Nat.div_add_mod (words + width - 1) width
  have hm := Nat.mod_lt (words + width - 1) hwidth
  have hd' : ((words + width - 1) / width) * width + (words + width - 1) % width =
      words + width - 1 := by
    rw [Nat.mul_comm]
    exact hd
  omega

/-- 段宽为 `width` 的显式 guard 全局读取。 -/
def wideLoadWord (buf : Nat → UInt32) (limit words width r chunk idx : Nat) : UInt32 :=
  if r < limit ∧ chunk * width + idx < words then
    buf (r * words + (chunk * width + idx))
  else 0

/-- 段宽为 `width` 的一段点积贡献。 -/
def wideChunkDot (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (width row col chunk : Nat) : Int :=
  sumRange width (fun w =>
    wordDot
      (wideLoadWord aPos p.m p.words width row chunk w)
      (wideLoadWord aNeg p.m p.words width row chunk w)
      (wideLoadWord bPos p.n p.words width col chunk w)
      (wideLoadWord bNeg p.n p.words width col chunk w))

/-- 段宽为 `width` 的外层 chunk 循环累加器。 -/
def wideChunkAcc (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (width row col : Nat) : Nat → Int → Int
  | 0, acc => acc
  | n + 1, acc =>
      wideChunkAcc aPos aNeg bPos bNeg p width row col n
        (acc + wideChunkDot aPos aNeg bPos bNeg p width row col n)

theorem wideChunkAcc_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (width row col : Nat) (n : Nat) (acc : Int) :
    wideChunkAcc aPos aNeg bPos bNeg p width row col n acc =
      acc + sumRange n
        (fun c => wideChunkDot aPos aNeg bPos bNeg p width row col c) := by
  induction n generalizing acc with
  | zero => simp [wideChunkAcc, sumRange]
  | succ k ih =>
      simp only [wideChunkAcc]
      rw [ih]
      simp only [sumRange]
      omega

/-- 段宽为 `width` 的线程累加值。 -/
def wideThreadSum (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (width row col : Nat) : Int :=
  wideChunkAcc aPos aNeg bPos bNeg p width row col (wideTiles p width) 0

theorem wideThreadSum_eq_range (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (width row col : Nat) :
    wideThreadSum aPos aNeg bPos bNeg p width row col =
      sumRange (wideTiles p width)
        (fun c => wideChunkDot aPos aNeg bPos bNeg p width row col c) := by
  unfold wideThreadSum
  rw [wideChunkAcc_eq]
  simp

/-- 任意段宽 `width > 0` 下，线程累加值等于打包三值点积 `specDot`。 -/
theorem wideThreadSum_eq_specDot (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (width row col : Nat) (hwidth : 0 < width)
    (hrow : row < p.m) (hcol : col < p.n) :
    wideThreadSum aPos aNeg bPos bNeg p width row col =
      specDot aPos aNeg bPos bNeg p row col := by
  rw [wideThreadSum_eq_range]
  let g : Nat → Int := fun idx =>
    if idx < p.words then
      wordDot (aPos (row * p.words + idx)) (aNeg (row * p.words + idx))
        (bPos (col * p.words + idx)) (bNeg (col * p.words + idx))
    else 0
  have hchunk : ∀ c, wideChunkDot aPos aNeg bPos bNeg p width row col c =
      sumRange width (fun w => g (c * width + w)) := by
    intro c
    unfold wideChunkDot
    apply sumRange_congr
    intro w _
    unfold wideLoadWord g
    have hA : (row < p.m ∧ c * width + w < p.words) ↔ c * width + w < p.words := by
      constructor
      · intro h; exact h.2
      · intro h; exact ⟨hrow, h⟩
    have hB : (col < p.n ∧ c * width + w < p.words) ↔ c * width + w < p.words := by
      constructor
      · intro h; exact h.2
      · intro h; exact ⟨hcol, h⟩
    simp only [hA, hB]
    by_cases hw : c * width + w < p.words
    · simp [hw]
    · simp [hw, wordDot_zero_left]
  rw [sumRange_congr (fun c _ => hchunk c)]
  rw [sumRange_chunks]
  have hle : p.words ≤ wideTiles p width * width := by
    simpa [wideTiles] using words_le_wideTiles_mul p.words width hwidth
  rw [sumRange_prefix hle g]
  · apply sumRange_congr
    intro i hi
    simp [g, hi]
  · intro i hi1 _
    simp [g, Nat.not_lt.mpr hi1]

/-- `main_tiled2v` 每线程 2×2 累加值。 -/
def tiled2vThreadSum (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Int :=
  wideThreadSum aPos aNeg bPos bNeg p 8 row col

/-- `main_tiled2w16` 每线程 2×2 累加值。 -/
def tiled2w16ThreadSum (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Int :=
  wideThreadSum aPos aNeg bPos bNeg p 16 row col

/-- `main_tiled2v` 每个有效输出格（2×2 寄存器映射）等于 `specDot`。 -/
theorem tiled2v_thread_correct (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat)
    (_hi : i < 2) (_hj : j < 2)
    (hrow : tiled2Row rowBase lidY i < p.m)
    (hcol : tiled2Col colBase lidX j < p.n) :
    tiled2vThreadSum aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) =
      specDot aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) := by
  unfold tiled2vThreadSum
  exact wideThreadSum_eq_specDot aPos aNeg bPos bNeg p 8 _ _ (by decide) hrow hcol

/-- `main_tiled2w16` 每个有效输出格（2×2 寄存器映射）等于 `specDot`。 -/
theorem tiled2w16_thread_correct (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat)
    (_hi : i < 2) (_hj : j < 2)
    (hrow : tiled2Row rowBase lidY i < p.m)
    (hcol : tiled2Col colBase lidX j < p.n) :
    tiled2w16ThreadSum aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) =
      specDot aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) := by
  unfold tiled2w16ThreadSum
  exact wideThreadSum_eq_specDot aPos aNeg bPos bNeg p 16 _ _ (by decide) hrow hcol

/-- 行主序槽位 `line * width + w` 的除法/取模还原（`w < width`）。 -/
theorem slotDivMod {line w width : Nat} (hwidth : 0 < width) (hw : w < width) :
    (line * width + w) / width = line ∧ (line * width + w) % width = w := by
  have hdiv : (line * width + w) / width = line := by
    rw [Nat.mul_comm line width, Nat.mul_add_div hwidth]
    simp [Nat.div_eq_of_lt hw]
  have hmod : (line * width + w) % width = w := by
    rw [Nat.mul_comm line width, Nat.mul_add_mod_self_left width line w,
      Nat.mod_eq_of_lt hw]
  exact ⟨hdiv, hmod⟩

/-- 装载循环的槽位分解：`slot = idx + t * 64` 覆盖 `[0, blocks * 64)`。 -/
theorem loadSlot_decomp (slot blocks : Nat) (hs : slot < blocks * 64) :
    ∃ idx t, idx < 64 ∧ t < blocks ∧ slot = idx + t * 64 := by
  refine ⟨slot % 64, slot / 64, Nat.mod_lt _ (by decide : 0 < 64), ?_, ?_⟩
  · rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 64)]
    exact hs
  · have h := Nat.div_add_mod slot 64
    rw [Nat.mul_comm] at h
    omega

theorem tiled2v_load_slot_lt {lidY lidX t : Nat}
    (hy : lidY < 8) (hx : lidX < 8) (ht : t < 2) :
    tileIdx lidY lidX + t * 64 < 128 := by
  have h := tileIdx_lt_64 hy hx
  omega

theorem tiled2w16_load_slot_lt {lidY lidX t : Nat}
    (hy : lidY < 8) (hx : lidX < 8) (ht : t < 4) :
    tileIdx lidY lidX + t * 64 < 256 := by
  have h := tileIdx_lt_64 hy hx
  omega

theorem tiled2v_load_slot_decomp {slot : Nat} (hs : slot < 128) :
    ∃ idx t, idx < 64 ∧ t < 2 ∧ slot = idx + t * 64 := by
  simpa using loadSlot_decomp slot 2 (by omega)

theorem tiled2w16_load_slot_decomp {slot : Nat} (hs : slot < 256) :
    ∃ idx t, idx < 64 ∧ t < 4 ∧ slot = idx + t * 64 := by
  simpa using loadSlot_decomp slot 4 (by omega)

theorem tiled2v_read_slot_lt {lidY i w : Nat}
    (hy : lidY < 8) (hi : i < 2) (hw : w < 8) :
    (lidY * 2 + i) * 8 + w < 128 := by
  omega

theorem tiled2w16_read_slot_lt {lidY i w : Nat}
    (hy : lidY < 8) (hi : i < 2) (hw : w < 16) :
    (lidY * 2 + i) * 16 + w < 256 := by
  omega

theorem tiled2v_read_slot_layout {line w : Nat} (hw : w < 8) :
    (line * 8 + w) / 8 = line ∧ (line * 8 + w) % 8 = w :=
  slotDivMod (by decide) hw

theorem tiled2w16_read_slot_layout {line w : Nat} (hw : w < 16) :
    (line * 16 + w) / 16 = line ∧ (line * 16 + w) % 16 = w :=
  slotDivMod (by decide) hw

/-- 两个变体的共享槽位/全局访问安全包。 -/
structure Tiled2VW16Safety (p : Params) (rowBase colBase : Nat) : Prop where
  fits : FitBounds p
  rowBaseArith : rowBase + 15 < 2 ^ 32
  colBaseArith : colBase + 15 < 2 ^ 32
  loadSlotsV : ∀ idx t, idx < 64 → t < 2 → idx + t * 64 < 128
  readSlotsV : ∀ lidY i w, lidY < 8 → i < 2 → w < 8 → (lidY * 2 + i) * 8 + w < 128
  loadSlotsW16 : ∀ idx t, idx < 64 → t < 4 → idx + t * 64 < 256
  readSlotsW16 : ∀ lidY i w, lidY < 8 → i < 2 → w < 16 → (lidY * 2 + i) * 16 + w < 256
  globalReadA : ∀ row idx, row < p.m → idx < p.words → row * p.words + idx < p.m * p.words
  globalReadB : ∀ col idx, col < p.n → idx < p.words → col * p.words + idx < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniformV : wideTiles p 8 = wideTiles p 8
  barriersUniformW16 : wideTiles p 16 = wideTiles p 16

theorem tiled2vw16_safety (p : Params) (rowBase colBase : Nat) (hfit : FitBounds p)
    (hrowBase : rowBase + 15 < 2 ^ 32) (hcolBase : colBase + 15 < 2 ^ 32) :
    Tiled2VW16Safety p rowBase colBase := by
  refine ⟨hfit, hrowBase, hcolBase, ?_, ?_, ?_, ?_, ?_, ?_, ?_, rfl, rfl⟩
  · intro idx t hi ht; omega
  · intro lidY i w hy hi hw; omega
  · intro idx t hi ht; omega
  · intro lidY i w hy hi hw; omega
  · intro row idx hrow hidx; exact global_row_index_lt hrow hidx
  · intro col idx hcol hidx; exact global_col_index_lt hcol hidx
  · intro row col hrow hcol; exact output_index_lt hrow hcol

end TritFormal.WGSL

-- @proof-triple positive: tiled2v_thread_correct
-- @proof-triple negative: tiled2w16_load_slot_decomp
-- @proof-triple hardened: tiled2vw16_safety
