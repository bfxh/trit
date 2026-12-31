/-
trit-formal / Spec/SimdScalarSpec.lean

**规格隔离层**：`crates/trit-ops/src/simd/{act,scalar}.rs` 的隔离契约。

模型口径：
- `act.rs`：`checkActModel` 按 f32 位模式建模“先检查长度是否为 32 的倍数，
  再按顺序找第一个非有限值”；`quantizeActQ8Model` 的输出只建模 Q8 结果与
  scale 向量的**长度/块数**（`qLen = n`，`dLen = n / 32`），逐元素 round /
  clamp / scale 数值由 `crates/trit-ops/tests/lean_simd_scalar_anchor.rs`
  对真实 `quantize_act_q8` 输出断言；
- `scalar.rs`：`f16Kind` 按 IEEE 754 binary16 位域分类（指数全 0 / 全 1 /
  其余）；`rowDotMaskGo` 按 64-bit 双导轨逐位加减重放 `row_dot_mask`；
  `rowDotZip` 重放 `row_dot_f32` 的 zip 累加；`q4BlockDot` 重放 Q4_0 的
  nibble（低 4 位 → 前 16 个 q，高 4 位 → 后 16 个 q）；`rowDotQ4Model`
  只建模“每块整数点积 × f16 scale × 激活 scale”的求和结构；f16 浮点
  数值解码、f32 舍入与加法顺序由 Rust 锚点承接；
- `row_dot_mask` 空行返回 `+0.0` 的符号语义由 Rust 锚点断言（Lean 模型
  只记录整数累加起点 `0`）。
-/

import TritFormal.Spec.QuantScaleSpec

namespace TritFormal
namespace SimdScalarSpec

open QuantScaleSpec (F32Bits isFiniteb firstNonFiniteGo)

/-! ## Q8 激活量化入口（`simd/act.rs`） -/

/-- `act::check` 的结果模型（自带 `DecidableEq`）。 -/
inductive ActCheckResult where
  | ok
  | notAligned (len : Nat)
  | nonFinite (index : Nat) (value : F32Bits)
  deriving DecidableEq, Repr

/-- `act::check` 的模型：长度对齐优先，其次逐项有限性。 -/
def checkActModel (values : List F32Bits) : ActCheckResult :=
  if values.length % 32 = 0 then
    match firstNonFiniteGo 0 values with
    | some p => .nonFinite p.1 p.2
    | none => .ok
  else
    .notAligned values.length

/-- `quantize_act_q8` 输出的长度/块数模型。 -/
structure ActQ8Shape where
  qLen : Nat
  dLen : Nat
  deriving DecidableEq, Repr

/-- `quantize_act_q8` 的结果模型。 -/
inductive ActQuantResult where
  | ok (shape : ActQ8Shape)
  | notAligned (len : Nat)
  | nonFinite (index : Nat) (value : F32Bits)
  deriving DecidableEq, Repr

/-- `quantize_act_q8` 的模型：校验通过后 q 长度 = 输入长度，scale 个数 = `n/32`。 -/
def quantizeActQ8Model (values : List F32Bits) : ActQuantResult :=
  match checkActModel values with
  | .notAligned len => .notAligned len
  | .nonFinite i b => .nonFinite i b
  | .ok => .ok ⟨values.length, values.length / 32⟩

/-- `simd/act.rs` 的 refinement 契约。 -/
structure ActQuantRefines where
  /-- 长度非 32 倍数直接报 `notAligned`，优先于非有限检查。 -/
  not_aligned_first : ∀ values, values.length % 32 ≠ 0 →
    quantizeActQ8Model values = .notAligned values.length
  /-- 校验成功当且仅当长度对齐且所有输入有限。 -/
  ok_iff : ∀ values,
    checkActModel values = .ok ↔
      values.length % 32 = 0 ∧ ∀ b ∈ values, isFiniteb b = true
  /-- 对齐且扫描到首个非有限值时报告其下标与位模式。 -/
  nonfinite_first : ∀ values i b,
    values.length % 32 = 0 → firstNonFiniteGo 0 values = some (i, b) →
    quantizeActQ8Model values = .nonFinite i b
  /-- 成功时输出长度恰为输入长度与块数。 -/
  output_lengths : ∀ values out,
    quantizeActQ8Model values = .ok out →
    out.qLen = values.length ∧ out.dLen = values.length / 32
  /-- 成功时 q 长度恰为 32 倍块数。 -/
  block_cover : ∀ values out,
    quantizeActQ8Model values = .ok out → out.qLen = out.dLen * 32

