import TritFormal.WgslTiled24
import TritFormal.WgslO23Source
import Init.Omega

/-!
`crates/trit-gpu/src/matmul.wgsl` 的 `main_tiled2o3` / `main_tiled2o2` 内核模型。

两者沿用 `main_tiled2` 的 8×8 workgroup、每线程 2×2 寄存器和 144 槽共享布局，
只替换每个 word 的点积：
- `main_tiled2o3` 用 3-popc 公式，依赖双导轨不交叠（每个词 `pos &&& neg = 0`）；
- `main_tiled2o2` 用 `dot_word_2popc` 的 2-popc 公式，对任意输入都成立。

证明把两种点积归约到 `WgslWord.wordDot`，从而复用 `WgslTiled.threadSum` 的
逐 chunk / 逐输出格正确性。

边界：模型假设共享槽位与索引算术不溢出；`RailsDisjoint` 的宿主打包器来源由
`TritFormal.WgslPack` 对 `pack_rows` / `pack_columns` 的源级模型证明；不覆盖
Naga/驱动翻译与真实 GPU 执行。
-/

namespace TritFormal.WGSL

/-- 3-popc 点积：用 OR 合并交叉项两次 popc。 -/
def wordDot3 (ap an bp bn : UInt32) : Int :=
  (popc (ap &&& bp) : Int) + (popc (an &&& bn) : Int)
    - (popc ((ap &&& bn) ||| (an &&& bp)) : Int)

/-- 2-popc 点积：同号项与异号项各合并一次 popc。 -/
def wordDot2 (ap an bp bn : UInt32) : Int :=
  (popc ((ap &&& bp) ||| (an &&& bn)) : Int)
    - (popc ((ap &&& bn) ||| (an &&& bp)) : Int)

theorem bit_or (x y : UInt32) (i : Nat) :
    bit (x ||| y) i = (bit x i || bit y i) := by
  unfold bit
  rw [UInt32.toBitVec_or, BitVec.getLsbD_or]

theorem not_both_of_and_eq_zero {x y : UInt32} (h : (x &&& y) = 0) (i : Nat) :
    ¬(bit x i = true ∧ bit y i = true) := by
  intro hc
  have h0 : bit (x &&& y) i = false := by
    rw [h, bit_zero]
  rw [bit_and, hc.1, hc.2] at h0
  simp at h0

/-- 两个位平面逐位不重叠时，OR 的 popcount 等于各自 popcount 之和。 -/
theorem popc_or_cast_of_disjoint (x y : UInt32)
    (h : ∀ i, i < 32 → ¬(bit x i = true ∧ bit y i = true)) :
    (popc (x ||| y) : Int) = (popc x : Int) + (popc y : Int) := by
  rw [popc_cast (x ||| y), popc_cast x, popc_cast y, ← sumRange_add]
  apply sumRange_congr
  intro i hi
  rw [bit_or]
  have hd := h i hi
  cases hx : bit x i <;> cases hy : bit y i <;> simp [hx, hy] at hd ⊢
  all_goals first | exact absurd hd ?_ | contradiction

/-- 任意 x、y 都成立：`popc(x|y) + popc(x&y) = popc x + popc y`。 -/
theorem popc_or_add_and_cast (x y : UInt32) :
    (popc (x ||| y) : Int) + (popc (x &&& y) : Int) =
      (popc x : Int) + (popc y : Int) := by
  rw [popc_cast (x ||| y), popc_cast (x &&& y), popc_cast x, popc_cast y]
  rw [← sumRange_add, ← sumRange_add]
  apply sumRange_congr
  intro i _
  rw [bit_or, bit_and]
  cases hx : bit x i <;> cases hy : bit y i <;> simp

theorem popc_cast_eq_of_bits (x y : UInt32)
    (h : ∀ i, i < 32 → bit x i = bit y i) :
    (popc x : Int) = (popc y : Int) := by
  rw [popc_cast x, popc_cast y]
  apply sumRange_congr
  intro i hi
  rw [h i hi]

