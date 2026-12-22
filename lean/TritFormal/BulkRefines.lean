/-
trit-formal / BulkRefines.lean

**端到端 refinement 定理链**（对应 `crates/trit-core/src/bulk.rs` 的
`TriVec::and_assign` + `Algebra` 分派）：

```
HeapVec（Vec<u64> ones / Option<Vec<u64>> unknowns）
  ── toPacked ──▶ Packed（位平面语义）
  ── andAssign / andAssignBinary / andAssignK / andAssignB ──▶ Packed
  ── toPacked_get + Packed.get_and* ──▶ 标量 K3 / B3 逐位语义
```

`BulkRefines.andAssign_refines` 把这条链收束成 `BulkSpec.AndRefines`：
对任意等长、良构的 `HeapVec`，分派实现位于 TY 侧的出参在长度、逐位语义与良构性上
均满足隔离规格。它不是样例对拍：不枚举长度、不枚举位模式，K3/Ł3/B3 三个分支与
纯二值捷径均覆盖；`BulkSpec.andScalar` 仍能区分 K3 与 B3（见反例定理
`andScalar_k3_ne_b3`，防止规格写得过松）。

零依赖：只导入 Lean 核心库与既有 `TriPlane`/`BulkSpec` 模块。
-/
import TritFormal.Spec.BulkSpec
import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneHeapAssignKBridge
import TritFormal.TriPlaneHeapAssignB
import TritFormal.TriPlaneHeapAssignBinary

namespace TritFormal
namespace BulkRefines

open TriPlane
open TriPlane.HeapVec
open BulkSpec

/-- 纯二值输入上 `andScalar` 三个算法一致退化为 K3 合取。 -/
theorem andScalar_eq_k3_of_binary (alg : Algebra) (x y : Ternary)
    (hx : x ≠ .Unknown) (hy : y ≠ .Unknown) :
    andScalar alg x y = K3.kand x y := by
  cases alg <;> cases x <;> cases y <;> simp_all [andScalar, K3.kand, B3.band]

/-- 纯二值堆读出的元素必为已知值。 -/
theorem get_ne_unknown_of_unknowns_none (h : HeapVec) (hnone : h.unknowns = none)
    (i : Nat) : h.get i ≠ .Unknown := by
  unfold HeapVec.get
  have hu : h.unknownBit i = false := by
    unfold HeapVec.unknownBit HeapVec.optionBit
    rw [hnone]
  rw [hu]
  cases h.onesBit i <;> decide

