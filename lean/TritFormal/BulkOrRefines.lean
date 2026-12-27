/-
trit-formal / BulkOrRefines.lean

**`TriVec::or_assign` 的端到端 refinement 定理链**（对应
`crates/trit-core/src/bulk.rs` 的 `or_assign` + `Algebra` 分派）：

```
HeapVec（Vec<u64> ones / Option<Vec<u64>> unknowns）
  ── toPacked ──▶ Packed（位平面语义）
  ── orAssign / orAssignBinary / orAssignK / orAssignB ──▶ Packed
  ── toPacked_get + Packed.get_or* ──▶ 标量 K3 / B3 逐位语义
```

`BulkOrRefines.orAssign_refines` 把这条链收束成 `BulkOrSpec.OrRefines`：
对任意等长、良构的 `HeapVec`，分派实现位于 TY 侧的出参在长度、逐位语义与
良构性上均满足隔离规格。它不是样例对拍：不枚举长度、不枚举位模式，
K3/Ł3/B3 三个分支与纯二值捷径均覆盖；反例锚点 `orScalar_k3_ne_b3` 证明
规格仍能区分 K3 与 B3，防止规格写得过松。

零依赖：只导入 Lean 核心库与既有 `TriPlane`/`BulkOrSpec` 模块。
-/
import TritFormal.Spec.BulkOrSpec
import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneHeapAssignKBridge
import TritFormal.TriPlaneHeapAssignB
import TritFormal.TriPlaneHeapAssignBinary

namespace TritFormal
namespace BulkOrRefines

open TriPlane
open TriPlane.HeapVec
open BulkOrSpec

