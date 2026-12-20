/-
trit-formal / WSPNetF32.lean

`crates/trit-wspace/src/net.rs` 的 f32 读数层模型（在 `WSPF32Bits` 的分类层之上）：

- `LayerF` / `checkScales` / `withScalesF` / `checkBiasF32` / `withBiasF32F`：
  对应 `Layer::with_scales` 与 `Layer::with_bias_f32` 的构造期校验（空层、长度、
  scale 位模式、bias_f32 长度与有限性）；
- `decodeDyad` / `roundMag` / `roundDyad` / `f32Mul` / `f32Add`：按 IEEE-754 binary32
  round-to-nearest-ties-to-even 的精确二进有理数舍入模型，逐指令模拟 `Layer::raw`
  的 `acc += f32::from(w) * x` 与 `scale * acc`（不重排、不融合乘加）；
- `rawLayer` / `rawTritLayer` / `activateF` / `readoutF`：对应 `Layer::raw` /
  `Layer::raw_trit` / `Layer::activate` / `Net::readout` 的 f32 读数全路径；
- `signF32`：对应 `sign_f32`，按位模式把 `-0.0`、`+0.0`、NaN（任意载荷）判为
  `Zero`，`±∞` 与有限非零按符号位判 `Pos`/`Neg`；
- `isPermF` / `permuteRowsF`：对应 `Net::permute_rows` 的合法性检查与行列置换
  （目标层或下一层带 `resid` 时拒绝）；
- `stateHash`：对应 `Net::state_hash`（FNV-1a 64，只覆盖层数、形状、`resid`、
  三值权重与偏置，不含 scale / bias_f32）。

模型边界：
- NaN 结果的载荷不逐位建模：任一 NaN 操作数或 `∞ - ∞` / `0 * ∞` 统一返回
  规范 quiet NaN `0x7FC00000`；涉及 NaN 的读数只按 `signF32` 的 `Zero` 判定，
  不参与 `raw*` 逐位对拍；
- `±0` 的符号按 IEEE 规则跟踪（`-0 + -0 = -0`、异号抵消为 `+0`、乘零取异或符号）；
- 与 Rust 的对齐由 `WspVectors` 的 `NetF32Vectors` 逐例 `decide` 钉住：构造门、
  `sign_f32` 边界、单层 `raw`、多层 `readout`、顺序舍入、`permute_rows` 正负例、
  `state_hash` 数值。
-/

import TritFormal.WSP
import TritFormal.WSPF32Bits
import Init.RCases

-- @proof-triple positive: fnvBytes_append
-- @proof-triple negative: signF32_qnan_ne_true
-- @proof-triple hardened: withBiasF32F_cons



set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace NetF32

open Trit

abbrev Bits := F32Bits.Bits

def posZero : Bits := 0x00000000
def negZeroBits : Bits := 0x80000000
def infBits : Bits := 0x7F800000
def qnanBits : Bits := 0x7FC00000

/-! ## 位模式解码与舍入（纯 Int/Nat 二进有理数，kernel 可归约） -/

/-- 精确二进有理数 `m · 2^e`；不归一化，保证运算可归约。 -/
structure Dyad where
  m : Int
  e : Int
deriving DecidableEq

def expNat (b : Bits) : Nat := (F32Bits.expField b).toNat
def mantNat (b : Bits) : Nat := (F32Bits.mantField b).toNat

/-- 有限位模式解码成精确二进有理数（非有限位模式未被调用，零返回 `0·2^0`）。 -/
def decodeDyad (b : Bits) : Dyad :=
  let sign : Int := if F32Bits.negative b then -1 else 1
  let e := expNat b
  if e = 0 then
    if mantNat b = 0 then { m := 0, e := 0 }
    else { m := sign * Int.ofNat (mantNat b), e := -149 }
  else
    { m := sign * Int.ofNat (2 ^ 23 + mantNat b), e := (e : Int) - 150 }