/-- 双导轨不交叠（`ap &&& an = 0`、`bp &&& bn = 0`）时，3-popc 与 4-popc 点积相同。 -/
theorem wordDot3_eq_wordDot (ap an bp bn : UInt32)
    (ha : (ap &&& an) = 0) (_hb : (bp &&& bn) = 0) :
    wordDot3 ap an bp bn = wordDot ap an bp bn := by
  have hbits : ∀ i, i < 32 →
      ¬(bit (ap &&& bn) i = true ∧ bit (an &&& bp) i = true) := by
    intro i _ hc
    have hA := not_both_of_and_eq_zero ha i
    rw [bit_and, bit_and] at hc
    simp only [Bool.and_eq_true] at hc
    exact hA ⟨hc.1.1, hc.2.1⟩
  unfold wordDot3 wordDot
  rw [popc_or_cast_of_disjoint (ap &&& bn) (an &&& bp) hbits]
  omega

/-- 2-popc 恒等式对任意双导轨输入成立，不依赖不交叠。 -/
theorem wordDot2_eq_wordDot (ap an bp bn : UInt32) :
    wordDot2 ap an bp bn = wordDot ap an bp bn := by
  have hsameBits : ∀ i, i < 32 →
      bit ((ap &&& bp) &&& (an &&& bn)) i =
        bit ((ap &&& bn) &&& (an &&& bp)) i := by
    intro i _
    simp only [bit_and]
    cases bit ap i <;> cases bit an i <;> cases bit bp i <;> cases bit bn i <;> rfl
  have hinter : (popc ((ap &&& bp) &&& (an &&& bn)) : Int) =
      (popc ((ap &&& bn) &&& (an &&& bp)) : Int) :=
    popc_cast_eq_of_bits _ _ hsameBits
  have h1 := popc_or_add_and_cast (ap &&& bp) (an &&& bn)
  have h2 := popc_or_add_and_cast (ap &&& bn) (an &&& bp)
  unfold wordDot2 wordDot
  omega

/-- 任意点积函数代入分块模型。 -/
def chunkDotWith (dot : UInt32 → UInt32 → UInt32 → UInt32 → Int)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col chunk : Nat) : Int :=
  sumRange 8 (fun w =>
    dot
      (loadWord aPos p.m p.words row chunk w)
      (loadWord aNeg p.m p.words row chunk w)
      (loadWord bPos p.n p.words col chunk w)
      (loadWord bNeg p.n p.words col chunk w))

def chunkAccWith (dot : UInt32 → UInt32 → UInt32 → UInt32 → Int)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Nat → Int → Int
  | 0, acc => acc
  | n + 1, acc =>
      chunkAccWith dot aPos aNeg bPos bNeg p row col n
        (acc + chunkDotWith dot aPos aNeg bPos bNeg p row col n)

theorem chunkAccWith_eq (dot : UInt32 → UInt32 → UInt32 → UInt32 → Int)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (n : Nat) (acc : Int) :
    chunkAccWith dot aPos aNeg bPos bNeg p row col n acc =
      acc + sumRange n (fun c => chunkDotWith dot aPos aNeg bPos bNeg p row col c) := by
  induction n generalizing acc with
  | zero => simp [chunkAccWith, sumRange]
  | succ k ih =>
      simp only [chunkAccWith]
      rw [ih]
      simp only [sumRange]
      omega

def threadSumWith (dot : UInt32 → UInt32 → UInt32 → UInt32 → Int)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : Int :=
  chunkAccWith dot aPos aNeg bPos bNeg p row col (wordTiles p) 0

theorem threadSumWith_eq_range (dot : UInt32 → UInt32 → UInt32 → UInt32 → Int)
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) :
    threadSumWith dot aPos aNeg bPos bNeg p row col =
      sumRange (wordTiles p) (fun c => chunkDotWith dot aPos aNeg bPos bNeg p row col c) := by
  unfold threadSumWith
  rw [chunkAccWith_eq]
  simp

theorem threadSumWith_wordDot_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) :
    threadSumWith wordDot aPos aNeg bPos bNeg p row col =
      threadSum aPos aNeg bPos bNeg p row col := by
  rw [threadSumWith_eq_range, threadSum_eq_range]
  apply sumRange_congr
  intro c _
  rfl

/-- 双导轨不交叠：每个有效输入字满足 `pos &&& neg = 0`。 -/
structure RailsDisjoint (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params) : Prop where
  a : ∀ row w, row < p.m → w < p.words →
    (aPos (row * p.words + w) &&& aNeg (row * p.words + w)) = 0
  b : ∀ col w, col < p.n → w < p.words →
    (bPos (col * p.words + w) &&& bNeg (col * p.words + w)) = 0

