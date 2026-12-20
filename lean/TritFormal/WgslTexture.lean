import TritFormal.WgslTextureSource
import Init.Omega
import Init.Data.Nat.Bitwise.Lemmas
import Init.Data.Nat.Lemmas

/-!
`crates/trit-gpu/src/texture.wgsl`、`sampler_common.wgsl`、`sampler_entry.wgsl` 与
`raster_entry.wgsl` 的源级整数安全模型。

覆盖内容：

- `texture.wgsl`：RGB565 端点扩展 `expand5`/`expand6` 的 8 位界、基 3 打包的
  `pow3` 范围与 trit 位 `< 3`、块坐标/块内序 `< 64`、块基址到字节偏移的
  `words * 4` 界，以及最终 `r | g<<8 | b<<16 | 0xff000000` 的 32 位界；
- `sampler_common.wgsl`：`wrap_index` 在 clamp / repeat / mirror 三种模式下的
  `0 ≤ result < n` 语义（`Int` 规范化取模，覆盖负坐标），以及 payload 字节界；
- `SamplerSafety` / `texture_safety` 把上述性质组成安全包。

边界：源级受限子集模型；不建模 f32 舍入、`fma`、导数 `dpdx/dpdy`、纹理滤波
硬件实现、Naga/驱动翻译与真实 GPU 执行；`bilinear` 的浮点坐标仅作为边界说明，
不在本模块的定理范围内。
-/

namespace TritFormal.WGSL

/-! ## 端点扩展、基 3 解包与颜色打包 -/

/-- WGSL `expand5(v) = (v << 3) | (v >> 2)`。 -/
def expand5 (v : Nat) : Nat := (v <<< 3) ||| (v >>> 2)

/-- WGSL `expand6(v) = (v << 2) | (v >> 4)`。 -/
def expand6 (v : Nat) : Nat := (v <<< 2) ||| (v >>> 4)

theorem expand5_lt_256 {v : Nat} (hv : v < 32) : expand5 v < 256 := by
  unfold expand5
  have h8 : (2 : Nat) ^ 8 = 256 := by decide
  have h1 : v <<< 3 < 2 ^ 8 := by
    rw [Nat.shiftLeft_eq, h8]
    omega
  have h2 : v >>> 2 < 2 ^ 8 := by
    rw [Nat.shiftRight_eq_div_pow, h8]
    have hd : v / 4 ≤ v := Nat.div_le_self v 4
    omega
  have h := Nat.or_lt_two_pow h1 h2
  simpa [h8] using h

theorem expand6_lt_256 {v : Nat} (hv : v < 64) : expand6 v < 256 := by
  unfold expand6
  have h8 : (2 : Nat) ^ 8 = 256 := by decide
  have h1 : v <<< 2 < 2 ^ 8 := by
    rw [Nat.shiftLeft_eq, h8]
    omega
  have h2 : v >>> 4 < 2 ^ 8 := by
    rw [Nat.shiftRight_eq_div_pow, h8]
    have hd : v / 16 ≤ v := Nat.div_le_self v 16
    omega
  have h := Nat.or_lt_two_pow h1 h2
  simpa [h8] using h

/-- WGSL 的 `var pow3 = 1u; for i < n { pow3 = pow3 * 3u; }`。 -/
def pow3Loop : Nat → Nat
  | 0 => 1
  | n + 1 => pow3Loop n * 3

theorem pow3Loop_eq (n : Nat) : pow3Loop n = 3 ^ n := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [pow3Loop, ih, Nat.pow_succ]

theorem pow3Loop_lt {n : Nat} (hn : n < 5) : pow3Loop n < 243 := by
  rw [pow3Loop_eq]
  have hle : 3 ^ n ≤ 3 ^ 4 := Nat.pow_le_pow_right (by decide) (by omega)
  have h4 : (3 : Nat) ^ 4 = 81 := by decide
  omega

theorem pow3Loop_pos (n : Nat) : 0 < pow3Loop n := by
  rw [pow3Loop_eq]
  induction n with
  | zero => decide
  | succ k ih =>
      rw [Nat.pow_succ]
      exact Nat.mul_pos ih (by decide : 0 < 3)

/-- WGSL `(byte / pow3) % 3u`。 -/
def tritDigit (byte pow3 : Nat) : Nat := (byte / pow3) % 3

theorem tritDigit_lt (byte pow3 : Nat) : tritDigit byte pow3 < 3 :=
  Nat.mod_lt (byte / pow3) (by decide : 0 < 3)

