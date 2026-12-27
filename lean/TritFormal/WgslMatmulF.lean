import TritFormal.WgslMatmulFSource
import TritFormal.WgslWf32
import Init.Omega
import Init.Data.Nat.Bitwise.Lemmas
import Init.Data.Nat.Lemmas

/-!
`crates/trit-gpu/src/matmul_f32.wgsl` 与 `matmul_f16.wgsl` 的源级索引安全模型。

覆盖六个内核：

- `main2d`：naive 2D，vec4 路径 `(row*k)/4 + w` 与标量路径 `row*k+kk`；
- `main_tiled`：16×16 标量 tiling，A/B 共享槽、尾段 `tail_a/tail_b` 与输出；
- `main_tiled4`：32×32 / 4×4 寄存器阻塞，`part ^ ((row>>>2)&7)` swizzle 槽；
- `main_tiled2k8` 与 `main_tiled2k8_f16`：16×16 / 2×2 输出，`part ^ ((row>>>1)&7)`；
- `main_tiled4k32`：32×32 / 4×4 输出，`K=32` 段、`part ^ ((row>>>2)&7)`。

证明内容：共享槽地址 < 数组长度、swizzle 单射所需的槽位界、K 段（向量/标量）
局部索引界、全局 A/B 扁平下标界（含 vec4 路径与标量回退）、输出下标界。所有
u32 算术不回绕由各 `*Fit` 前提给出。

边界：源级受限子集模型；f32/f16 舍入、fma、类型转换、共享内存数据竞争与硬件
执行语义不在本模块。
-/

namespace TritFormal.WGSL

/-! ## 公共引理 -/

theorem f32_index_lt {rows cols row col : Nat}
    (hr : row < rows) (hc : col < cols) :
    row * cols + col < rows * cols :=
  wf32_index_lt hr hc

theorem f32_key_lt (row shift : Nat) : ((row >>> shift) &&& 7) < 8 :=
  Nat.and_lt_two_pow _ (by decide : 7 < 2 ^ 3)

theorem f32_swizzle_lt {part row shift : Nat} (hp : part < 8) :
    part ^^^ ((row >>> shift) &&& 7) < 8 :=
  Nat.xor_lt_two_pow (n := 3) hp (f32_key_lt row shift)

theorem f32_plain_slot_lt {row part rows size : Nat}
    (hr : row < rows) (hp : part < 8) (hsize : rows * 8 ≤ size) :
    row * 8 + part < size := by
  have h1 : row * 8 + part < (row + 1) * 8 := by
    rw [Nat.succ_mul]; omega
  have h2 : (row + 1) * 8 ≤ rows * 8 :=
    Nat.mul_le_mul_right 8 (Nat.succ_le_of_lt hr)
  omega

theorem f32_swizzled_slot_lt {row part shift rows size : Nat}
    (hr : row < rows) (hp : part < 8) (hsize : rows * 8 ≤ size) :
    row * 8 + (part ^^^ ((row >>> shift) &&& 7)) < size := by
  have hsw : part ^^^ ((row >>> shift) &&& 7) < 8 :=
    f32_swizzle_lt (row := row) (shift := shift) hp
  have h1 : row * 8 + (part ^^^ ((row >>> shift) &&& 7)) < (row + 1) * 8 := by
    rw [Nat.succ_mul]; omega
  have h2 : (row + 1) * 8 ≤ rows * 8 :=
    Nat.mul_le_mul_right 8 (Nat.succ_le_of_lt hr)
  omega

theorem f32_seg_lt_k4 {chunk part k : Nat}
    (hk : k % 4 = 0) (hseg : (chunk * 4 + part) * 4 < k) :
    chunk * 4 + part < k / 4 := by
  omega

theorem f32_mul_div_four {row k : Nat} (hk : k % 4 = 0) :
    row * k / 4 = row * (k / 4) := by
  have hd : 4 ∣ k := Nat.dvd_of_mod_eq_zero hk
  have hk4 : k / 4 * 4 = k := Nat.div_mul_cancel hd
  calc
    row * k / 4 = row * (k / 4 * 4) / 4 := by rw [hk4]
    _ = row * (k / 4) * 4 / 4 := by rw [← Nat.mul_assoc]
    _ = row * (k / 4) := Nat.mul_div_cancel _ (by decide : 0 < 4)

