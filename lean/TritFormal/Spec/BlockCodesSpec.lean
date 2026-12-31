/-
trit-formal / Spec/BlockCodesSpec.lean

**规格隔离层**：`crates/trit-ops/src/gf3.rs`、`golay.rs`、`golay_syn.rs`、
`ecc_packed.rs` 的隔离契约。

模型口径：
- `Gf3`：平衡三值 ↔ 标准位 `{0,1,2}`、`add`/`sub`/`neg`/`mul` 的 GF(3) 运算、
  `dotMod3`、行错误叠加/纠正，以及置换码（Hamming）与扩展 Hamming 的控制流模型。
  Hamming 矩阵/伴随式线性与表双射作为 `ValidHamming` 的接口前提，具体 `r=3`/`r=4`
  列构造、全码字空间与表覆盖由 Rust 锚点钉住；
- `Golay`：三元 `[11,6,5]` 的 `B` 矩阵系统编码、`H=[-Bᵀ|I₅]` 伴随式、243 项
  leader 查表与 `decode` 分支；完美码覆盖与单/双错伴随式关系作为 `ValidCode`
  前提，全部 729 码字与 243 错型由 Rust 锚点全空间验证；
- `EccPacked`：双位平面 `(one, two)` 的 5 路 GF(3) 加法/单点减法、Golay 6+5
  分块伴随式与 `decode_planes`、PackedHamming 逐行双平面伴随式与 SECDED 分支；
  Hamming 伴随式表、Golay 分块表与标量语义一致性由 Rust 对照测试钉住。
-/

import Init.Omega
import Init.Data.Nat.Div.Lemmas
import TritFormal.Spec.TritSpec

namespace TritFormal
namespace BlockCodesSpec

open TritSpec

/-! ## GF(3) 标量与通用字操作 -/

/-- 平衡三值 → 标准位 `{0,1,2}`（`-1 → 2`）。 -/
def gfDigit : Tri → Nat
  | .neg => 2
  | .zero => 0
  | .pos => 1

/-- 标准位 → 平衡三值（按 `% 3` 归约，`2 → -1`）。 -/
def gfFromDigit (d : Nat) : Tri :=
  match d % 3 with
  | 0 => .zero
  | 1 => .pos
  | _ => .neg

/-- GF(3) 取负。 -/
def gfNeg : Tri → Tri
  | .neg => .pos
  | .zero => .zero
  | .pos => .neg

/-- GF(3) 加法（平衡环回）。 -/
def gfAdd (a b : Tri) : Tri := gfFromDigit (gfDigit a + gfDigit b)

/-- GF(3) 减法。 -/
def gfSub (a b : Tri) : Tri := gfAdd a (gfNeg b)

/-- GF(3) 乘法。 -/
def gfMul (a b : Tri) : Tri := gfFromDigit (gfDigit a * gfDigit b)

/-- `dot_mod3` 的 zip 归约模型。 -/
def dotMod3 : List Tri → List Tri → Tri
  | a :: as, b :: bs => gfAdd (gfMul a b) (dotMod3 as bs)
  | _, _ => .zero

/-- `dot_mod3` 的未取模数字和（标准位乘积逐项相加）。 -/
def dotResidue : List Tri → List Tri → Nat
  | a :: as, b :: bs => gfDigit a * gfDigit b + dotResidue as bs
  | _, _ => 0

/-- GF(3) 字和（左结合模型）。 -/
def sumWord (xs : List Tri) : Tri :=
  xs.foldl gfAdd .zero

/-- 在字 `pos` 位置加一个 trit 误差（越界不修改）。 -/
def addErrorAt : List Tri → Nat → Tri → List Tri
  | [], _, _ => []
  | x :: xs, 0, d => gfAdd x d :: xs
  | x :: xs, n + 1, d => x :: addErrorAt xs n d

/-- 在字 `pos` 位置减去一个 trit 误差（越界不修改）。 -/
def subAt : List Tri → Nat → Tri → List Tri
  | [], _, _ => []
  | x :: xs, 0, d => gfSub x d :: xs
  | x :: xs, n + 1, d => x :: subAt xs n d