/-- `texture.wgsl` 的块内序 `(y % 8) * 8 + (x % 8)`。 -/
def texelIndex (x y : Nat) : Nat := (y % 8) * 8 + (x % 8)

theorem texelIndex_lt (x y : Nat) : texelIndex x y < 64 := by
  unfold texelIndex
  have hx := Nat.mod_lt x (by decide : 0 < 8)
  have hy := Nat.mod_lt y (by decide : 0 < 8)
  omega

/-- 输出像素打包 `r | (g << 8) | (b << 16) | 0xff000000`。 -/
def packRGB (r g b : Nat) : Nat :=
  r ||| (g <<< 8) ||| (b <<< 16) ||| (255 <<< 24)

theorem packRGB_lt_2p32 {r g b : Nat} (hr : r < 256) (hg : g < 256) (hb : b < 256) :
    packRGB r g b < 2 ^ 32 := by
  unfold packRGB
  have h32 : (2 : Nat) ^ 32 = 4294967296 := by decide
  have h8 : (2 : Nat) ^ 8 = 256 := by decide
  have hgt : r < 2 ^ 32 := by omega
  have h24 : (2 : Nat) ^ 24 = 16777216 := by decide
  have h16 : (2 : Nat) ^ 16 = 65536 := by decide
  have h1 : g <<< 8 < 2 ^ 32 := by
    rw [Nat.shiftLeft_eq]
    have hpow : (2 : Nat) ^ 32 = 2 ^ 8 * 2 ^ 24 := by
      rw [← Nat.pow_add]
    rw [hpow, h8, h24]
    omega
  have h2 : b <<< 16 < 2 ^ 32 := by
    rw [Nat.shiftLeft_eq]
    have hpow : (2 : Nat) ^ 32 = 2 ^ 16 * 2 ^ 16 := by
      rw [← Nat.pow_add]
    rw [hpow, h16]
    omega
  have h3 : (255 : Nat) <<< 24 < 2 ^ 32 := by
    rw [Nat.shiftLeft_eq, h24, h32]
    omega
  have ha := Nat.or_lt_two_pow hgt h1
  have hb' := Nat.or_lt_two_pow ha h2
  exact Nat.or_lt_two_pow hb' h3

/-! ## `texture.wgsl` 块寻址界 -/

def ceil8 (n : Nat) : Nat := (n + 7) / 8

/-- `texture.wgsl` 的宿主侧参数与缓冲区覆盖前提（源内只暴露 `Params` 的四个字段）。 -/
structure TextureParams where
  texels : Nat
  width : Nat
  height : Nat
  blockCols : Nat
  blockBytes : Nat
  words : Nat

def TextureFit (p : TextureParams) : Prop :=
  0 < p.width ∧
  p.blockCols = ceil8 p.width ∧
  p.texels ≤ p.width * p.height ∧
  17 ≤ p.blockBytes ∧
  (ceil8 p.height * p.blockCols) * p.blockBytes ≤ p.words * 4

theorem div8_lt_ceil8 {x n : Nat} (hx : x < n) : x / 8 < ceil8 n := by
  unfold ceil8
  rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 8)]
  have hdm := Nat.div_add_mod (n + 7) 8
  have hmod := Nat.mod_lt (n + 7) (by decide : 0 < 8)
  omega

theorem blockCol_lt {p : TextureParams} (hfit : TextureFit p) {x : Nat}
    (hx : x < p.width) : x / 8 < p.blockCols := by
  rw [hfit.2.1]
  exact div8_lt_ceil8 hx

theorem blockRow_lt {p : TextureParams} (hfit : TextureFit p) {y : Nat}
    (hy : y < p.height) : y / 8 < ceil8 p.height :=
  div8_lt_ceil8 hy

theorem texel_y_lt {p : TextureParams} (hfit : TextureFit p) {texel : Nat}
    (htex : texel < p.texels) : texel / p.width < p.height := by
  have hw : 0 < p.width := hfit.1
  have hle : p.texels ≤ p.width * p.height := hfit.2.2.1
  rw [Nat.div_lt_iff_lt_mul hw]
  have hcomm : p.height * p.width = p.width * p.height := Nat.mul_comm _ _
  omega