/-- 两个二进有理数相加（对齐到较小指数）。 -/
def dyadAdd (x y : Dyad) : Dyad :=
  if x.e ≤ y.e then
    { m := x.m + y.m * Int.ofNat (2 ^ (y.e - x.e).toNat), e := x.e }
  else
    { m := x.m * Int.ofNat (2 ^ (x.e - y.e).toNat) + y.m, e := y.e }

/-- 两个二进有理数相乘。 -/
def dyadMul (x y : Dyad) : Dyad :=
  { m := x.m * y.m, e := x.e + y.e }

/-- 非负数 `a` 除以 `2^shift` 后按 round-to-nearest-ties-to-even 取整到 `Nat`。 -/
def roundDivPow2 (a shift : Nat) : Nat :=
  let d := 2 ^ shift
  let q := a / d
  let r := a % d
  if 2 * r < d then q
  else if d < 2 * r then q + 1
  else if q % 2 = 0 then q else q + 1

/-- 正幅值 `a · 2^e`（`a > 0`）舍入到 binary32 的无符号幅值位模式。 -/
def roundMag (a : Nat) (e : Int) : Bits :=
  let bl := Nat.log2 a
  let bigE : Int := e + (bl : Int)
  if bigE < -126 then
    let shiftE : Int := e + 149
    let q :=
      if shiftE ≥ 0 then a * 2 ^ shiftE.toNat
      else roundDivPow2 a (-shiftE).toNat
    if q = 0 then posZero
    else if q ≥ 2 ^ 23 then UInt32.ofNat (2 ^ 23)
    else UInt32.ofNat q
  else if bigE > 127 then infBits
  else
    let q :=
      if bl > 23 then roundDivPow2 a (bl - 23)
      else a * 2 ^ (23 - bl)
    if q ≥ 2 ^ 24 then
      let bigE2 := bigE + 1
      if bigE2 > 127 then infBits
      else UInt32.ofNat (((bigE2 + 127).toNat) * 2 ^ 23)
    else
      let mant := q - 2 ^ 23
      UInt32.ofNat (((bigE + 127).toNat) * 2 ^ 23 + mant)

/-- 给无符号幅值位模式补符号位。 -/
def setSign (neg : Bool) (mag : Bits) : Bits :=
  if neg then mag ||| 0x80000000 else mag &&& 0x7FFFFFFF

/-- 二进有理数结果舍入到 binary32；精确零由 `negZero` 决定符号。 -/
def roundDyad (d : Dyad) (negZero : Bool) : Bits :=
  if d.m = 0 then
    if negZero then negZeroBits else posZero
  else
    setSign (d.m < 0) (roundMag d.m.natAbs d.e)

/-! ## sign_f32 -/

/-- `sign_f32`：只看位模式分类，`NaN` / `±0` 都是 `Zero`，`±∞` 按符号位。 -/
def signF32 (b : Bits) : Trit :=
  if F32Bits.isNaNb b || F32Bits.isZero b then .Unknown
  else if F32Bits.negative b then .False else .True

theorem signF32_zero_iff (b : Bits) :
    signF32 b = .Unknown ↔ F32Bits.isNaNb b = true ∨ F32Bits.isZero b = true := by
  unfold signF32
  by_cases hn : F32Bits.isNaNb b = true <;>
    by_cases hz : F32Bits.isZero b = true <;>
    by_cases hneg : F32Bits.negative b = true <;>
    simp [hn, hz, hneg]

/-- `sign_f32` 的判决与 `WSP.signOf` 的符号分支在有限非零处方向一致：
正有限位模式（符号位 0 且非零）判 `Pos`，负有限位模式判 `Neg`。 -/
theorem signF32_of_neg {b : Bits} (hn : F32Bits.isNaNb b = false)
    (hz : F32Bits.isZero b = false) (hneg : F32Bits.negative b = true) :
    signF32 b = .False := by
  simp [signF32, hn, hz, hneg]