/-- 非纯二值输入上：三个算法分支的输出位都等于隔离规格。 -/
theorem andAssign_get_nonboth (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hwa : Packed.WellFormed a.toPacked) (hwb : Packed.WellFormed b.toPacked)
    (hnboth : ¬ (a.unknowns = none ∧ b.unknowns = none))
    (i : Nat) (hi : i < a.len) :
    (andAssign a b alg hlen).get i = andScalar alg (a.get i) (b.get i) := by
  have hib : i < b.len := by simpa [hlen] using hi
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  rw [← HeapVec.toPacked_get (andAssign a b alg hlen) i
    (by simpa [HeapVec.andAssign_len] using hi)]
  cases alg with
  | Bochvar =>
      rw [andAssign_Bochvar_of_not_both a b hlen hnboth,
        HeapVec.andAssignB_toPacked a b hlen ha hb]
      rw [Packed.get_andAssignRawB a.toPacked b.toPacked hlent hwa hwb i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
      rfl
  | Kleene =>
      rw [andAssign_Kleene_of_not_both a b hlen hnboth,
        HeapVec.andAssignK_toPacked a b hlen ha hb]
      rw [Packed.get_andAssignRawK_eq_andK a.toPacked b.toPacked hlent hwa hwb i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [Packed.get_andK a.toPacked b.toPacked hlent i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
      rfl
  | Lukasiewicz =>
      rw [andAssign_Lukasiewicz_of_not_both a b hlen hnboth,
        HeapVec.andAssignK_toPacked a b hlen ha hb]
      rw [Packed.get_andAssignRawK_eq_andK a.toPacked b.toPacked hlent hwa hwb i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [Packed.get_andK a.toPacked b.toPacked hlent i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
      rfl

/-- 实现侧逐位定理：任意分派分支的输出位都等于隔离规格 `andScalar`。 -/
theorem andAssign_get (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hwa : Packed.WellFormed a.toPacked) (hwb : Packed.WellFormed b.toPacked)
    (i : Nat) (hi : i < a.len) :
    (andAssign a b alg hlen).get i = andScalar alg (a.get i) (b.get i) := by
  have hib : i < b.len := by simpa [hlen] using hi
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  cases hua : a.unknowns with
  | none =>
      cases hub : b.unknowns with
      | none =>
          rw [← HeapVec.toPacked_get (andAssign a b alg hlen) i
            (by simpa [HeapVec.andAssign_len] using hi)]
          rw [andAssign_binary a b alg hlen hua hub,
            HeapVec.andAssignBinary_toPacked a b hlen ha hb hua hub]
          rw [Packed.get_andK a.toPacked b.toPacked hlent i
            (by simpa [HeapVec.toPacked] using hi)]
          rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
          exact (andScalar_eq_k3_of_binary alg (a.get i) (b.get i)
            (get_ne_unknown_of_unknowns_none a hua i)
            (get_ne_unknown_of_unknowns_none b hub i)).symm
      | some _ =>
          exact andAssign_get_nonboth a b alg hlen ha hb hwa hwb
            (by intro h; rw [hub] at h; cases h.2) i hi
  | some _ =>
      cases hub : b.unknowns <;>
        exact andAssign_get_nonboth a b alg hlen ha hb hwa hwb
          (by intro h; rw [hua] at h; cases h.1) i hi

/-- 非纯二值输入上：分派输出同时保持 `HeapVec.WellFormed` 与 `Packed.WellFormed`。 -/
theorem andAssign_canonical_nonboth (a b : HeapVec) (alg : Algebra)
    (hlen : a.len = b.len) (ha : a.WellFormed) (hb : b.WellFormed)
    (hnboth : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    Canonical (andAssign a b alg hlen) := by
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  cases alg with
  | Bochvar =>
      rw [andAssign_Bochvar_of_not_both a b hlen hnboth]
      refine ⟨HeapVec.andAssignB_wellFormed a b hlen ha hb, ?_⟩
      rw [HeapVec.andAssignB_toPacked a b hlen ha hb]
      exact Packed.wellFormed_andAssignRawB a.toPacked b.toPacked hlent
  | Kleene =>
      rw [andAssign_Kleene_of_not_both a b hlen hnboth]
      refine ⟨HeapVec.andAssignK_wellFormed a b hlen ha hb, ?_⟩
      rw [HeapVec.andAssignK_toPacked a b hlen ha hb]
      exact Packed.wellFormed_andAssignRawK a.toPacked b.toPacked hlent
  | Lukasiewicz =>
      rw [andAssign_Lukasiewicz_of_not_both a b hlen hnboth]
      refine ⟨HeapVec.andAssignK_wellFormed a b hlen ha hb, ?_⟩
      rw [HeapVec.andAssignK_toPacked a b hlen ha hb]
      exact Packed.wellFormed_andAssignRawK a.toPacked b.toPacked hlent

/-- 实现侧良构保持：分派输出的 `HeapVec.WellFormed` 与 `Packed.WellFormed`。 -/
theorem andAssign_canonical (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    Canonical (andAssign a b alg hlen) := by
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  cases hua : a.unknowns with
  | none =>
      cases hub : b.unknowns with
      | none =>
          rw [andAssign_binary a b alg hlen hua hub]
          refine ⟨HeapVec.andAssignBinary_wellFormed a b hlen ha, ?_⟩
          rw [HeapVec.andAssignBinary_toPacked a b hlen ha hb hua hub]
          exact Packed.wellFormed_andK a.toPacked b.toPacked hlent
      | some _ =>
          exact andAssign_canonical_nonboth a b alg hlen ha hb
            (by intro h; rw [hub] at h; cases h.2)
  | some _ =>
      cases hub : b.unknowns <;>
        exact andAssign_canonical_nonboth a b alg hlen ha hb
          (by intro h; rw [hua] at h; cases h.1)

/-- **端到端 refinement 主定理**：堆布局 `and_assign` 满足隔离的标量契约。 -/
theorem andAssign_refines (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : Canonical a) (hb : Canonical b) :
    AndRefines a b (andAssign a b alg hlen) alg where
  input_len := hlen
  output_len := HeapVec.andAssign_len a b alg hlen
  pointwise := fun i hi =>
    andAssign_get a b alg hlen ha.1 hb.1 ha.2 hb.2 i hi
  canonical := andAssign_canonical a b alg hlen ha.1 hb.1

/-- 反例锚点：B3 毒值与 K3 在 `Unknown ∧ False` 上不同，说明规格与分支都不是空的。 -/
theorem andScalar_k3_ne_b3 :
    andScalar .Kleene .Unknown .False ≠ andScalar .Bochvar .Unknown .False := by
  decide

end BulkRefines
end TritFormal

-- @proof-triple positive: andScalar_eq_k3_of_binary
-- @proof-triple negative: andScalar_k3_ne_b3
-- @proof-triple hardened: andAssign_refines