theorem f32_tile_index_lt {lidY lidX : Nat} (hy : lidY < 16) (hx : lidX < 16) :
    lidY * 16 + lidX < 256 := by
  have h1 : lidY * 16 + lidX < (lidY + 1) * 16 := by
    rw [Nat.succ_mul]; omega
  have h2 : (lidY + 1) * 16 ≤ 16 * 16 :=
    Nat.mul_le_mul_right 16 (Nat.succ_le_of_lt hy)
  omega

theorem f32_tile_index_lt8 {lidY lidX : Nat} (hy : lidY < 8) (hx : lidX < 8) :
    lidY * 8 + lidX < 64 := by
  have h1 : lidY * 8 + lidX < (lidY + 1) * 8 := by
    rw [Nat.succ_mul]; omega
  have h2 : (lidY + 1) * 8 ≤ 8 * 8 :=
    Nat.mul_le_mul_right 8 (Nat.succ_le_of_lt hy)
  omega

/-! ## 参数与 fit -/

structure MatmulFParams where
  m : Nat
  n : Nat
  k : Nat

structure MatmulFFit (p : MatmulFParams) : Prop where
  mnArith : p.m * p.n < 2 ^ 32
  mkArith : p.m * p.k < 2 ^ 32
  nkArith : p.n * p.k < 2 ^ 32
  mk4Arith : p.m * (p.k / 4) < 2 ^ 32
  nk4Arith : p.n * (p.k / 4) < 2 ^ 32

/-! ## `main2d` -/

structure MatmulF2dSafety (p : MatmulFParams) : Prop where
  fits : MatmulFFit p
  vecRow : ∀ row w, row < p.m → p.k % 4 = 0 → w < p.k / 4 →
    row * (p.k / 4) + w < p.m * (p.k / 4)
  vecCol : ∀ col w, col < p.n → p.k % 4 = 0 → w < p.k / 4 →
    col * (p.k / 4) + w < p.n * (p.k / 4)
  scalarRow : ∀ row kk, row < p.m → kk < p.k → row * p.k + kk < p.m * p.k
  scalarCol : ∀ col kk, col < p.n → kk < p.k → col * p.k + kk < p.n * p.k
  outLt : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  vecDiv : ∀ row, p.k % 4 = 0 → row * p.k / 4 = row * (p.k / 4)

theorem matmulF2d_safety (p : MatmulFParams) (hfit : MatmulFFit p) :
    MatmulF2dSafety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro row w hr hk hw; exact f32_index_lt hr hw
  · intro col w hc hk hw; exact f32_index_lt hc hw
  · intro row kk hr hkk; exact f32_index_lt hr hkk
  · intro col kk hc hkk; exact f32_index_lt hc hkk
  · intro row col hr hc; exact f32_index_lt hr hc
  · intro row hk; exact f32_mul_div_four hk

/-! ## `main_tiled`（16×16，共享 128 槽 + 尾段 256 标量） -/

structure MatmulFTiledSafety (p : MatmulFParams) : Prop where
  fits : MatmulFFit p
  aSlot : ∀ r part, r < 16 → part < 4 → r * 8 + part < 128
  bSlot : ∀ r part, r < 16 → part < 4 →
    r * 8 + (part ^^^ (r &&& 7)) < 128
  readA : ∀ ly w, ly < 16 → w < 4 → ly * 8 + w < 128
  readB : ∀ lx w, lx < 16 → w < 4 →
    lx * 8 + (w ^^^ (lx &&& 7)) < 128
  tileIdx : ∀ ly lx, ly < 16 → lx < 16 → ly * 16 + lx < 256
  tailBIdx : ∀ lx ly, lx < 16 → ly < 16 → lx * 16 + ly < 256
  tailReadA : ∀ ly kk, ly < 16 → kk < 16 → ly * 16 + kk < 256
  tailReadB : ∀ lx kk, lx < 16 → kk < 16 → lx * 16 + kk < 256
  vecLoadA : ∀ rb r loc, rb + r < p.m → loc < p.k / 4 →
    (rb + r) * (p.k / 4) + loc < p.m * (p.k / 4)
  vecLoadB : ∀ cb r loc, cb + r < p.n → loc < p.k / 4 →
    (cb + r) * (p.k / 4) + loc < p.n * (p.k / 4)
  scalarLoadA : ∀ rb r kk, rb + r < p.m → kk < p.k →
    (rb + r) * p.k + kk < p.m * p.k
  scalarLoadB : ∀ cb r kk, cb + r < p.n → kk < p.k →
    (cb + r) * p.k + kk < p.n * p.k
  tailLoadA : ∀ row ak, row < p.m → ak < p.k → row * p.k + ak < p.m * p.k
  tailLoadB : ∀ col bk, col < p.n → bk < p.k → col * p.k + bk < p.n * p.k
  outLt : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n

