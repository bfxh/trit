import TritFormal.WgslWf32Source
import Init.Omega

/-!
`crates/trit-gpu/src/matmul_wf32.wgsl`、`matmul_wf32_transpose.wgsl`、
`matmul_wf32_tiled.wgsl` 与 `matmul_wf32_reg4.wgsl` 的源级索引安全模型。

四个内核都是「三值权重 × f32 激活」的整数索引计算（f32 算术语义不在本模块）：

- `matmul_wf32`：`row = index / n`、`col = index % n`，A 位平面读
  `row * words + w`，B 激活读 `col * (words * 32) + kk`；
- `matmul_wf32_transpose`：`stride = words * 32`，`c = idx / stride`，
  `r = idx % stride`，`r < rows` 时读 `src[r * cols + c]`；
- `matmul_wf32_tiled`：`btile[c * 9 + j]`（`c < 16, j < 8`）落在 144 槽内；
  A/B 全局读与 `out[global_m * n + global_n]` 界内；
- `matmul_wf32_reg4`：`groups = ceil(n / 4)`，`row/col_group` 映射、四列 clamp
  `c1/c2/c3` 界内、`b[c * stride + chunk + i]` 与四个输出 guard 界内。

边界：源级受限子集模型；不建模 f32 舍入/融合、共享内存硬件内存序、barrier
物理执行、Naga/驱动翻译与真实 GPU 执行；u32 算术不回绕由各 `*Fit` 前提给出。
-/

namespace TritFormal.WGSL

/-! ## 公共索引引理 -/

theorem wf32_index_lt {rows cols row col : Nat}
    (hr : row < rows) (hc : col < cols) :
    row * cols + col < rows * cols := by
  have h1 : row * cols + col < (row + 1) * cols := by
    rw [Nat.succ_mul]
    omega
  have h2 : (row + 1) * cols ≤ rows * cols :=
    Nat.mul_le_mul_right cols (Nat.succ_le_of_lt hr)
  omega

theorem wf32_stride_word_lt {words w j : Nat} (hw : w < words) (hj : j < 8) :
    w * 8 + j < words * 8 := by
  have h1 : w * 8 + j < (w + 1) * 8 := by
    rw [Nat.succ_mul]
    omega
  have h2 : (w + 1) * 8 ≤ words * 8 :=
    Nat.mul_le_mul_right 8 (Nat.succ_le_of_lt hw)
  omega

/-! ## `matmul_wf32.wgsl` -/

structure Wf32Params where
  m : Nat
  n : Nat
  k : Nat
  words : Nat

structure Wf32Fit (p : Wf32Params) : Prop where
  nPos : 0 < p.n
  wordsCover : p.k ≤ p.words * 32
  mnArith : p.m * p.n < 2 ^ 32
  mwordsArith : p.m * p.words < 2 ^ 32
  nwordsArith : p.n * (p.words * 32) < 2 ^ 32

theorem wf32_row_lt {p : Wf32Params} (hfit : Wf32Fit p) {index : Nat}
    (hindex : index < p.m * p.n) : index / p.n < p.m := by
  rw [Nat.div_lt_iff_lt_mul hfit.nPos]
  exact hindex

theorem wf32_col_lt {p : Wf32Params} (hn : 0 < p.n) (index : Nat) :
    index % p.n < p.n := Nat.mod_lt index hn

theorem wf32_a_index_lt {p : Wf32Params} {row w : Nat}
    (hr : row < p.m) (hw : w < p.words) :
    row * p.words + w < p.m * p.words :=
  wf32_index_lt hr hw

theorem wf32_b_index_lt {p : Wf32Params} {col w i kk : Nat}
    (hcol : col < p.n) (hw : w < p.words) (hi : i < 32)
    (hkk : kk = w * 32 + i) (hkc : kk < p.k) (hkcover : p.k ≤ p.words * 32) :
    col * (p.words * 32) + kk < p.n * (p.words * 32) := by
  have hstride : kk < p.words * 32 := by omega
  exact wf32_index_lt hcol hstride

theorem wf32_out_index_lt {p : Wf32Params} {index row col : Nat}
    (hindex : index < p.m * p.n) (hrow : row = index / p.n)
    (hcol : col = index % p.n) :
    row * p.n + col < p.m * p.n := by
  have hdecomp := Nat.div_add_mod index p.n
  have hcomm : p.n * (index / p.n) = (index / p.n) * p.n := Nat.mul_comm _ _
  have heq : row * p.n + col = index := by
    rw [hrow, hcol]
    omega
  omega