theorem signF32_of_pos {b : Bits} (hn : F32Bits.isNaNb b = false)
    (hz : F32Bits.isZero b = false) (hneg : F32Bits.negative b = false) :
    signF32 b = .True := by
  simp [signF32, hn, hz, hneg]

/-- 完整分支：`signF32` 的四种输出来源。 -/
theorem signF32_cases (b : Bits) :
    (F32Bits.isNaNb b = true ∧ signF32 b = .Unknown) ∨
    (F32Bits.isZero b = true ∧ signF32 b = .Unknown) ∨
    (F32Bits.isNaNb b = false ∧ F32Bits.isZero b = false ∧
      F32Bits.negative b = true ∧ signF32 b = .False) ∨
    (F32Bits.isNaNb b = false ∧ F32Bits.isZero b = false ∧
      F32Bits.negative b = false ∧ signF32 b = .True) := by
  unfold signF32
  by_cases hn : F32Bits.isNaNb b = true <;>
    by_cases hz : F32Bits.isZero b = true <;>
    by_cases hneg : F32Bits.negative b = true <;>
    simp [hn, hz, hneg]

/-! ## f32 乘加 -/

/-- `f32::from(trit.to_i8())` 的位模式。 -/
def tritBits : Trit → Bits
  | .False => 0xBF800000
  | .Unknown => 0x00000000
  | .True => 0x3F800000

/-- IEEE binary32 乘法（round-to-nearest-even；NaN 载荷统一规范 quiet NaN）。 -/
def f32Mul (a b : Bits) : Bits :=
  if F32Bits.isNaNb a || F32Bits.isNaNb b then qnanBits
  else if F32Bits.isInfb a then
    if F32Bits.isZero b then qnanBits
    else setSign (xor (F32Bits.negative a) (F32Bits.negative b)) infBits
  else if F32Bits.isInfb b then
    if F32Bits.isZero a then qnanBits
    else setSign (xor (F32Bits.negative a) (F32Bits.negative b)) infBits
  else if F32Bits.isZero a || F32Bits.isZero b then
    setSign (xor (F32Bits.negative a) (F32Bits.negative b)) posZero
  else
    roundDyad (dyadMul (decodeDyad a) (decodeDyad b)) false

/-- IEEE binary32 加法（round-to-nearest-even；`-0 + -0 = -0`，异号抵消为 `+0`）。 -/
def f32Add (a b : Bits) : Bits :=
  if F32Bits.isNaNb a || F32Bits.isNaNb b then qnanBits
  else if F32Bits.isInfb a then
    if F32Bits.isInfb b then
      if F32Bits.negative a = F32Bits.negative b then a else qnanBits
    else a
  else if F32Bits.isInfb b then b
  else if F32Bits.isZero a && F32Bits.isZero b then
    if F32Bits.negative a && F32Bits.negative b then negZeroBits else posZero
  else
    roundDyad (dyadAdd (decodeDyad a) (decodeDyad b)) false

/-- 一位权重与一位输入的三值乘积（`raw_trit` 里 `f32::from(w) * f32::from(x)`）。 -/
def tritProduct (w x : Trit) : Bits := f32Mul (tritBits w) (tritBits x)

/-- 一行 f32 累加：`acc := bias; acc += f32(w) * x; scale * acc`。 -/
def rawRow (bias : Trit) (ws : List Trit) (xs : List Bits) (scale : Bits) : Bits :=
  let acc :=
    (ws.zip xs).foldl
      (fun acc (w, x) => f32Add acc (f32Mul (tritBits w) x))
      (tritBits bias)
  f32Mul scale acc

/-- 一行三值输入的 f32 累加：`acc := bias; acc += f32(w) * f32(x); scale * acc`。 -/
def rawTritRow (bias : Trit) (ws xs : List Trit) (scale : Bits) : Bits :=
  let acc :=
    (ws.zip xs).foldl
      (fun acc (w, x) => f32Add acc (tritProduct w x))
      (tritBits bias)
  f32Mul scale acc