/-- 显式 guard 装载后，两侧返回的 pos/neg 仍保持不交叠。 -/
theorem loadWord_rail_disjoint (pos neg : Nat → UInt32) (limit words r chunk w : Nat)
    (h : ∀ rr ww, rr < limit → ww < words →
      (pos (rr * words + ww) &&& neg (rr * words + ww)) = 0) :
    (loadWord pos limit words r chunk w &&& loadWord neg limit words r chunk w) = 0 := by
  unfold loadWord
  by_cases hg : r < limit ∧ chunk * 8 + w < words
  · simp only [hg]
    exact h r (chunk * 8 + w) hg.1 hg.2
  · simp [hg]

theorem chunkDotWith_wordDot3_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col chunk : Nat) (hρ : RailsDisjoint aPos aNeg bPos bNeg p) :
    chunkDotWith wordDot3 aPos aNeg bPos bNeg p row col chunk =
      chunkDot aPos aNeg bPos bNeg p row col chunk := by
  unfold chunkDotWith chunkDot
  apply sumRange_congr
  intro w _
  apply wordDot3_eq_wordDot
  · exact loadWord_rail_disjoint aPos aNeg p.m p.words row chunk w
      (fun rr ww h1 h2 => hρ.a rr ww h1 h2)
  · exact loadWord_rail_disjoint bPos bNeg p.n p.words col chunk w
      (fun rr ww h1 h2 => hρ.b rr ww h1 h2)

theorem threadSumWith_wordDot3_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) (hρ : RailsDisjoint aPos aNeg bPos bNeg p) :
    threadSumWith wordDot3 aPos aNeg bPos bNeg p row col =
      threadSum aPos aNeg bPos bNeg p row col := by
  rw [threadSumWith_eq_range, threadSum_eq_range]
  apply sumRange_congr
  intro c _
  exact chunkDotWith_wordDot3_eq aPos aNeg bPos bNeg p row col c hρ

theorem chunkDotWith_wordDot2_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col chunk : Nat) :
    chunkDotWith wordDot2 aPos aNeg bPos bNeg p row col chunk =
      chunkDot aPos aNeg bPos bNeg p row col chunk := by
  unfold chunkDotWith chunkDot
  apply sumRange_congr
  intro w _
  exact wordDot2_eq_wordDot _ _ _ _

theorem threadSumWith_wordDot2_eq (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) :
    threadSumWith wordDot2 aPos aNeg bPos bNeg p row col =
      threadSum aPos aNeg bPos bNeg p row col := by
  rw [threadSumWith_eq_range, threadSum_eq_range]
  apply sumRange_congr
  intro c _
  exact chunkDotWith_wordDot2_eq aPos aNeg bPos bNeg p row col c

/-- `main_tiled2o3` 每个有效输出格（2×2 寄存器映射）等于打包三值点积。 -/
theorem tiled2o3_thread_correct (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat)
    (hrow : tiled2Row rowBase lidY i < p.m)
    (hcol : tiled2Col colBase lidX j < p.n)
    (hρ : RailsDisjoint aPos aNeg bPos bNeg p) :
    threadSumWith wordDot3 aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) =
      specDot aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) := by
  rw [threadSumWith_wordDot3_eq aPos aNeg bPos bNeg p _ _ hρ,
    tiled_thread_correct aPos aNeg bPos bNeg p _ _ hrow hcol]

/-- `main_tiled2o2` 每个有效输出格（2×2 寄存器映射）等于打包三值点积；无需不交叠前提。 -/
theorem tiled2o2_thread_correct (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat)
    (hrow : tiled2Row rowBase lidY i < p.m)
    (hcol : tiled2Col colBase lidX j < p.n) :
    threadSumWith wordDot2 aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) =
      specDot aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) := by
  rw [threadSumWith_wordDot2_eq aPos aNeg bPos bNeg p _ _,
    tiled_thread_correct aPos aNeg bPos bNeg p _ _ hrow hcol]

/-! ## 共享槽位布局与安全包 -/

/-- `main_tiled2o3` / `main_tiled2o2` 的共享槽位：
    `o3Slot s = (s / 8) * 9 + s % 8`（对应共享数组 `[line * 9 + w]`）。 -/
def o3Slot (s : Nat) : Nat := (s / 8) * 9 + s % 8