/-- 带默认值的列表取下标（Rust `getD` 模型）。 -/
private def listGetD {α : Type} (fallback : α) : List α → Nat → α
  | [], _ => fallback
  | x :: _, 0 => x
  | _ :: xs, n + 1 => listGetD fallback xs n

/-- 泛型 `takeN`（Rust 切片 `[..n]` 的列表模型）。 -/
def takeN {α : Type} : Nat → List α → List α
  | 0, _ => []
  | _, [] => []
  | n + 1, x :: xs => x :: takeN n xs

/-- 自然数列表求和（避免依赖 noncomputable 的 `List.sum`）。 -/
def sumNat : List Nat → Nat
  | [] => 0
  | x :: xs => x + sumNat xs

/-- 小端 base-3 打包：`Σ d_i · 3^i`。 -/
private def packBase3 : List Nat → Nat
  | [] => 0
  | d :: ds => d % 3 + 3 * packBase3 ds

/-! ## Hamming 与扩展 Hamming -/

/-- q=3 Hamming 码长度 `(3^r - 1) / 2`。 -/
private def hammingN (r : Nat) : Nat := (3 ^ r - 1) / 2

/-- q=3 Hamming 码消息长度 `n - r`。 -/
private def hammingK (r : Nat) : Nat := hammingN r - r

/-- `HammingCode::new` 的接受域：仅 `r ∈ {3,4}`。 -/
def hammingNew (r : Nat) : Option Nat :=
  if 3 ≤ r ∧ r ≤ 4 then some r else none

/-- 一次 Hamming 译码判定。 -/
inductive HammingDecode where
  | clean
  | corrected (position magnitude : Nat)
  deriving DecidableEq, Repr

/-- Hamming 码的算法模型；`syndrome`/`table`/`parity` 对应构造后的字段。 -/
structure HammingCode where
  r : Nat
  n : Nat
  k : Nat
  syndrome : List Tri → Nat
  table : Nat → Option (Nat × Nat)
  parity : List Tri → List Tri

/-- 系统编码：消息原样在前，后接 `parity` 校验块。 -/
def HammingCode.encode (c : HammingCode) (msg : List Tri) : List Tri :=
  msg ++ c.parity msg

/-- 单错零字伴随式索引（表的查询键）。 -/
def HammingCode.singleIndex (c : HammingCode) (pos mag : Nat) : Nat :=
  c.syndrome (addErrorAt (List.replicate c.n .zero) pos (gfFromDigit mag))

/-- 译码：查伴随式表，`some (pos, mag)` 时在副本上减错。 -/
def HammingCode.decode (c : HammingCode) (word : List Tri) :
    HammingDecode × List Tri :=
  match c.table (c.syndrome word) with
  | none => (.clean, word)
  | some (pos, mag) => (.corrected pos mag, subAt word pos (gfFromDigit mag))