/-- 一层构造参数。`resid` 只供 `stateHash` / 置换保持使用。 -/
structure LayerF where
  rows : Nat
  cols : Nat
  trits : List Trit
  bias : List Trit
  scales : List Bits
  biasF : List Bits
  resid : Bool := false
deriving DecidableEq

/-- 第 `r` 行的权重切片（行主序）。 -/
def rowOf (l : LayerF) (r : Nat) : List Trit :=
  (l.trits.drop (r * l.cols)).take l.cols

/-- `Layer::with_scales` 的接受判定：非空层、长度匹配、每个 scale 位模式通过 `checkScale`。 -/
def checkScales (rows cols : Nat) (trits bias : List Trit) (scales : List Bits) : Bool :=
  rows != 0 && cols != 0 && trits.length == rows * cols && bias.length == rows &&
    scales.length == rows && scales.all F32Bits.checkScale

/-- `Layer::with_scales`：通过检查才构造，否则 `none`。 -/
def withScalesF (rows cols : Nat) (trits bias : List Trit) (scales : List Bits) :
    Option LayerF :=
  if checkScales rows cols trits bias scales then
    some { rows := rows, cols := cols, trits := trits, bias := bias,
           scales := scales, biasF := [], resid := false }
  else none

/-- `Layer::with_bias_f32` 的接受判定：空表清空总是成功；否则长度等于 rows 且全部有限。 -/
def checkBiasF32 (rows : Nat) (values : List Bits) : Bool :=
  values.isEmpty || (values.length == rows && F32Bits.allFinite values)

/-- `Layer::with_bias_f32`：空表清空，非空要求长度与有限性。 -/
def withBiasF32F (l : LayerF) (values : List Bits) : Option LayerF :=
  if values.isEmpty then some { l with biasF := [] }
  else if values.length == l.rows && F32Bits.allFinite values then
    some { l with biasF := values }
  else none

/-- `checkBiasF32` 拆成两条与 Rust 分支一致的引理。 -/
theorem withBiasF32F_nil (l : LayerF) :
    withBiasF32F l [] = some { l with biasF := [] } := by
  simp [withBiasF32F]

theorem withBiasF32F_cons (l : LayerF) (v : Bits) (vs : List Bits) :
    withBiasF32F l (v :: vs) =
      if (v :: vs).length == l.rows && F32Bits.allFinite (v :: vs) then
        some { l with biasF := v :: vs }
      else none := by
  simp [withBiasF32F]

/-! ## 层前向、读数 -/

/-- 一行的三值激活：`sign(bias + Σ w·x)`（`zip` 截断与 Rust 一致）。 -/
def actRow (l : LayerF) (r : Nat) (xs : List Trit) : Trit :=
  let bias := (l.bias[r]?).map Trit.toInt |>.getD 0
  let dot := ((rowOf l r).zipWith (fun w x => w.toInt * x.toInt) xs).sum
  signOf (bias + dot)

/-- 一层三值前向：`rows` 行激活。 -/
def activateF (l : LayerF) (xs : List Trit) : List Trit :=
  (List.range l.rows).map (fun r => actRow l r xs)

/-- 一层 f32 读数（`Layer::raw`）：每行 `scale * (bias + Σ f32(w)*x)` 顺序累加。 -/
def rawLayer (l : LayerF) (input : List Bits) : List Bits :=
  (List.range l.rows).map fun r =>
    let scale := l.scales.getD r posZero
    let bias := l.bias.getD r .Unknown
    rawRow bias (rowOf l r) input scale

/-- 一层三值输入的 f32 读数（`Layer::raw_trit`）。 -/
def rawTritLayer (l : LayerF) (input : List Trit) : List Bits :=
  (List.range l.rows).map fun r =>
    let scale := l.scales.getD r posZero
    let bias := l.bias.getD r .Unknown
    rawTritRow bias (rowOf l r) input scale