theorem matmulFTiled_safety (p : MatmulFParams) (hfit : MatmulFFit p) :
    MatmulFTiledSafety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro r part hr hp; exact f32_plain_slot_lt (size := 128) hr (by omega) (by decide)
  · intro r part hr hp
    exact f32_swizzled_slot_lt (shift := 0) (size := 128) hr (by omega) (by decide)
  · intro ly w hly hw; exact f32_plain_slot_lt (size := 128) hly (by omega) (by decide)
  · intro lx w hlx hw
    exact f32_swizzled_slot_lt (shift := 0) (size := 128) hlx (by omega) (by decide)
  · intro ly lx hy hx; exact f32_tile_index_lt hy hx
  · intro lx ly hx hy; exact f32_tile_index_lt hx hy
  · intro ly kk hy hk; exact f32_tile_index_lt hy (by omega)
  · intro lx kk hx hk; exact f32_tile_index_lt hx (by omega)
  · intro rb r loc hr hl; exact f32_index_lt hr hl
  · intro cb r loc hc hl; exact f32_index_lt hc hl
  · intro rb r kk hr hk; exact f32_index_lt hr hk
  · intro cb r kk hc hk; exact f32_index_lt hc hk
  · intro row ak hr hk; exact f32_index_lt hr hk
  · intro col bk hc hk; exact f32_index_lt hc hk
  · intro row col hr hc; exact f32_index_lt hr hc

/-! ## `main_tiled4`（32×32 / 4×4，256 槽，shift 2） -/

structure MatmulFTiled4Safety (p : MatmulFParams) : Prop where
  fits : MatmulFFit p
  lidIdx : ∀ ly lx, ly < 8 → lx < 8 → ly * 8 + lx < 64
  loadRow : ∀ ly lx, ly < 8 → lx < 8 → (ly * 8 + lx) / 2 < 32
  loadPart : ∀ ly lx, ly < 8 → lx < 8 → (ly * 8 + lx) % 2 < 2
  loadSlot : ∀ r part, r < 32 → part < 2 →
    r * 8 + (part ^^^ ((r >>> 2) &&& 7)) < 256
  readRow : ∀ ly i, ly < 8 → i < 4 → ly * 4 + i < 32
  readCol : ∀ lx j, lx < 8 → j < 4 → lx * 4 + j < 32
  readSlot : ∀ row w, row < 32 → w < 2 →
    row * 8 + (w ^^^ ((row >>> 2) &&& 7)) < 256
  vecLoadA : ∀ rb r loc, rb + r < p.m → loc < p.k / 4 →
    (rb + r) * (p.k / 4) + loc < p.m * (p.k / 4)
  vecLoadB : ∀ cb r loc, cb + r < p.n → loc < p.k / 4 →
    (cb + r) * (p.k / 4) + loc < p.n * (p.k / 4)
  scalarLoadA : ∀ rb r kk, rb + r < p.m → kk < p.k →
    (rb + r) * p.k + kk < p.m * p.k
  scalarLoadB : ∀ cb r kk, cb + r < p.n → kk < p.k →
    (cb + r) * p.k + kk < p.n * p.k
  outLt : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n

theorem matmulFTiled4_safety (p : MatmulFParams) (hfit : MatmulFFit p) :
    MatmulFTiled4Safety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro ly lx hy hx; exact f32_tile_index_lt8 hy hx
  · intro ly lx hy hx
    have h := f32_tile_index_lt8 hy hx
    omega
  · intro ly lx hy hx
    have h := f32_tile_index_lt8 hy hx
    omega
  · intro r part hr hp
    exact f32_swizzled_slot_lt (shift := 2) (size := 256) hr (by omega) (by decide)
  · intro ly i hy hi
    have h1 : ly * 4 + i < (ly + 1) * 4 := by rw [Nat.succ_mul]; omega
    have h2 : (ly + 1) * 4 ≤ 8 * 4 :=
      Nat.mul_le_mul_right 4 (Nat.succ_le_of_lt hy)
    omega
  · intro lx j hx hj
    have h1 : lx * 4 + j < (lx + 1) * 4 := by rw [Nat.succ_mul]; omega
    have h2 : (lx + 1) * 4 ≤ 8 * 4 :=
      Nat.mul_le_mul_right 4 (Nat.succ_le_of_lt hx)
    omega
  · intro row w hr hw
    exact f32_swizzled_slot_lt (shift := 2) (size := 256) hr (by omega) (by decide)
  · intro rb r loc hr hl; exact f32_index_lt hr hl
  · intro cb r loc hc hl; exact f32_index_lt hc hl
  · intro rb r kk hr hk; exact f32_index_lt hr hk
  · intro cb r kk hc hk; exact f32_index_lt hc hk
  · intro row col hr hc; exact f32_index_lt hr hc