/-- Hamming 构造/伴随式表必须满足的接口契约（具体列构造由 Rust 锚点验证）。 -/
structure ValidHamming (c : HammingCode) : Prop where
  r_range : c.r = 3 ∨ c.r = 4
  n_eq : c.n = hammingN c.r
  k_eq : c.k = hammingK c.r
  encode_prefix : ∀ msg, msg.length = c.k → takeN c.k (c.encode msg) = msg
  encode_len : ∀ msg, msg.length = c.k → (c.encode msg).length = c.n
  syndrome_encode : ∀ msg, msg.length = c.k → c.syndrome (c.encode msg) = 0
  syndrome_bound : ∀ w, c.syndrome w < 3 ^ c.r
  table_zero : c.table 0 = none
  table_nonzero : ∀ idx, idx ≠ 0 → idx < 3 ^ c.r →
    ∃ p, c.table idx = some p
  syndrome_single : ∀ msg pos mag, msg.length = c.k → pos < c.n →
    (mag = 1 ∨ mag = 2) →
    c.syndrome (addErrorAt (c.encode msg) pos (gfFromDigit mag)) =
      c.singleIndex pos mag
  table_single : ∀ pos mag, pos < c.n → (mag = 1 ∨ mag = 2) →
    c.table (c.singleIndex pos mag) = some (pos, mag)
  syndrome_double : ∀ msg p q a b, msg.length = c.k → p < c.n → q < c.n →
    p ≠ q → (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    c.syndrome (addErrorAt (addErrorAt (c.encode msg) p (gfFromDigit a))
      q (gfFromDigit b)) ≠ 0

/-- Hamming 对外 refinement 契约：清码、单错纠正、双错不判干净。 -/
structure HammingContract (c : HammingCode) : Prop where
  clean_roundtrip : ∀ msg, msg.length = c.k →
    c.decode (c.encode msg) = (.clean, c.encode msg)
  single_correct : ∀ msg pos mag, msg.length = c.k → pos < c.n →
    (mag = 1 ∨ mag = 2) →
    c.decode (addErrorAt (c.encode msg) pos (gfFromDigit mag)) =
      (.corrected pos mag, c.encode msg)
  double_not_clean : ∀ msg p q a b, msg.length = c.k → p < c.n → q < c.n →
    p ≠ q → (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    (c.decode (addErrorAt (addErrorAt (c.encode msg) p (gfFromDigit a))
      q (gfFromDigit b))).1 ≠ .clean

/-- 扩展 Hamming 译码判定。 -/
inductive ExtendedDecode where
  | clean
  | corrected (position magnitude : Nat)
  | suspect
  deriving DecidableEq, Repr

/-- 扩展 Hamming（`n+1` 块长，整体校验位）。 -/
structure ExtendedCode where
  inner : HammingCode

/-- 扩展块长。 -/
def ExtendedCode.n (e : ExtendedCode) : Nat := e.inner.n + 1

/-- 系统扩展编码：内码 + `-(Σ 内码字)`。 -/
def ExtendedCode.encode (e : ExtendedCode) (msg : List Tri) : List Tri :=
  let c := e.inner.encode msg
  c ++ [gfNeg (sumWord c)]

/-- SECDED 译码分支模型。 -/
def ExtendedCode.decode (e : ExtendedCode) (word : List Tri) :
    ExtendedDecode × List Tri :=
  let innerWord := takeN e.inner.n word
  let s := gfDigit (sumWord word)
  match e.inner.table (e.inner.syndrome innerWord) with
  | none =>
      if s = 0 then (.clean, word)
      else (.corrected e.inner.n s, subAt word e.inner.n (gfFromDigit s))
  | some (pos, mag) =>
      if s = mag then (.corrected pos mag, subAt word pos (gfFromDigit mag))
      else (.suspect, word)

/-- 扩展 Hamming 对外契约。 -/
structure ExtendedContract (e : ExtendedCode) : Prop where
  encoded_sum_zero : ∀ msg, msg.length = e.inner.k →
    gfDigit (sumWord (e.encode msg)) = 0
  clean_roundtrip : ∀ msg, msg.length = e.inner.k →
    e.decode (e.encode msg) = (.clean, e.encode msg)
  single_inner : ∀ msg pos mag, msg.length = e.inner.k → pos < e.inner.n →
    (mag = 1 ∨ mag = 2) →
    e.decode (addErrorAt (e.encode msg) pos (gfFromDigit mag)) =
      (.corrected pos mag, e.encode msg)
  single_parity : ∀ msg mag, msg.length = e.inner.k → (mag = 1 ∨ mag = 2) →
    e.decode (addErrorAt (e.encode msg) e.inner.n (gfFromDigit mag)) =
      (.corrected e.inner.n mag, e.encode msg)
  double_not_clean : ∀ msg p q a b, msg.length = e.inner.k →
    p < e.n → q < e.n → p ≠ q → (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    (e.decode (addErrorAt (addErrorAt (e.encode msg) p (gfFromDigit a))
      q (gfFromDigit b))).1 ≠ .clean

/-- `gf3.rs` 的顶层 refinement 契约。 -/
structure Gf3Refines : Prop where
  digit_fromDigit : ∀ d, gfDigit (gfFromDigit d) = d % 3
  fromDigit_digit : ∀ t, gfFromDigit (gfDigit t) = t
  neg_neg : ∀ t, gfNeg (gfNeg t) = t
  add_digit : ∀ a b, gfDigit (gfAdd a b) = (gfDigit a + gfDigit b) % 3
  sub_digit : ∀ a b, gfDigit (gfSub a b) = (gfDigit a + 3 - gfDigit b) % 3
  mul_digit : ∀ a b, gfDigit (gfMul a b) = gfDigit a * gfDigit b % 3
  sub_add_cancel : ∀ a d, gfSub (gfAdd a d) d = a
  add_comm : ∀ a b, gfAdd a b = gfAdd b a
  dot_digit : ∀ xs ys, gfDigit (dotMod3 xs ys) = dotResidue xs ys % 3
  hamming_new_3 : hammingNew 3 = some 3
  hamming_new_4 : hammingNew 4 = some 4
  hamming_new_rejects : hammingNew 2 = none ∧ hammingNew 5 = none
  hamming_r3_shape : hammingN 3 = 13 ∧ hammingK 3 = 10
  hamming_r4_shape : hammingN 4 = 40 ∧ hammingK 4 = 36
  hamming_contract : ∀ c, ValidHamming c → HammingContract c
  extended_contract : ∀ e, ValidHamming e.inner → ExtendedContract e

/-! ## 三元 Golay `[11,6,5]` -/

namespace Golay

/-- 码字长度。 -/
def N : Nat := 11
/-- 消息长度。 -/
def K : Nat := 6
/-- 伴随式数量 `3^5`。 -/
def SYNDROMES : Nat := 243

/-- 生成矩阵系统形右块 `B`（6×5，标准位）。 -/
private def B : List (List Nat) :=
  [ [2, 2, 1, 2, 0]
  , [0, 2, 2, 1, 2]
  , [2, 2, 0, 1, 1]
  , [1, 0, 1, 1, 1]
  , [1, 2, 2, 2, 1]
  , [1, 2, 1, 0, 2] ]

/-- 第 `j` 个校验位 = `Σ_i msg_i · B[i][j]`（GF(3)）。 -/
private def parityAt (msg : List Tri) (j : Nat) : Tri :=
  (List.range K).foldl (fun acc i =>
    gfAdd acc (gfMul (listGetD .zero msg i)
      (gfFromDigit (listGetD 2 (listGetD [] B i) j)))) .zero

/-- 5 个校验位。 -/
private def parityList (msg : List Tri) : List Tri :=
  (List.range 5).map (parityAt msg)

/-- 系统编码：`c = (m, m·B)`。 -/
def encode (msg : List Tri) : List Tri := msg ++ parityList msg

/-- 校验矩阵第 `t` 行：`[-Bᵀ | I₅]`。 -/
private def hRow (t : Nat) : List Tri :=
  (List.range N).map fun pos =>
    if pos < K then gfNeg (gfFromDigit (listGetD 2 (listGetD [] B pos) t))
    else if pos = K + t then .pos
    else .zero

/-- 5 位 base-3 伴随式向量。 -/
private def syndromeVec (word : List Tri) : List Nat :=
  (List.range 5).map fun t => gfDigit (dotMod3 word (hRow t))

/-- 打包伴随式索引。 -/
def syndrome (word : List Tri) : Nat := packBase3 (syndromeVec word)

/-- 伴随式 leader。 -/
inductive Leader where
  | none
  | one (pos mag : Nat)
  | two (p a q b : Nat)
  deriving DecidableEq, Repr

/-- Golay 译码判定。 -/
inductive Decode where
  | clean
  | corrected1 (position magnitude : Nat)
  | corrected2 (p a q b : Nat)
  deriving DecidableEq, Repr

/-- Golay 表模型。 -/
structure Code where
  table : Nat → Leader

/-- 单错零字伴随式。 -/
private def singleSyn (pos mag : Nat) : Nat :=
  syndrome (addErrorAt (List.replicate N .zero) pos (gfFromDigit mag))

/-- 双错零字伴随式（`p < q`）。 -/
private def doubleSyn (p a q b : Nat) : Nat :=
  syndrome (addErrorAt (addErrorAt (List.replicate N .zero) p (gfFromDigit a))
    q (gfFromDigit b))

/-- 查表译码：`one` 减一错，`two` 顺序减两错。 -/
def Code.decode (code : Code) (word : List Tri) : Decode × List Tri :=
  match code.table (syndrome word) with
  | .none => (.clean, word)
  | .one pos mag => (.corrected1 pos mag, subAt word pos (gfFromDigit mag))
  | .two p a q b =>
      (.corrected2 p a q b,
       subAt (subAt word p (gfFromDigit a)) q (gfFromDigit b))

/-- Golay 构造/完美码表的接口契约。 -/
structure ValidCode (code : Code) : Prop where
  encode_prefix : ∀ msg, msg.length = K → takeN K (encode msg) = msg
  encode_len : ∀ msg, msg.length = K → (encode msg).length = N
  syndrome_bound : ∀ w, syndrome w < SYNDROMES
  syndrome_encode : ∀ msg, msg.length = K → syndrome (encode msg) = 0
  table_zero : code.table 0 = .none
  table_coverage : ∀ idx, idx < SYNDROMES → idx ≠ 0 →
    (∃ pos mag, code.table idx = .one pos mag) ∨
    (∃ p a q b, code.table idx = .two p a q b)
  syndrome_single : ∀ msg pos mag, msg.length = K → pos < N →
    (mag = 1 ∨ mag = 2) →
    syndrome (addErrorAt (encode msg) pos (gfFromDigit mag)) =
      singleSyn pos mag
  table_single : ∀ pos mag, pos < N → (mag = 1 ∨ mag = 2) →
    code.table (singleSyn pos mag) = .one pos mag
  syndrome_double : ∀ msg p q a b, msg.length = K → p < N → q < N →
    p < q → (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    syndrome (addErrorAt (addErrorAt (encode msg) p (gfFromDigit a))
      q (gfFromDigit b)) = doubleSyn p a q b
  table_double : ∀ p q a b, p < N → q < N → p < q →
    (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    code.table (doubleSyn p a q b) = .two p a q b

/-- Golay 对外 refinement 契约。 -/
structure Contract (code : Code) : Prop where
  coverage : ∀ idx, idx < SYNDROMES → idx ≠ 0 →
    (∃ pos mag, code.table idx = .one pos mag) ∨
    (∃ p a q b, code.table idx = .two p a q b)
  clean_roundtrip : ∀ msg, msg.length = K →
    code.decode (encode msg) = (.clean, encode msg)
  single_correct : ∀ msg pos mag, msg.length = K → pos < N →
    (mag = 1 ∨ mag = 2) →
    code.decode (addErrorAt (encode msg) pos (gfFromDigit mag)) =
      (.corrected1 pos mag, encode msg)
  double_correct : ∀ msg p q a b, msg.length = K → p < N → q < N → p < q →
    (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    code.decode (addErrorAt (addErrorAt (encode msg) p (gfFromDigit a))
      q (gfFromDigit b)) =
      (.corrected2 p a q b, encode msg)

end Golay

/-! ## 双平面打包 ECC（golay_syn / ecc_packed） -/

namespace EccPacked

/-- `w` 位双平面：每 bit 是 `(one, two)`，合法时互不同时为真。 -/
abbrev Plane (w : Nat) := Fin w → Bool × Bool

/-- 单 bit 的 GF(3) 数字权重 `one + 2 * two`。 -/
def bitDigit (b : Bool × Bool) : Nat :=
  (if b.1 then 1 else 0) + 2 * (if b.2 then 1 else 0)

/-- 自然下标读取平面 bit；越界返回 `(false,false)`。 -/
private def planeBit (p : Plane w) (i : Nat) : Bool × Bool :=
  if h : i < w then p ⟨i, h⟩ else (false, false)

/-- 单点数字读取（`Fin` 下标）。 -/
def bitAt (p : Plane w) (i : Fin w) : Nat := bitDigit (p i)

/-- 单点数字读取（自然数下标）。 -/
private def bitAtNat (p : Plane w) (i : Nat) : Nat := bitDigit (planeBit p i)

/-- 合法平面：每 bit 不会同时落在两个位平面上。 -/
def Plane.valid (p : Plane w) : Prop :=
  ∀ i, ¬((p i).1 = true ∧ (p i).2 = true)

/-- `add_planes` 的单 bit 布尔公式（逐位 GF(3) 加法）。 -/
def addBit (a1 a2 b1 b2 : Bool) : Bool × Bool :=
  let na1 := !a1
  let na2 := !a2
  let nb1 := !b1
  let nb2 := !b2
  ((na1 && na2 && b1) || (a1 && nb1 && nb2) || (a2 && b2),
   (na1 && na2 && b2) || (a2 && nb1 && nb2) || (a1 && b1))

/-- 5 路/通用平面逐位加法。 -/
def Plane.add (p q : Plane w) : Plane w :=
  fun i => addBit (p i).1 (p i).2 (q i).1 (q i).2

/-- 单 bit 减 `mag`：`(d + 3 - mag) % 3`。 -/
def subBit (b : Bool × Bool) (mag : Nat) : Bool × Bool :=
  let next := (bitDigit b + 3 - mag) % 3
  (next == 1, next == 2)

/-- 平面在 `i` 位置减 `mag`。 -/
def Plane.subAt (p : Plane w) (i : Fin w) (mag : Nat) : Plane w :=
  fun j => if j = i then subBit (p i) mag else p j

/-- 用自然位置减错；越界不动（对应 Rust 的 `if pos < K`）。 -/
def Plane.subAtNat (p : Plane w) (pos mag : Nat) : Plane w :=
  if h : pos < w then p.subAt ⟨pos, h⟩ mag else p

/-- 平面逐位数字和（不取模）。 -/
def Plane.digitSum (p : Plane w) : Nat :=
  sumNat ((List.range w).map fun i => bitAtNat p i)

/-- 平面逐位数字和 mod 3。 -/
def Plane.sumMod3 (p : Plane w) : Nat := p.digitSum % 3

/-- base-3 chunk 索引：`Σ digit(p_i)·3^i`（对应 W6/W5 查表下标）。 -/
def Plane.chunkIndex (p : Plane w) : Nat :=
  sumNat ((List.range w).map fun i => bitAtNat p i * 3 ^ i)

/-- 取前 6 位（消息平面切片）。 -/
private def low6 (p : Plane 11) : Plane 6 :=
  fun i => p ⟨i.val, Nat.lt_of_lt_of_le i.isLt (Nat.le_add_right 6 5)⟩

/-- 取高 5 位（校验平面切片）。 -/
private def high5 (p : Plane 11) : Plane 5 :=
  fun i => p ⟨i.val + 6, Nat.add_lt_add_right i.isLt 6⟩

/-- 6+5 分块伴随式表。 -/
structure SynTables where
  lo : Nat → Plane 5
  hi : Nat → Plane 5
  pack : Plane 5 → Nat

/-- 直接从 11-bit 双平面算 Golay 伴随式索引：查两张表、做 5 路加法、打包。 -/
def golaySyndrome (syn : SynTables) (p : Plane 11) : Nat :=
  let lo := syn.lo ((low6 p).chunkIndex)
  let hi := syn.hi ((high5 p).chunkIndex)
  syn.pack (lo.add hi)

/-- Golay 双平面译码器。 -/
structure GolayPacked where
  syn : SynTables
  table : Nat → Golay.Leader

/-- 双平面 Golay 译码：返回判定与低 6 位消息平面。 -/
def GolayPacked.decodePlanes (g : GolayPacked) (p : Plane 11) :
    Golay.Decode × Plane 6 :=
  let msg := low6 p
  match g.table (golaySyndrome g.syn p) with
  | .none => (.clean, msg)
  | .one pos mag => (.corrected1 pos mag, msg.subAtNat pos mag)
  | .two p0 a q b =>
      (.corrected2 p0 a q b, (msg.subAtNat p0 a).subAtNat q b)

/-- 双平面 Golay 的 refinement 契约：判定分支与消息平面修正一致。 -/
structure GolayPackedContract (g : GolayPacked) : Prop where
  syndrome_slot_lo : ∀ (p : Plane 11), (golaySyndrome g.syn p) = g.syn.pack
    ((g.syn.lo ((low6 p).chunkIndex)).add
      (g.syn.hi ((high5 p).chunkIndex)))
  clean_preserves_message : ∀ (p : Plane 11),
    g.table (golaySyndrome g.syn p) = .none →
    (g.decodePlanes p).2 = low6 p
  one_corrects_in_range : ∀ (p : Plane 11) pos mag,
    g.table (golaySyndrome g.syn p) = .one pos mag →
    (g.decodePlanes p).2 = (low6 p).subAtNat pos mag
  two_corrects_in_range : ∀ (p : Plane 11) p0 a q b,
    g.table (golaySyndrome g.syn p) = .two p0 a q b →
    (g.decodePlanes p).2 =
      ((low6 p).subAtNat p0 a).subAtNat q b

/-- PackedHamming 逐行双平面表模型。 -/
structure PackedHammingModel where
  n_inner : Nat
  k : Nat
  r : Nat
  k_le_n : k ≤ n_inner + 1
  rowOne : Nat → Plane (n_inner + 1)
  rowTwo : Nat → Plane (n_inner + 1)
  table : Nat → Option (Nat × Nat)

/-- 单行伴随式数字：`(popcount(one) + 2*popcount(two)) % 3`，
模型化为逐位乘积数字和 mod 3。 -/
private def rowSyndromeDigit (p wp wn : Plane w) : Nat :=
  (sumNat ((List.range w).map fun i =>
    let pi := planeBit p i
    let wpi := planeBit wp i
    let wni := planeBit wn i
    (if (pi.1 && wpi.1) || (pi.2 && wni.2) then 1 else 0) +
    2 * (if (pi.1 && wni.2) || (pi.2 && wpi.1) then 1 else 0))) % 3

/-- 逐行打包伴随式索引 `Σ digit_t · 3^t`。 -/
private def hammingSyndrome (m : PackedHammingModel) (p : Plane (m.n_inner + 1)) : Nat :=
  sumNat ((List.range m.r).map fun t =>
    rowSyndromeDigit p (m.rowOne t) (m.rowTwo t) * 3 ^ t)

/-- 全字数字和 mod 3（对应 `o.count_ones() + 2*t.count_ones() mod 3`）。 -/
private def extendedSum (m : PackedHammingModel) (p : Plane (m.n_inner + 1)) : Nat :=
  p.sumMod3

/-- 双平面扩展 Hamming 译码器。 -/
structure PackedHamming where
  inner : PackedHammingModel

/-- 双平面 SECDED 分支模型：低 `k` 位消息修正，返回判定与消息平面。 -/
def PackedHamming.decodePlanes (h : PackedHamming)
    (p : Plane (h.inner.n_inner + 1)) : ExtendedDecode × Plane h.inner.k :=
  let msg : Plane h.inner.k := fun i => p ⟨i.val,
    Nat.lt_of_lt_of_le i.isLt h.inner.k_le_n⟩
  let idx := hammingSyndrome h.inner p
  let s := extendedSum h.inner p
  match h.inner.table idx with
  | none =>
      if s = 0 then (.clean, msg)
      else (.corrected h.inner.n_inner s, msg)
  | some (pos, mag) =>
      if s = mag then (.corrected pos mag, msg.subAtNat pos mag)
      else (.suspect, msg)

/-- PackedHamming 对外 refinement 契约。 -/
structure PackedHammingContract (h : PackedHamming) : Prop where
  clean_when_table_zero_and_sum_zero : ∀ (p : Plane (h.inner.n_inner + 1)),
    h.inner.table (hammingSyndrome h.inner p) = none →
    extendedSum h.inner p = 0 →
    (h.decodePlanes p).1 = .clean
  corrected_parity_when_table_zero_and_sum_nonzero : ∀ (p : Plane (h.inner.n_inner + 1)) s,
    h.inner.table (hammingSyndrome h.inner p) = none →
    extendedSum h.inner p = s → s ≠ 0 →
    (h.decodePlanes p).1 = .corrected h.inner.n_inner s
  corrected_inner_when_sum_matches : ∀ (p : Plane (h.inner.n_inner + 1)) pos mag,
    h.inner.table (hammingSyndrome h.inner p) = some (pos, mag) →
    extendedSum h.inner p = mag →
    (h.decodePlanes p).1 = .corrected pos mag
  suspect_when_table_some_and_sum_mismatch : ∀ (p : Plane (h.inner.n_inner + 1)) pos mag,
    h.inner.table (hammingSyndrome h.inner p) = some (pos, mag) →
    extendedSum h.inner p ≠ mag →
    (h.decodePlanes p).1 = .suspect
  clean_preserves_message : ∀ (p : Plane (h.inner.n_inner + 1)),
    h.inner.table (hammingSyndrome h.inner p) = none →
    (h.decodePlanes p).2 = fun i => p ⟨i.val, Nat.lt_of_lt_of_le i.isLt h.inner.k_le_n⟩
  corrected_message_subtracts_in_range : ∀ (p : Plane (h.inner.n_inner + 1)) pos mag,
    h.inner.table (hammingSyndrome h.inner p) = some (pos, mag) →
    extendedSum h.inner p = mag →
    (h.decodePlanes p).2 =
      Plane.subAtNat (fun i : Fin h.inner.k =>
        p ⟨i.val, Nat.lt_of_lt_of_le i.isLt h.inner.k_le_n⟩) pos mag

/-- `gf3.rs` / `golay.rs` / `golay_syn.rs` / `ecc_packed.rs` 的顶层契约。 -/
structure EccPackedRefines : Prop where
  addBit_digit : ∀ a1 a2 b1 b2, ¬(a1 = true ∧ a2 = true) →
    ¬(b1 = true ∧ b2 = true) →
    bitDigit (addBit a1 a2 b1 b2) =
      (bitDigit (a1, a2) + bitDigit (b1, b2)) % 3
  subBit_digit : ∀ b mag, (mag = 1 ∨ mag = 2) →
    bitDigit (subBit b mag) = (bitDigit b + 3 - mag) % 3
  subBit_valid : ∀ b mag, ¬(b.1 = true ∧ b.2 = true) → (mag = 1 ∨ mag = 2) →
    ¬((subBit b mag).1 = true ∧ (subBit b mag).2 = true)
  plane_add_valid : ∀ (w : Nat) (p q : Plane w),
    Plane.valid p → Plane.valid q → Plane.valid (Plane.add p q)
  plane_add_digit : ∀ (w : Nat) (p q : Plane w) (i : Fin w),
    Plane.valid p → Plane.valid q →
    bitAt (Plane.add p q) i = (bitAt p i + bitAt q i) % 3
  plane_subAt_valid : ∀ (w : Nat) (p : Plane w) (i : Fin w) mag,
    Plane.valid p → (mag = 1 ∨ mag = 2) → Plane.valid (Plane.subAt p i mag)
  plane_subAt_digit_self : ∀ (w : Nat) (p : Plane w) (i : Fin w) mag,
    (mag = 1 ∨ mag = 2) →
    bitAt (Plane.subAt p i mag) i = (bitAt p i + 3 - mag) % 3
  plane_subAt_digit_other : ∀ (w : Nat) (p : Plane w) (i j : Fin w) mag,
    j ≠ i → bitAt (Plane.subAt p i mag) j = bitAt p j
  golay_contract : ∀ g, GolayPackedContract g
  hamming_contract : ∀ h, PackedHammingContract h

end EccPacked

/-- 本批三模块共同的顶层 refinement 契约。 -/
structure BlockCodesRefines : Prop where
  gf3 : Gf3Refines
  golay : ∀ code, Golay.ValidCode code → Golay.Contract code
  ecc : EccPacked.EccPackedRefines

end BlockCodesSpec
end TritFormal