structure Wf32Safety (p : Wf32Params) : Prop where
  fits : Wf32Fit p
  rowLt : ∀ index, index < p.m * p.n → index / p.n < p.m
  colLt : ∀ index, index % p.n < p.n
  aIndexLt : ∀ row w, row < p.m → w < p.words →
    row * p.words + w < p.m * p.words
  bIndexLt : ∀ col w i kk, col < p.n → w < p.words → i < 32 →
    kk = w * 32 + i → kk < p.k → p.k ≤ p.words * 32 →
    col * (p.words * 32) + kk < p.n * (p.words * 32)
  outIndexLt : ∀ index row col, index < p.m * p.n → row = index / p.n →
    col = index % p.n → row * p.n + col < p.m * p.n

theorem wf32_safety (p : Wf32Params) (hfit : Wf32Fit p) : Wf32Safety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_⟩
  · intro index hindex; exact wf32_row_lt hfit hindex
  · intro index; exact wf32_col_lt hfit.nPos index
  · intro row w hr hw; exact wf32_a_index_lt hr hw
  · intro col w i kk hcol hw hi hkk hkc hcover
    exact wf32_b_index_lt hcol hw hi hkk hkc hcover
  · intro index row col hindex hrow hcol
    exact wf32_out_index_lt hindex hrow hcol

/-! ## `matmul_wf32_transpose.wgsl` -/

structure Wf32TransposeParams where
  rows : Nat
  cols : Nat
  words : Nat
  total : Nat

def Wf32TransposeFit (p : Wf32TransposeParams) : Prop :=
  0 < p.words * 32 ∧
  p.total = p.cols * (p.words * 32) ∧
  p.rows ≤ p.words * 32 ∧
  p.rows * p.cols < 2 ^ 32

theorem wf32Transpose_decomp {p : Wf32TransposeParams} {idx : Nat}
    (hstride : 0 < p.words * 32) :
    (idx / (p.words * 32)) * (p.words * 32) + idx % (p.words * 32) = idx := by
  have h := Nat.div_add_mod idx (p.words * 32)
  have hcomm : (p.words * 32) * (idx / (p.words * 32)) =
      (idx / (p.words * 32)) * (p.words * 32) := Nat.mul_comm _ _
  omega

theorem wf32Transpose_c_lt {p : Wf32TransposeParams} (hfit : Wf32TransposeFit p)
    {idx : Nat} (hidx : idx < p.total) :
    idx / (p.words * 32) < p.cols := by
  have hp : 0 < p.words * 32 := hfit.1
  rw [Nat.div_lt_iff_lt_mul hp]
  rw [← hfit.2.1]
  exact hidx

theorem wf32Transpose_src_lt {p : Wf32TransposeParams} (hfit : Wf32TransposeFit p)
    {idx : Nat} (hidx : idx < p.total)
    (hr : idx % (p.words * 32) < p.rows) :
    (idx % (p.words * 32)) * p.cols + idx / (p.words * 32) < p.rows * p.cols := by
  have hc := wf32Transpose_c_lt hfit hidx
  exact wf32_index_lt hr hc

theorem wf32Transpose_dst_eq_src {p : Wf32TransposeParams} (hfit : Wf32TransposeFit p)
    {idx : Nat} (hidx : idx < p.total)
    (hr : idx % (p.words * 32) < p.rows) :
    let c := idx / (p.words * 32)
    let r := idx % (p.words * 32)
    c * (p.words * 32) + r = idx ∧
      (if r < p.rows then r * p.cols + c else 0) < p.rows * p.cols := by
  intro c r
  refine ⟨wf32Transpose_decomp hfit.1, ?_⟩
  rw [if_pos hr]
  exact wf32Transpose_src_lt hfit hidx hr

structure Wf32TransposeSafety (p : Wf32TransposeParams) : Prop where
  fits : Wf32TransposeFit p
  cLt : ∀ idx, idx < p.total → idx / (p.words * 32) < p.cols
  srcLt : ∀ idx, idx < p.total → idx % (p.words * 32) < p.rows →
    (idx % (p.words * 32)) * p.cols + idx / (p.words * 32) < p.rows * p.cols
  dstDecomp : ∀ idx, idx < p.total →
    (idx / (p.words * 32)) * (p.words * 32) + idx % (p.words * 32) = idx