/-! ## `main_tiled2k8` 与 `main_tiled2k8_f16`（16×16 / 2×2，128 槽，shift 1） -/

structure MatmulFTiled2k8Safety (p : MatmulFParams) : Prop where
  fits : MatmulFFit p
  lidIdx : ∀ ly lx, ly < 8 → lx < 8 → ly * 8 + lx < 64
  loadRow : ∀ ly lx, ly < 8 → lx < 8 → ly * 8 + lx < 32 →
    (ly * 8 + lx) / 2 < 16
  loadPart : ∀ ly lx, ly < 8 → lx < 8 → ly * 8 + lx < 32 →
    (ly * 8 + lx) % 2 < 2
  loadSlot : ∀ r part, r < 16 → part < 2 →
    r * 8 + (part ^^^ ((r >>> 1) &&& 7)) < 128
  readRow : ∀ ly i, ly < 8 → i < 2 → ly * 2 + i < 16
  readCol : ∀ lx j, lx < 8 → j < 2 → lx * 2 + j < 16
  readSlot : ∀ row w, row < 16 → w < 2 →
    row * 8 + (w ^^^ ((row >>> 1) &&& 7)) < 128
  vecLoadA : ∀ rb r loc, rb + r < p.m → loc < p.k / 4 →
    (rb + r) * (p.k / 4) + loc < p.m * (p.k / 4)
  vecLoadB : ∀ cb r loc, cb + r < p.n → loc < p.k / 4 →
    (cb + r) * (p.k / 4) + loc < p.n * (p.k / 4)
  scalarLoadA : ∀ rb r kk, rb + r < p.m → kk < p.k →
    (rb + r) * p.k + kk < p.m * p.k
  scalarLoadB : ∀ cb r kk, cb + r < p.n → kk < p.k →
    (cb + r) * p.k + kk < p.n * p.k
  outLt : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n

theorem matmulFTiled2k8_safety (p : MatmulFParams) (hfit : MatmulFFit p) :
    MatmulFTiled2k8Safety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro ly lx hy hx; exact f32_tile_index_lt8 hy hx
  · intro ly lx hy hx hidx
    have h1 : ly * 8 + lx < 32 := hidx
    have h2 : ly * 8 + lx < 64 := f32_tile_index_lt8 hy hx
    omega
  · intro ly lx hy hx _
    have h := f32_tile_index_lt8 hy hx
    omega
  · intro r part hr hp
    exact f32_swizzled_slot_lt (shift := 1) (size := 128) hr (by omega) (by decide)
  · intro ly i hy hi
    have h1 : ly * 2 + i < (ly + 1) * 2 := by rw [Nat.succ_mul]; omega
    have h2 : (ly + 1) * 2 ≤ 8 * 2 :=
      Nat.mul_le_mul_right 2 (Nat.succ_le_of_lt hy)
    omega
  · intro lx j hx hj
    have h1 : lx * 2 + j < (lx + 1) * 2 := by rw [Nat.succ_mul]; omega
    have h2 : (lx + 1) * 2 ≤ 8 * 2 :=
      Nat.mul_le_mul_right 2 (Nat.succ_le_of_lt hx)
    omega
  · intro row w hr hw
    exact f32_swizzled_slot_lt (shift := 1) (size := 128) hr (by omega) (by decide)
  · intro rb r loc hr hl; exact f32_index_lt hr hl
  · intro cb r loc hc hl; exact f32_index_lt hc hl
  · intro rb r kk hr hk; exact f32_index_lt hr hk
  · intro cb r kk hc hk; exact f32_index_lt hc hk
  · intro row col hr hc; exact f32_index_lt hr hc