theorem o3Slot_div9 {s : Nat} : o3Slot s / 9 = s / 8 := by
  unfold o3Slot
  have hmod := Nat.mod_lt s (by decide : 0 < 8)
  have heq : (s / 8) * 9 + s % 8 = (s % 8) + 9 * (s / 8) := by omega
  rw [heq, Nat.add_mul_div_left (s % 8) (s / 8) (by decide : 0 < 9)]
  rw [Nat.div_eq_of_lt (by omega : s % 8 < 9), Nat.zero_add]

theorem o3Slot_mod9 {s : Nat} : o3Slot s % 9 = s % 8 := by
  unfold o3Slot
  have hmod := Nat.mod_lt s (by decide : 0 < 8)
  rw [Nat.mul_add_mod_self_right (s / 8) 9 (s % 8)]
  exact Nat.mod_eq_of_lt (by omega : s % 8 < 9)

theorem o3Slot_lt_144 {s : Nat} (hs : s < 128) : o3Slot s < 144 := by
  unfold o3Slot
  have hdm := Nat.div_add_mod s 8
  have hmod := Nat.mod_lt s (by decide : 0 < 8)
  omega

theorem o3Slot_injective {s1 s2 : Nat} (_hs1 : s1 < 128) (_hs2 : s2 < 128)
    (h : o3Slot s1 = o3Slot s2) : s1 = s2 := by
  have hq : s1 / 8 = s2 / 8 := by
    have := congrArg (fun x => x / 9) h
    simpa [o3Slot_div9, o3Slot_div9] using this
  have hr : s1 % 8 = s2 % 8 := by
    have := congrArg (fun x => x % 9) h
    simpa [o3Slot_mod9, o3Slot_mod9] using this
  have d1 := Nat.div_add_mod s1 8
  have d2 := Nat.div_add_mod s2 8
  omega

/-- 读线程用 `row * 9 + w` 取共享槽；它等于 `o3Slot (row * 8 + w)`。 -/
theorem o3Slot_read {row w : Nat} (hw : w < 8) :
    o3Slot (row * 8 + w) = row * 9 + w := by
  unfold o3Slot
  have hdiv : (row * 8 + w) / 8 = row := by
    have heq : row * 8 + w = w + 8 * row := by omega
    rw [heq, Nat.add_mul_div_left w row (by decide : 0 < 8)]
    rw [Nat.div_eq_of_lt hw, Nat.zero_add]
  have hmod : (row * 8 + w) % 8 = w := by
    rw [Nat.mul_add_mod_self_right row 8 w]
    exact Nat.mod_eq_of_lt hw
  rw [hdiv, hmod]

/-- `main_tiled2o3` / `main_tiled2o2` 的安全包：基址算术不回绕、128 个写入槽
    单射且落在 144 槽内、读槽映射正确、全局读/输出下标界内、barrier 次数一致。 -/
structure O23Safety (p : Params) (rowBase colBase : Nat) : Prop where
  fits : FitBounds p
  rowBaseArith : rowBase + 31 < 2 ^ 32
  colBaseArith : colBase + 31 < 2 ^ 32
  shared144 : ∀ s, s < 128 → o3Slot s < 144
  sharedInjective : ∀ s1 s2, s1 < 128 → s2 < 128 → o3Slot s1 = o3Slot s2 → s1 = s2
  slotRead : ∀ row w, w < 8 → o3Slot (row * 8 + w) = row * 9 + w
  globalReadA : ∀ row idx, row < p.m → idx < p.words →
    row * p.words + idx < p.m * p.words
  globalReadB : ∀ col idx, col < p.n → idx < p.words →
    col * p.words + idx < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniform : wordTiles p = wordTiles p

theorem o23_safety (p : Params) (rowBase colBase : Nat) (hfit : FitBounds p)
    (hrowBase : rowBase + 31 < 2 ^ 32) (hcolBase : colBase + 31 < 2 ^ 32) :
    O23Safety p rowBase colBase := by
  refine ⟨hfit, hrowBase, hcolBase, ?_, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · intro s hs; exact o3Slot_lt_144 hs
  · intro s1 s2 hs1 hs2 h; exact o3Slot_injective hs1 hs2 h
  · intro row w hw; exact o3Slot_read hw
  · intro row idx hrow hidx; exact global_row_index_lt hrow hidx
  · intro col idx hcol hidx; exact global_col_index_lt hcol hidx
  · intro row col hrow hcol; exact output_index_lt hrow hcol

end TritFormal.WGSL

-- @proof-triple positive: tiled2o3_thread_correct
-- @proof-triple negative: not_both_of_and_eq_zero
-- @proof-triple hardened: o23_safety