/-- 纯二值输入上 `orScalar` 三个算法一致退化为 K3 析取。 -/
theorem orScalar_eq_k3_of_binary (alg : Algebra) (x y : Ternary)
    (hx : x ≠ .Unknown) (hy : y ≠ .Unknown) :
    orScalar alg x y = K3.kor x y := by
  cases alg <;> cases x <;> cases y <;> simp_all [orScalar, K3.kor, B3.bor]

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
theorem orAssign_get_nonboth (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hwa : Packed.WellFormed a.toPacked) (hwb : Packed.WellFormed b.toPacked)
    (hnboth : ¬ (a.unknowns = none ∧ b.unknowns = none))
    (i : Nat) (hi : i < a.len) :
    (orAssign a b alg hlen).get i = orScalar alg (a.get i) (b.get i) := by
  have hib : i < b.len := by simpa [hlen] using hi
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  rw [← HeapVec.toPacked_get (orAssign a b alg hlen) i
    (by simpa [HeapVec.orAssign_len] using hi)]
  cases alg with
  | Bochvar =>
      rw [orAssign_Bochvar_of_not_both a b hlen hnboth,
        HeapVec.orAssignB_toPacked a b hlen ha hb]
      rw [Packed.get_orAssignRawB a.toPacked b.toPacked hlent hwa hwb i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
      rfl
  | Kleene =>
      rw [orAssign_Kleene_of_not_both a b hlen hnboth,
        HeapVec.orAssignK_toPacked a b hlen ha hb]
      rw [Packed.get_orAssignRawK_eq_orK a.toPacked b.toPacked hlent hwa hwb i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [Packed.get_orK a.toPacked b.toPacked hlent i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
      rfl
  | Lukasiewicz =>
      rw [orAssign_Lukasiewicz_of_not_both a b hlen hnboth,
        HeapVec.orAssignK_toPacked a b hlen ha hb]
      rw [Packed.get_orAssignRawK_eq_orK a.toPacked b.toPacked hlent hwa hwb i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [Packed.get_orK a.toPacked b.toPacked hlent i
        (by simpa [HeapVec.toPacked] using hi)]
      rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
      rfl

/-- 实现侧逐位定理：任意分派分支的输出位都等于隔离规格 `orScalar`。 -/
theorem orAssign_get (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed)
    (hwa : Packed.WellFormed a.toPacked) (hwb : Packed.WellFormed b.toPacked)
    (i : Nat) (hi : i < a.len) :
    (orAssign a b alg hlen).get i = orScalar alg (a.get i) (b.get i) := by
  have hib : i < b.len := by simpa [hlen] using hi
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  cases hua : a.unknowns with
  | none =>
      cases hub : b.unknowns with
      | none =>
          rw [← HeapVec.toPacked_get (orAssign a b alg hlen) i
            (by simpa [HeapVec.orAssign_len] using hi)]
          rw [orAssign_binary a b alg hlen hua hub,
            HeapVec.orAssignBinary_toPacked a b hlen ha hb hua hub]
          rw [Packed.get_orK a.toPacked b.toPacked hlent i
            (by simpa [HeapVec.toPacked] using hi)]
          rw [HeapVec.toPacked_get a i hi, HeapVec.toPacked_get b i hib]
          exact (orScalar_eq_k3_of_binary alg (a.get i) (b.get i)
            (get_ne_unknown_of_unknowns_none a hua i)
            (get_ne_unknown_of_unknowns_none b hub i)).symm
      | some _ =>
          exact orAssign_get_nonboth a b alg hlen ha hb hwa hwb
            (by intro h; rw [hub] at h; cases h.2) i hi
  | some _ =>
      cases hub : b.unknowns <;>
        exact orAssign_get_nonboth a b alg hlen ha hb hwa hwb
          (by intro h; rw [hua] at h; cases h.1) i hi

/-- 非纯二值输入上：分派输出同时保持 `HeapVec.WellFormed` 与 `Packed.WellFormed`。 -/
theorem orAssign_canonical_nonboth (a b : HeapVec) (alg : Algebra)
    (hlen : a.len = b.len) (ha : a.WellFormed) (hb : b.WellFormed)
    (hnboth : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    Canonical (orAssign a b alg hlen) := by
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  cases alg with
  | Bochvar =>
      rw [orAssign_Bochvar_of_not_both a b hlen hnboth]
      refine ⟨HeapVec.orAssignB_wellFormed a b hlen ha hb, ?_⟩
      rw [HeapVec.orAssignB_toPacked a b hlen ha hb]
      exact Packed.wellFormed_orAssignRawB a.toPacked b.toPacked hlent
  | Kleene =>
      rw [orAssign_Kleene_of_not_both a b hlen hnboth]
      refine ⟨HeapVec.orAssignK_wellFormed a b hlen ha hb, ?_⟩
      rw [HeapVec.orAssignK_toPacked a b hlen ha hb]
      exact Packed.wellFormed_orAssignRawK a.toPacked b.toPacked hlent
  | Lukasiewicz =>
      rw [orAssign_Lukasiewicz_of_not_both a b hlen hnboth]
      refine ⟨HeapVec.orAssignK_wellFormed a b hlen ha hb, ?_⟩
      rw [HeapVec.orAssignK_toPacked a b hlen ha hb]
      exact Packed.wellFormed_orAssignRawK a.toPacked b.toPacked hlent

/-- 实现侧良构保持：分派输出的 `HeapVec.WellFormed` 与 `Packed.WellFormed`。 -/
theorem orAssign_canonical (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : a.WellFormed) (hb : b.WellFormed) :
    Canonical (orAssign a b alg hlen) := by
  have hlent : a.toPacked.len = b.toPacked.len := by simpa [HeapVec.toPacked] using hlen
  cases hua : a.unknowns with
  | none =>
      cases hub : b.unknowns with
      | none =>
          rw [orAssign_binary a b alg hlen hua hub]
          refine ⟨HeapVec.orAssignBinary_wellFormed a b hlen ha, ?_⟩
          rw [HeapVec.orAssignBinary_toPacked a b hlen ha hb hua hub]
          exact Packed.wellFormed_orK a.toPacked b.toPacked hlent
      | some _ =>
          exact orAssign_canonical_nonboth a b alg hlen ha hb
            (by intro h; rw [hub] at h; cases h.2)
  | some _ =>
      cases hub : b.unknowns <;>
        exact orAssign_canonical_nonboth a b alg hlen ha hb
          (by intro h; rw [hua] at h; cases h.1)

/-- **端到端 refinement 主定理**：堆布局 `or_assign` 满足隔离的标量契约。 -/
theorem orAssign_refines (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (ha : Canonical a) (hb : Canonical b) :
    OrRefines a b (orAssign a b alg hlen) alg where
  input_len := hlen
  output_len := HeapVec.orAssign_len a b alg hlen
  pointwise := fun i hi =>
    orAssign_get a b alg hlen ha.1 hb.1 ha.2 hb.2 i hi
  canonical := orAssign_canonical a b alg hlen ha.1 hb.1

/-- 反例锚点：B3 毒值与 K3 在 `Unknown ∨ True` 上不同，说明规格与分支都不是空的。 -/
theorem orScalar_k3_ne_b3 :
    orScalar .Kleene .Unknown .True ≠ orScalar .Bochvar .Unknown .True := by
  decide

end BulkOrRefines
end TritFormal

-- @proof-triple positive: orScalar_eq_k3_of_binary
-- @proof-triple negative: orScalar_k3_ne_b3
-- @proof-triple hardened: orAssign_refines