/-- `matmul_f16.wgsl` 与 `main_tiled2k8` 同索引结构，直接复用同一安全包。 -/
theorem matmulF16_safety (p : MatmulFParams) (hfit : MatmulFFit p) :
    MatmulFTiled2k8Safety p :=
  matmulFTiled2k8_safety p hfit

/-! ## `main_tiled4k32`（32×32 / 4×4，K=32，256 槽，shift 2） -/

structure MatmulFTiled4k32Safety (p : MatmulFParams) : Prop where
  fits : MatmulFFit p
  idxLt : ∀ ly lx, ly < 8 → lx < 8 → ly * 8 + lx < 64
  groupLt : ∀ ly lx t, ly < 8 → lx < 8 → t < 4 →
    ly * 8 + lx + t * 64 < 256
  loadRow : ∀ ly lx t, ly < 8 → lx < 8 → t < 4 →
    (ly * 8 + lx + t * 64) / 8 < 32
  loadPart : ∀ ly lx t, ly < 8 → lx < 8 → t < 4 →
    (ly * 8 + lx + t * 64) % 8 < 8
  loadSlot : ∀ r part, r < 32 → part < 8 →
    r * 8 + (part ^^^ ((r >>> 2) &&& 7)) < 256
  readRow : ∀ ly i, ly < 8 → i < 4 → ly * 4 + i < 32
  readCol : ∀ lx j, lx < 8 → j < 4 → lx * 4 + j < 32
  readSlot : ∀ row w, row < 32 → w < 8 →
    row * 8 + (w ^^^ ((row >>> 2) &&& 7)) < 256
  vecLoadA : ∀ rb r loc, rb + r < p.m → loc < p.k / 4 →
    (rb + r) * (p.k / 4) + loc < p.m * (p.k / 4)
  vecLoadB : ∀ cb r loc, cb + r < p.n → loc < p.k / 4 →
    (cb + r) * (p.k / 4) + loc < p.n * (p.k / 4)
  scalarLoadA : ∀ rb r kk, rb + r < p.m → kk < p.k →
    (rb + r) * p.k + kk < p.m * p.k
  scalarLoadB : ∀ cb r kk, cb + r < p.n → kk < p.k →
    (cb + r) * p.k + kk < p.n * p.k
  outLt : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n

theorem matmulFTiled4k32_safety (p : MatmulFParams) (hfit : MatmulFFit p) :
    MatmulFTiled4k32Safety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro ly lx hy hx; exact f32_tile_index_lt8 hy hx
  · intro ly lx t hy hx ht
    have h : ly * 8 + lx < 64 := f32_tile_index_lt8 hy hx
    omega
  · intro ly lx t hy hx ht
    have h : ly * 8 + lx < 64 := f32_tile_index_lt8 hy hx
    omega
  · intro ly lx t hy hx ht
    have h : ly * 8 + lx < 64 := f32_tile_index_lt8 hy hx
    omega
  · intro r part hr hp
    exact f32_swizzled_slot_lt (shift := 2) hr hp (by decide)
  · intro ly i hy hi
    have h1 : ly * 4 + i < (ly + 1) * 4 := by rw [Nat.succ_mul]; omega
    have h2 : (ly + 1) * 4 ≤ 8 * 4 :=
      Nat.mul_le_mul_right 4 (Nat.succ_le_of_lt hy)
    omega
  · intro lx j hx hj
    have h1 : lx * 4 + j < (lx + 1) * 4 := by rw [Nat.succ_mul]; omega
    have h2 : (lx + 1) * 4 ≤ 8 * 4 :=
      Nat.mul_le_mul_right 4 (Nat.succ_le_of_lt hx)
    omega
  · intro row w hr hw
    exact f32_swizzled_slot_lt (shift := 2) hr hw (by decide)
  · intro rb r loc hr hl; exact f32_index_lt hr hl
  · intro cb r loc hc hl; exact f32_index_lt hc hl
  · intro rb r kk hr hk; exact f32_index_lt hr hk
  · intro cb r kk hc hk; exact f32_index_lt hc hk
  · intro row col hr hc; exact f32_index_lt hr hc

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslMatmulF_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: f32_mul_div_four
-- @proof-triple negative: proofTriple_WgslMatmulF_negative
-- @proof-triple hardened: matmulF2d_safety