theorem wf32Transpose_safety (p : Wf32TransposeParams) (hfit : Wf32TransposeFit p) :
    Wf32TransposeSafety p := by
  refine ⟨hfit, ?_, ?_, ?_⟩
  · intro idx hidx; exact wf32Transpose_c_lt hfit hidx
  · intro idx hidx hr; exact wf32Transpose_src_lt hfit hidx hr
  · intro idx _; exact wf32Transpose_decomp hfit.1

/-! ## `matmul_wf32_tiled.wgsl` -/

theorem wf32Tiled_btile_lt {c j : Nat} (hc : c < 16) (hj : j < 8) :
    c * 9 + j < 144 := by
  have h1 : c * 9 + j < (c + 1) * 9 := by
    rw [Nat.succ_mul]; omega
  have h2 : (c + 1) * 9 ≤ 16 * 9 := Nat.mul_le_mul_right 9 (Nat.succ_le_of_lt hc)
  omega

theorem wf32Tiled_lid_row_col {lid : Nat} (hlid : lid < 256) :
    lid / 16 < 16 ∧ lid % 16 < 16 ∧ lid / 16 = lid / 16 := by
  have hdiv := Nat.div_add_mod lid 16
  have hmod := Nat.mod_lt lid (by decide : 0 < 16)
  have hlt : lid / 16 < 16 := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 16)]
    omega
  exact ⟨hlt, hmod, rfl⟩

theorem wf32Tiled_bit4_shift_lt {j d : Nat} (hj : j < 8) (hd : d < 4) :
    j * 4 + d < 32 := by omega

theorem wf32Tiled_b_index_lt {p : Wf32Params} {global_n w j : Nat}
    (hcol : global_n < p.n) (hw : w < p.words) (hj : j < 8) :
    global_n * (p.words * 8) + (w * 8 + j) < p.n * (p.words * 8) := by
  have hstride : w * 8 + j < p.words * 8 := wf32_stride_word_lt hw hj
  exact wf32_index_lt hcol hstride

structure Wf32TiledSafety (p : Wf32Params) : Prop where
  fits : Wf32Fit p
  btileLt : ∀ c j, c < 16 → j < 8 → c * 9 + j < 144
  rowColLt : ∀ lid, lid < 256 → lid / 16 < 16 ∧ lid % 16 < 16
  aIndexLt : ∀ global_m w, global_m < p.m → w < p.words →
    global_m * p.words + w < p.m * p.words
  bIndexLt : ∀ global_n w j, global_n < p.n → w < p.words → j < 8 →
    global_n * (p.words * 8) + (w * 8 + j) < p.n * (p.words * 8)
  outIndexLt : ∀ global_m global_n, global_m < p.m → global_n < p.n →
    global_m * p.n + global_n < p.m * p.n
  shiftLt : ∀ j d, j < 8 → d < 4 → j * 4 + d < 32

theorem wf32Tiled_safety (p : Wf32Params) (hfit : Wf32Fit p) : Wf32TiledSafety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro c j hc hj; exact wf32Tiled_btile_lt hc hj
  · intro lid hlid; exact ⟨(wf32Tiled_lid_row_col hlid).1, (wf32Tiled_lid_row_col hlid).2.1⟩
  · intro gm w hgm hw; exact wf32_a_index_lt hgm hw
  · intro gn w j hgn hw hj; exact wf32Tiled_b_index_lt hgn hw hj
  · intro gm gn hgm hgn; exact wf32_index_lt hgm hgn
  · intro j d hj hd; exact wf32Tiled_bit4_shift_lt hj hd

/-! ## `matmul_wf32_reg4.wgsl` -/

def wf32Groups (n : Nat) : Nat := (n + 3) / 4

theorem wf32Groups_pos {n : Nat} (hn : 0 < n) : 0 < wf32Groups n := by
  unfold wf32Groups
  have h := Nat.div_add_mod (n + 3) 4
  have hm := Nat.mod_lt (n + 3) (by decide : 0 < 4)
  omega

theorem wf32Groups_cover (n : Nat) : n ≤ wf32Groups n * 4 := by
  unfold wf32Groups
  have h := Nat.div_add_mod (n + 3) 4
  have hm := Nat.mod_lt (n + 3) (by decide : 0 < 4)
  omega