/-! ## 标量回退内核（`simd/scalar.rs`） -/

/-- binary16 位域分类。 -/
inductive F16Kind where
  | subnormalOrZero
  | normal
  | inf
  | nan
  deriving DecidableEq, Repr

/-- 指数域（第 10–14 位）。 -/
def f16Exp (h : UInt16) : UInt16 := (h >>> 10) &&& 0x1F

/-- 尾数域（低 10 位）。 -/
def f16Frac (h : UInt16) : UInt16 := h &&& 0x3FF

/-- 符号位。 -/
def f16Negative (h : UInt16) : Bool := (h &&& 0x8000) != 0

/-- `f16_to_f32` 的分类骨架：零/次正规、正规、无穷、NaN。 -/
def f16Kind (h : UInt16) : F16Kind :=
  if f16Exp h = 0 then
    .subnormalOrZero
  else if f16Exp h = 0x1F then
    if f16Frac h = 0 then .inf else .nan
  else
    .normal

/-- 64-bit 单块双导轨逐位加减。 -/
def dotWordGo : Nat → UInt64 → UInt64 → List Int → Int → Int
  | 0, _, _, _, acc => acc
  | fuel + 1, p, n, xs, acc =>
      match xs with
      | [] => acc
      | x :: rest =>
          let acc' :=
            if (p &&& 1) != 0 then acc + x
            else if (n &&& 1) != 0 then acc - x
            else acc
          dotWordGo fuel (p >>> 1) (n >>> 1) rest acc'

/-- 多块双导轨行 × 激活（每块 64 个激活值）。 -/
def rowDotMaskGo : List UInt64 → List UInt64 → List Int → Int
  | p :: ps, n :: ns, xs =>
      dotWordGo 64 p n (xs.take 64) 0 + rowDotMaskGo ps ns (xs.drop 64)
  | _, _, _ => 0

/-- `row_dot_mask` 的模型。 -/
def rowDotMaskModel (pos neg : List UInt64) (x : List Int) : Int :=
  rowDotMaskGo pos neg x

/-- `row_dot_mask2` 的模型：两行分别等于单行模型。 -/
def rowDotMask2Model (posA negA posB negB : List UInt64) (x : List Int) :
    Int × Int :=
  (rowDotMaskGo posA negA x, rowDotMaskGo posB negB x)

/-- `row_dot_f32` / `row_dot_f16` 的 zip 累加模型（整数单位）。 -/
def rowDotZip : List Int → List Int → Int
  | [], _ => 0
  | _, [] => 0
  | a :: as, b :: bs => a * b + rowDotZip as bs

/-- `f16` 已解码后的权重单位点积模型（与 f32 共用 zip 结构）。 -/
def rowDotF16Model (w x : List Int) : Int := rowDotZip w x

/-- Q4_0 低 nibble（标准 4-bit 偏移 8）。 -/
def loNib (b : Nat) : Int := Int.ofNat (b % 16) - 8

/-- Q4_0 高 nibble。 -/
def hiNib (b : Nat) : Int := Int.ofNat ((b / 16) % 16) - 8

/-- 单块 16 字节 Q4_0 与 32 个 Q8 激活的整数点积。 -/
def q4BlockDotGo : List Nat → List Int → List Int → Int
  | [], _, _ => 0
  | _, [], _ => 0
  | _, _, [] => 0
  | byte :: bs, lo :: los, hi :: his =>
      lo * loNib byte + hi * hiNib byte + q4BlockDotGo bs los his