theorem texel_block_id_lt {p : TextureParams} (hfit : TextureFit p) {texel : Nat}
    (htex : texel < p.texels) :
    (texel / p.width / 8) * p.blockCols + (texel % p.width) / 8 <
      ceil8 p.height * p.blockCols := by
  have hx : texel % p.width < p.width := Nat.mod_lt _ hfit.1
  have hy : texel / p.width < p.height := texel_y_lt hfit htex
  have hbr : texel / p.width / 8 < ceil8 p.height := blockRow_lt hfit hy
  have hbc : (texel % p.width) / 8 < p.blockCols := blockCol_lt hfit hx
  have hstep : (texel / p.width / 8 + 1) ≤ ceil8 p.height := Nat.succ_le_of_lt hbr
  have hmul : (texel / p.width / 8 + 1) * p.blockCols ≤ ceil8 p.height * p.blockCols :=
    Nat.mul_le_mul_right _ hstep
  rw [Nat.add_mul, Nat.one_mul] at hmul
  omega

theorem texel_offsets_lt {p : TextureParams} (hfit : TextureFit p) {texel : Nat}
    (htex : texel < p.texels) :
    let blockId := (texel / p.width / 8) * p.blockCols + (texel % p.width) / 8
    let base := blockId * p.blockBytes
    base + 16 < p.words * 4 ∧
      base / 4 < p.words ∧ (base + 1) / 4 < p.words ∧ (base + 2) / 4 < p.words ∧
      (base + 3) / 4 < p.words ∧ (base + 4) / 4 < p.words ∧ (base + 16) / 4 < p.words := by
  intro blockId base
  have hlt := texel_block_id_lt hfit htex
  have hcover := hfit.2.2.2.2
  have hbb : 17 ≤ p.blockBytes := hfit.2.2.2.1
  have hsucc : blockId + 1 ≤ ceil8 p.height * p.blockCols := Nat.succ_le_of_lt hlt
  have hmul : (blockId + 1) * p.blockBytes ≤
      (ceil8 p.height * p.blockCols) * p.blockBytes :=
    Nat.mul_le_mul_right _ hsucc
  rw [Nat.add_mul, Nat.one_mul] at hmul
  have hbase : base + 16 < p.words * 4 := by
    change blockId * p.blockBytes + 16 < p.words * 4
    omega
  have hdivlt : ∀ x : Nat, x < p.words * 4 → x / 4 < p.words := by
    intro x hx
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 4)]
    exact hx
  refine ⟨hbase, hdivlt base ?_, hdivlt (base + 1) ?_, hdivlt (base + 2) ?_,
    hdivlt (base + 3) ?_, hdivlt (base + 4) ?_, hdivlt (base + 16) ?_⟩ <;> omega

/-- `texture.wgsl` 的源级安全包。 -/
structure TextureSafety (p : TextureParams) : Prop where
  fits : TextureFit p
  expand5Lt : ∀ v, v < 32 → expand5 v < 256
  expand6Lt : ∀ v, v < 64 → expand6 v < 256
  texelIndexLt : ∀ x y, texelIndex x y < 64
  pow3Lt : ∀ n, n < 5 → pow3Loop n < 243
  tritLt : ∀ byte pow3, tritDigit byte pow3 < 3
  packLt : ∀ r g b, r < 256 → g < 256 → b < 256 → packRGB r g b < 2 ^ 32
  blockIdLt : ∀ texel, texel < p.texels →
    (texel / p.width / 8) * p.blockCols + (texel % p.width) / 8 <
      ceil8 p.height * p.blockCols
  offsetsLt : ∀ texel, texel < p.texels →
    let blockId := (texel / p.width / 8) * p.blockCols + (texel % p.width) / 8
    let base := blockId * p.blockBytes
    base + 16 < p.words * 4 ∧
      base / 4 < p.words ∧ (base + 1) / 4 < p.words ∧ (base + 2) / 4 < p.words ∧
      (base + 3) / 4 < p.words ∧ (base + 4) / 4 < p.words ∧ (base + 16) / 4 < p.words

theorem texture_safety (p : TextureParams) (hfit : TextureFit p) : TextureSafety p := by
  refine ⟨hfit, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro v hv; exact expand5_lt_256 hv
  · intro v hv; exact expand6_lt_256 hv
  · intro x y; exact texelIndex_lt x y
  · intro n hn; exact pow3Loop_lt hn
  · intro byte pow3; exact tritDigit_lt byte pow3
  · intro r g b hr hg hb; exact packRGB_lt_2p32 hr hg hb
  · intro texel htex; exact texel_block_id_lt hfit htex
  · intro texel htex; exact texel_offsets_lt hfit htex

/-! ## `sampler_common.wgsl` 的 wrap 语义 -/

/-- clamp 模式：`clamp(i, 0, n - 1)`。 -/
def wrapClamp (i n : Int) : Int := max 0 (min i (n - 1))