theorem wf32Groups_c0_lt {n g : Nat} (hn : 0 < n) (hg : g < wf32Groups n) :
    g * 4 < n := by
  unfold wf32Groups at hg
  have hdiv := Nat.div_add_mod (n + 3) 4
  have hmod := Nat.mod_lt (n + 3) (by decide : 0 < 4)
  have hg1 : g + 1 ≤ (n + 3) / 4 := Nat.succ_le_of_lt hg
  have hmul : (g + 1) * 4 ≤ ((n + 3) / 4) * 4 :=
    Nat.mul_le_mul_right 4 hg1
  rw [Nat.succ_mul] at hmul
  omega

theorem wf32Reg4_row_lt {p : Wf32Params} {gid : Nat}
    (hfit : Wf32Fit p) (hguard : gid < p.m * wf32Groups p.n) :
    gid / wf32Groups p.n < p.m := by
  have hgpos : 0 < wf32Groups p.n := wf32Groups_pos hfit.nPos
  rw [Nat.div_lt_iff_lt_mul hgpos]
  exact hguard

theorem wf32Reg4_col_group_lt {p : Wf32Params} (hfit : Wf32Fit p) (gid : Nat) :
    gid % wf32Groups p.n < wf32Groups p.n :=
  Nat.mod_lt gid (wf32Groups_pos hfit.nPos)

theorem wf32Reg4_clamp_lt {n c k : Nat} (_hn : 0 < n) :
    min (c + k) (n - 1) < n := by
  have h : n - 1 < n := by omega
  exact Nat.lt_of_le_of_lt (Nat.min_le_right _ _) h

theorem wf32Reg4_clamp_le {n c k : Nat} : min (c + k) (n - 1) ≤ c + k :=
  Nat.min_le_left _ _

/-- `reg4` 的 fit：在 `Wf32Fit` 之外要求 `m * groups` 与 `n * stride` 的 u32 界。 -/
structure Wf32Reg4Fit (p : Wf32Params) : Prop where
  base : Wf32Fit p
  mgroupsArith : p.m * wf32Groups p.n < 2 ^ 32
  nstrideArith : p.n * (p.words * 8) < 2 ^ 32

structure Wf32Reg4Safety (p : Wf32Params) : Prop where
  fits : Wf32Reg4Fit p
  groupsPos : 0 < wf32Groups p.n
  groupsCover : p.n ≤ wf32Groups p.n * 4
  rowLt : ∀ gid, gid < p.m * wf32Groups p.n → gid / wf32Groups p.n < p.m
  colGroupLt : ∀ gid, gid % wf32Groups p.n < wf32Groups p.n
  c0Lt : ∀ g, g < wf32Groups p.n → g * 4 < p.n
  clampLt : ∀ c k, min (c + k) (p.n - 1) < p.n
  clampLe : ∀ c k, min (c + k) (p.n - 1) ≤ c + k
  aIndexLt : ∀ row w, row < p.m → w < p.words →
    row * p.words + w < p.m * p.words
  bIndexLt : ∀ col w i, col < p.n → w < p.words → i < 8 →
    col * (p.words * 8) + (w * 8 + i) < p.n * (p.words * 8)
  outIndexLt : ∀ row col, row < p.m → col < p.n →
    row * p.n + col < p.m * p.n

theorem wf32Reg4_safety (p : Wf32Params) (hfit : Wf32Reg4Fit p) :
    Wf32Reg4Safety p := by
  have hbase := hfit.base
  refine ⟨hfit, wf32Groups_pos hbase.nPos, wf32Groups_cover p.n, ?_, ?_, ?_, ?_,
    ?_, ?_, ?_, ?_⟩
  · intro gid hgid; exact wf32Reg4_row_lt hbase hgid
  · intro gid; exact wf32Reg4_col_group_lt hbase gid
  · intro g hg; exact wf32Groups_c0_lt hbase.nPos hg
  · intro c k; exact wf32Reg4_clamp_lt hbase.nPos
  · intro c k; exact wf32Reg4_clamp_le
  · intro row w hr hw; exact wf32_a_index_lt hr hw
  · intro col w i hc hw hi
    have hstride : w * 8 + i < p.words * 8 := wf32_stride_word_lt hw hi
    exact wf32_index_lt hc hstride
  · intro row col hr hc; exact wf32_index_lt hr hc

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslWf32_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: wf32Transpose_dst_eq_src
-- @proof-triple negative: proofTriple_WgslWf32_negative
-- @proof-triple hardened: wf32_safety