/-- `q4BlockDot`：前 16 个 q 乘低 nibble，后 16 个 q 乘高 nibble。 -/
def q4BlockDot (bytes : List Nat) (q : List Int) : Int :=
  q4BlockDotGo bytes (q.take 16) (q.drop 16)

/-- 三列表逐块求和（`dw * dx * dot`）。 -/
def sumBlockTriples : List Int → List Int → List Int → Int
  | [], _, _ => 0
  | _, [], _ => 0
  | _, _, [] => 0
  | dw :: dws, dx :: dxs, dot :: dots =>
      dot * (dw * dx) + sumBlockTriples dws dxs dots

/-- `row_dot_q4` 的块级结构模型：`dw` 是 f16 解码值、`dx` 是激活 scale、
`dots` 是每块 `q4BlockDot`。 -/
def rowDotQ4Model (dw dx dots : List Int) : Int :=
  sumBlockTriples dw dx dots

/-- f16 位域分类与符号位的 refinement 契约。 -/
structure F16Refines : Prop where
  /-- f16 边界分类：零/次正规、正规、无穷、NaN 与符号位。 -/
  f16_zero_kind : f16Kind 0x0000 = .subnormalOrZero
  f16_neg_zero_kind : f16Kind 0x8000 = .subnormalOrZero
  f16_one_kind : f16Kind 0x3C00 = .normal
  f16_inf_kind : f16Kind 0x7C00 = .inf
  f16_neg_inf_kind : f16Kind 0xFC00 = .inf
  f16_nan_kind : f16Kind 0x7E00 = .nan
  f16_sign : f16Negative 0x8000 = true ∧ f16Negative 0x3C00 = false

/-- 双导轨掩码点积与 zip 点积的 refinement 契约。 -/
structure MaskDotRefines : Prop where
  /-- 空导轨列表的掩码点积为 0（对应空行 `+0.0` 起点）。 -/
  mask_empty : ∀ neg x, rowDotMaskGo [] neg x = 0
  /-- 空负导轨列表同样为 0。 -/
  mask_empty_neg : ∀ pos x, rowDotMaskGo pos [] x = 0
  /-- 双行模型逐项等于单行模型。 -/
  mask2_eq : ∀ pa na pb nb x,
    rowDotMask2Model pa na pb nb x =
      (rowDotMaskModel pa na x, rowDotMaskModel pb nb x)
  /-- 单块掩码算例：bit0=+，bit1=-，bit2=+，其余 0，全 1 激活结果为 1。 -/
  mask_block_example :
    rowDotMaskGo [0b101] [0b010] (List.replicate 64 1) = 1
  /-- zip 点积空输入为 0。 -/
  zip_empty_left : ∀ x, rowDotZip [] x = 0
  zip_empty_right : ∀ w, rowDotZip w [] = 0
  /-- zip 点积在单元素上的值。 -/
  zip_singleton : rowDotZip [3] [4] = 12

/-- Q4_0 nibble 解码与块级乘积模型的 refinement 契约。 -/
structure Q4Refines : Prop where
  /-- Q4 块点积空字节或空 q 时为 0。 -/
  q4_empty_bytes : ∀ q, q4BlockDot [] q = 0
  q4_empty_q : ∀ b, q4BlockDot b [] = 0
  /-- Q4 块点积的 nibble 偏移算例：字节 `0x88` 解码为低 0 高 0，
      字节 `0x00` 解码为低 -8 高 -8。 -/
  q4_nibble_lo : loNib 0x88 = 0 ∧ hiNib 0x88 = 0
  q4_nibble_hi : loNib 0x00 = -8 ∧ hiNib 0x00 = -8
  /-- 块级 Q4 模型空输入为 0。 -/
  q4_model_empty : rowDotQ4Model [] [] [] = 0
  /-- 块级 Q4 模型单块算例：dot=3, dw=2, dx=5 ⇒ 30。 -/
  q4_model_example : rowDotQ4Model [2] [5] [3] = 30

/-- `simd/scalar.rs` 的 refinement 契约。 -/
structure SimdScalarRefines : Prop where
  f16 : F16Refines
  mask : MaskDotRefines
  q4 : Q4Refines

end SimdScalarSpec
end TritFormal