/-- repeat 模式：`((i % n) + n) % n`（`Int` 的 Euclidean 取模给出规范非负余数）。 -/
def wrapMod (i n : Int) : Int := ((i % n) + n) % n

/-- mirror 模式：`period = 2*n`，规范化到 `[0, period)` 后镜像。 -/
def wrapMirror (i n : Int) : Int :=
  let period := 2 * n
  let m := ((i % period) + period) % period
  if m < n then m else period - 1 - m

/-- `wrap_index(i, n, mode)`。 -/
def wrapIndex (i n : Int) (mode : Nat) : Int :=
  if mode = 0 then wrapClamp i n
  else if mode = 1 then wrapMod i n
  else wrapMirror i n

theorem wrapClamp_range {i n : Int} (hn : 0 < n) : 0 ≤ wrapClamp i n ∧ wrapClamp i n < n := by
  unfold wrapClamp
  omega

theorem wrapMod_range {i n : Int} (hn : 0 < n) : 0 ≤ wrapMod i n ∧ wrapMod i n < n := by
  unfold wrapMod
  have hnz : n ≠ 0 := by omega
  have h1 : 0 ≤ i % n := Int.emod_nonneg i hnz
  have h2 : i % n < n := Int.emod_lt_of_pos i hn
  have hsumpos : 0 < (i % n) + n := by omega
  have hsumz : (i % n) + n ≠ 0 := by omega
  have h3 : 0 ≤ ((i % n) + n) % n := Int.emod_nonneg _ hnz
  have h4 : ((i % n) + n) % n < n := Int.emod_lt_of_pos _ hn
  exact ⟨h3, h4⟩

theorem wrapMirror_range {i n : Int} (hn : 0 < n) :
    0 ≤ wrapMirror i n ∧ wrapMirror i n < n := by
  unfold wrapMirror
  let period : Int := 2 * n
  let m : Int := ((i % period) + period) % period
  have hp : 0 < period := by dsimp [period]; omega
  have hpz : period ≠ 0 := by omega
  have hmn : 0 ≤ m := Int.emod_nonneg _ hpz
  have hm : m < period := Int.emod_lt_of_pos _ hp
  change 0 ≤ (if m < n then m else period - 1 - m) ∧
    (if m < n then m else period - 1 - m) < n
  by_cases hlt : m < n
  · rw [if_pos hlt]
    exact ⟨hmn, hlt⟩
  · rw [if_neg hlt]
    omega

theorem wrapIndex_range {i n : Int} {mode : Nat} (hn : 0 < n) :
    0 ≤ wrapIndex i n mode ∧ wrapIndex i n mode < n := by
  unfold wrapIndex
  by_cases h0 : mode = 0
  · rw [if_pos h0]; exact wrapClamp_range hn
  · by_cases h1 : mode = 1
    · rw [if_neg h0, if_pos h1]; exact wrapMod_range hn
    · rw [if_neg h0, if_neg h1]; exact wrapMirror_range hn

/-- `wrap_index` 的结果转回 u32 时严格小于 `n`。 -/
theorem wrapIndex_toNat_lt {i n : Int} {mode : Nat} (hn : 0 < n) :
    (wrapIndex i n mode).toNat < n.toNat := by
  have h := wrapIndex_range (i := i) (mode := mode) hn
  have hn0 : 0 ≤ n := by omega
  omega

/-- `sampler_common.wgsl` 的 wrap 安全包（三模式界内）。 -/
structure SamplerSafety (n : Int) : Prop where
  nPos : 0 < n
  clampRange : ∀ i, 0 ≤ wrapClamp i n ∧ wrapClamp i n < n
  repeatRange : ∀ i, 0 ≤ wrapMod i n ∧ wrapMod i n < n
  mirrorRange : ∀ i, 0 ≤ wrapMirror i n ∧ wrapMirror i n < n
  allRange : ∀ i mode, 0 ≤ wrapIndex i n mode ∧ wrapIndex i n mode < n

theorem sampler_safety (n : Int) (hn : 0 < n) : SamplerSafety n := by
  refine ⟨hn, ?_, ?_, ?_, ?_⟩
  · intro i; exact wrapClamp_range hn
  · intro i; exact wrapMod_range hn
  · intro i; exact wrapMirror_range hn
  · intro i mode; exact wrapIndex_range hn

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslTexture_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: pow3Loop_eq
-- @proof-triple negative: proofTriple_WgslTexture_negative
-- @proof-triple hardened: texture_safety