/-- 尾段读数：中间层 `activate`，最后一层 `raw_trit`。 -/
def readoutTail : List LayerF → List Trit → Option (List Bits)
  | [], _ => none
  | [last], cur => some (rawTritLayer last cur)
  | mid :: rest, cur => readoutTail rest (activateF mid cur)

/-- `Net::readout`：单层直接 `raw`；多层首层 `raw` 后逐项 `signF32`，中间层
三值前向，末层 `raw_trit`。输入长度不等于首层 `cols` 返回 `none`。 -/
def readoutF : List LayerF → List Bits → Option (List Bits)
  | [], _ => none
  | [l], input => if input.length = l.cols then some (rawLayer l input) else none
  | l0 :: rest, input =>
      if input.length = l0.cols then
        let first := (rawLayer l0 input).map signF32
        readoutTail rest first
      else none

/-! ## 行置换 -/

/-- 行置换合法性：长度等于 `n`、每项在 `[0,n)` 内、无重复（即 `0..n-1` 的一个排列）。 -/
def isPermF (n : Nat) (perm : List Nat) : Bool :=
  perm.length == n && perm.all (fun p => decide (p < n)) && decide perm.Nodup

theorem isPermF_sound {n : Nat} {perm : List Nat} (h : isPermF n perm = true) :
    perm.length = n ∧ (∀ p ∈ perm, p < n) ∧ perm.Nodup := by
  unfold isPermF at h
  simp only [Bool.and_eq_true, beq_iff_eq, List.all_eq_true, decide_eq_true_eq] at h
  obtain ⟨⟨hlen, hall⟩, hnd⟩ := h
  exact ⟨hlen, hall, hnd⟩

/-- 按 `perm` 重排一层的行（`bias_f32` 非空时同步置换，空时保持空）。 -/
def permuteLayerRows (l : LayerF) (perm : List Nat) : LayerF :=
  { l with
    trits := perm.flatMap (fun old => rowOf l old)
    bias := perm.map (fun old => l.bias.getD old .Unknown)
    scales := perm.map (fun old => l.scales.getD old posZero)
    biasF := if l.biasF.isEmpty then []
             else perm.map (fun old => l.biasF.getD old posZero) }

/-- 按 `perm` 重排一层的列（下一层隐藏单元重命名）。 -/
def permuteLayerCols (l : LayerF) (perm : List Nat) : LayerF :=
  { l with
    trits := (List.range l.rows).flatMap fun r =>
      perm.map fun old => (rowOf l r).getD old .Unknown }

/-- 列表单点更新（越界不变）。 -/
def updateAt : List LayerF → Nat → (LayerF → LayerF) → List LayerF
  | [], _, _ => []
  | x :: xs, 0, f => f x :: xs
  | x :: xs, n + 1, f => x :: updateAt xs n f

/-- 置换会碰到残差跳连：目标层或下一层 `resid` 为真，或越界。 -/
def residBlocksPermute (layers : List LayerF) (k : Nat) : Bool :=
  match layers[k]?, layers[k+1]? with
  | some a, some b => a.resid || b.resid
  | _, _ => false

/-- `Net::permute_rows`：检查层号不是输出层、不碰残差跳连、perm 是合法排列，然后同时
置换该层行与下一层列；失败返回 `none`。 -/
def permuteRowsF (layers : List LayerF) (k : Nat) (perm : List Nat) : Option (List LayerF) :=
  if h : k < layers.length then
    if k + 1 == layers.length then none
    else if residBlocksPermute layers k then none
    else if perm.length != (layers[k]'h).rows then none
    else if !isPermF (layers[k]'h).rows perm then none
    else
      let l1 := updateAt layers k (fun l => permuteLayerRows l perm)
      let l2 := updateAt l1 (k + 1) (fun l => permuteLayerCols l perm)
      some l2
  else none

theorem permuteRowsF_output_layer {layers : List LayerF} {k : Nat} {perm : List Nat}
    (h : k + 1 = layers.length) : permuteRowsF layers k perm = none := by
  unfold permuteRowsF
  by_cases hk : k < layers.length
  · simp [hk, h]
  · simp [hk]

theorem permuteRowsF_bad_layer {layers : List LayerF} {k : Nat} {perm : List Nat}
    (h : ¬ k < layers.length) : permuteRowsF layers k perm = none := by
  simp [permuteRowsF, h]

/-! ## 状态哈希 -/

/-- `u64` 的小端 8 字节。 -/
def u64Bytes (x : Nat) : List Nat :=
  (List.range 8).map (fun i => (x / 2 ^ (8 * i)) % 256)

/-- 三值 `to_i8() as u8` 的字节（`-1 → 255`、`0 → 0`、`+1 → 1`）。 -/
def tritByte : Trit → Nat
  | .False => 255
  | .Unknown => 0
  | .True => 1

/-- FNV-1a 64 单字节步进（`u64` 回绕等价于模 `2^64`）。 -/
def fnvByte (h b : Nat) : Nat :=
  ((h ^^^ b) * 0x100000001b3) % 2 ^ 64

/-- FNV-1a 64 字节串折叠。 -/
def fnvBytes (h : Nat) (bs : List Nat) : Nat :=
  bs.foldl fnvByte h

/-- FNV-1a 64 折叠可拼接：先喂 `a` 再喂 `b` 等于一次喂 `a ++ b`。 -/
theorem fnvBytes_append (h : Nat) (a b : List Nat) :
    fnvBytes h (a ++ b) = fnvBytes (fnvBytes h a) b := by
  induction a generalizing h with
  | nil => simp [fnvBytes]
  | cons x xs ih =>
      simp only [List.cons_append, fnvBytes, List.foldl_cons] at *
      exact ih (fnvByte h x)

/-- 一层的哈希字节流：`rows` `cols` `resid` 小端、`trits`、`bias`。 -/
def layerBytes (l : LayerF) : List Nat :=
  u64Bytes l.rows ++ u64Bytes l.cols ++ [if l.resid then 1 else 0] ++
    l.trits.map tritByte ++ l.bias.map tritByte

/-- `Net::state_hash` 的完整字节流：层数小端 + 逐层字节流。 -/
def stateBytes (layers : List LayerF) : List Nat :=
  u64Bytes layers.length ++ layers.flatMap layerBytes

/-- `Net::state_hash`：层数、每层 `rows/cols/resid`、`trits`、`bias` 顺序喂入 FNV-1a 64；
不含 `scales` 与 `bias_f32`。 -/
def stateHash (layers : List LayerF) : Nat :=
  fnvBytes 0xcbf29ce484222325 (stateBytes layers)

/-! ## 基本相容性 -/

theorem activateF_length (l : LayerF) (xs : List Trit) :
    (activateF l xs).length = l.rows := by
  simp [activateF]

theorem rawLayer_length (l : LayerF) (input : List Bits) :
    (rawLayer l input).length = l.rows := by
  simp [rawLayer]

theorem rawTritLayer_length (l : LayerF) (input : List Trit) :
    (rawTritLayer l input).length = l.rows := by
  simp [rawTritLayer]

theorem withScalesF_some_iff {rows cols : Nat} {trits bias : List Trit} {scales : List Bits}
    {l : LayerF} :
    withScalesF rows cols trits bias scales = some l ↔
      checkScales rows cols trits bias scales = true ∧
        l = { rows := rows, cols := cols, trits := trits, bias := bias,
              scales := scales, biasF := [], resid := false } := by
  unfold withScalesF
  by_cases h : checkScales rows cols trits bias scales = true
  · simp [h, eq_comm]
  · simp [h]

/-- NaN 不能判成 `True`（`sign_f32` 对 NaN 必须弃权）。 -/
theorem signF32_qnan_ne_true : signF32 0x7FC00000 ≠ .True := by decide

end NetF32
end WSP
end TritFormal