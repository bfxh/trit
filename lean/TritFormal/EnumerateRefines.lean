/-
trit-formal / EnumerateRefines.lean

**证明层**：把 `Spec/EnumerateSpec.lean` 的 `trit-ir::enumerate` 契约
（`truth_table` / `equivalent`）证明为真实模型的自洽性质，并给出正反例锚点。

口径说明（与 Rust 源实现一致）：
- 枚举数字约定是 `0 = False`、`1 = Unknown`、`2 = True`（见
  `crates/trit-ir/src/enumerate.rs::assignment_at`），与
  `trit-eval::Assignment` 的 `0/1/2 = F/T/U` 不同；本文件的
  `decodeEnvIR` 只对应枚举器。
- `irTruthTableModel` / `irEquivalentModel` 在变量数超过
  `MAX_ENUM_VARS = 8` 时返回精确的 `TooManyVars { vars, limit }` 错误。
- `equivalent` 的反例选择是第一条不等的行，载荷为该行的枚举赋值与两侧值。
- 本模块不重证 `Ir::eval`；它把枚举层接到既有 `EvalEntrySpec.evalNamed`
  与 `IrEvalRefines` 的求值契约上，聚焦枚举顺序、预算与反例选择。
-/
import TritFormal.Spec.EnumerateSpec

namespace TritFormal
namespace EnumerateRefines

open IrCert IrSemantics EvalSpec EvalEntrySpec EvalEnumSpec EnumerateSpec

/-! ### `truth_table`：预算与逐行结果 -/

theorem irTruthTableValues_length (alg : Alg) (e : AExpr) (vars : List String) :
    (irTruthTableValues alg e vars).length = pow3 vars.length := by
  simp [irTruthTableValues]

theorem irTruthTableValues_get? (alg : Alg) (e : AExpr) (vars : List String)
    (i : Nat) (hi : i < pow3 vars.length) :
    (irTruthTableValues alg e vars)[i]? =
      some (evalNamed alg (decodeEnvIR vars i) e) := by
  simp [irTruthTableValues, List.getElem?_map, List.getElem?_range hi]

theorem irTruthTableModel_error_of_too_many (alg : Alg) (e : AExpr)
    (vars : List String) (h : maxEnumVars < vars.length) :
    irTruthTableModel alg e vars =
      .error (.tooManyVars vars.length maxEnumVars) := by
  unfold irTruthTableModel
  simp only [show vars.length > maxEnumVars from by omega, ↓reduceIte]

theorem irTruthTableModel_ok_eq (alg : Alg) (e : AExpr) (vars : List String)
    (values : List Ternary)
    (h : irTruthTableModel alg e vars = .ok values) :
    values = irTruthTableValues alg e vars := by
  unfold irTruthTableModel at h
  by_cases hlen : vars.length > maxEnumVars
  · simp only [hlen, ↓reduceIte] at h
    cases h
  · simp only [hlen, ↓reduceIte] at h
    exact (Except.ok.inj h).symm

theorem irTruthTableModel_refines (alg : Alg) (e : AExpr) (vars : List String) :
    IrTruthTableRefines alg e vars (irTruthTableModel alg e vars) := by
  constructor
  · constructor
    · rintro ⟨values, hvalues⟩
      by_cases hle : vars.length ≤ maxEnumVars
      · exact hle
      · exfalso
        have htoo : maxEnumVars < vars.length := by omega
        rw [irTruthTableModel_error_of_too_many alg e vars htoo] at hvalues
        cases hvalues
    · intro hle
      refine ⟨irTruthTableValues alg e vars, ?_⟩
      unfold irTruthTableModel
      simp only [show ¬ vars.length > maxEnumVars from by omega, ↓reduceIte]
  · intro htoo
    exact irTruthTableModel_error_of_too_many alg e vars htoo
  · intro values hvalues
    rw [irTruthTableModel_ok_eq alg e vars values hvalues]
    exact irTruthTableValues_length alg e vars
  · intro values hvalues i hi
    rw [irTruthTableModel_ok_eq alg e vars values hvalues]
    exact irTruthTableValues_get? alg e vars i hi

/-! ### `equivalent`：第一条反例扫描 -/

theorem irFirstMismatchFrom_none (alg : Alg) (before after : AExpr)
    (vars : List String) (start count : Nat)
    (h : irFirstMismatchFrom alg before after vars start count = none) :
    ∀ j, start ≤ j → j < start + count →
      evalNamed alg (decodeEnvIR vars j) before =
        evalNamed alg (decodeEnvIR vars j) after := by
  induction count generalizing start with
  | zero =>
      intro j h1 h2
      omega
  | succ c ih =>
      by_cases heq : evalNamed alg (decodeEnvIR vars start) before =
          evalNamed alg (decodeEnvIR vars start) after
      · simp only [irFirstMismatchFrom, heq, ↓reduceIte] at h
        intro j h1 h2
        by_cases hj : j = start
        · subst j
          exact heq
        · exact ih (start + 1) h j (by omega) (by omega)
      · simp only [irFirstMismatchFrom, heq, ↓reduceIte] at h
        cases h

theorem irFirstMismatchFrom_some (alg : Alg) (before after : AExpr)
    (vars : List String) (start count k : Nat)
    (h : irFirstMismatchFrom alg before after vars start count = some k) :
    start ≤ k ∧ k < start + count ∧
    evalNamed alg (decodeEnvIR vars k) before ≠
      evalNamed alg (decodeEnvIR vars k) after ∧
    ∀ j, start ≤ j → j < k →
      evalNamed alg (decodeEnvIR vars j) before =
        evalNamed alg (decodeEnvIR vars j) after := by
  induction count generalizing start with
  | zero =>
      simp [irFirstMismatchFrom] at h
  | succ c ih =>
      by_cases heq : evalNamed alg (decodeEnvIR vars start) before =
          evalNamed alg (decodeEnvIR vars start) after
      · simp only [irFirstMismatchFrom, heq, ↓reduceIte] at h
        obtain ⟨h1, h2, h3, h4⟩ := ih (start + 1) h
        refine ⟨by omega, by omega, h3, ?_⟩
        intro j hj1 hjk
        by_cases hje : j = start
        · subst j
          exact heq
        · exact h4 j (by omega) hjk
      · simp only [irFirstMismatchFrom, heq, ↓reduceIte] at h
        have hk : k = start := by
          injection h with hk
          exact hk.symm
        subst k
        exact ⟨by omega, by omega, heq, by intro j h1 h2; omega⟩

theorem irFirstMismatch_none (alg : Alg) (before after : AExpr)
    (vars : List String) (h : irFirstMismatch alg before after vars = none) :
    AllAgreeIR alg before after vars := by
  intro i hi
  exact irFirstMismatchFrom_none alg before after vars 0 (pow3 vars.length) h i
    (by omega) (by omega)

theorem irFirstMismatch_some (alg : Alg) (before after : AExpr)
    (vars : List String) (k : Nat)
    (h : irFirstMismatch alg before after vars = some k) :
    IsFirstMismatchIR alg before after vars k := by
  unfold irFirstMismatch at h
  obtain ⟨h1, h2, h3, h4⟩ :=
    irFirstMismatchFrom_some alg before after vars 0 (pow3 vars.length) k h
  exact ⟨by omega, h3, fun j hj => h4 j (by omega) hj⟩

theorem irFirstMismatch_none_of_agree (alg : Alg) (before after : AExpr)
    (vars : List String) (h : AllAgreeIR alg before after vars) :
    irFirstMismatch alg before after vars = none := by
  cases hfm : irFirstMismatch alg before after vars with
  | none => rfl
  | some k =>
      have hm := irFirstMismatch_some alg before after vars k hfm
      exact False.elim (hm.2.1 (h k hm.1))

theorem irEquivalentModel_error_of_too_many (alg : Alg) (before after : AExpr)
    (vars : List String) (h : maxEnumVars < vars.length) :
    irEquivalentModel alg before after vars =
      .error (.tooManyVars vars.length maxEnumVars) := by
  unfold irEquivalentModel
  simp only [show vars.length > maxEnumVars from by omega, ↓reduceIte]

theorem irEquivalentModel_ok_eq (alg : Alg) (before after : AExpr)
    (vars : List String) (r : Option CounterexampleModel)
    (h : irEquivalentModel alg before after vars = .ok r) :
    r = (match irFirstMismatch alg before after vars with
      | some k =>
          some { assignment := decodeEnvIR vars k
                 before := evalNamed alg (decodeEnvIR vars k) before
                 after := evalNamed alg (decodeEnvIR vars k) after }
      | none => none) := by
  unfold irEquivalentModel at h
  by_cases hlen : vars.length > maxEnumVars
  · simp only [hlen, ↓reduceIte] at h
    cases h
  · simp only [hlen, ↓reduceIte] at h
    cases hfm : irFirstMismatch alg before after vars with
    | some k =>
        simp only [hfm] at h
        exact (Except.ok.inj h).symm
    | none =>
        simp only [hfm] at h
        exact (Except.ok.inj h).symm

theorem irEquivalentModel_refines (alg : Alg) (before after : AExpr)
    (vars : List String) :
    IrEquivalentRefines alg before after vars
      (irEquivalentModel alg before after vars) := by
  constructor
  · constructor
    · rintro ⟨r, hr⟩
      by_cases hle : vars.length ≤ maxEnumVars
      · exact hle
      · exfalso
        have htoo : maxEnumVars < vars.length := by omega
        rw [irEquivalentModel_error_of_too_many alg before after vars htoo] at hr
        cases hr
    · intro hle
      unfold irEquivalentModel
      simp only [show ¬ vars.length > maxEnumVars from by omega, ↓reduceIte]
      cases irFirstMismatch alg before after vars with
      | some k =>
          exact ⟨some { assignment := decodeEnvIR vars k
                        before := evalNamed alg (decodeEnvIR vars k) before
                        after := evalNamed alg (decodeEnvIR vars k) after }, rfl⟩
      | none => exact ⟨none, rfl⟩
  · intro htoo
    exact irEquivalentModel_error_of_too_many alg before after vars htoo
  · intro hle
    constructor
    · intro hres
      unfold irEquivalentModel at hres
      simp only [show ¬ vars.length > maxEnumVars from by omega, ↓reduceIte] at hres
      cases hfm : irFirstMismatch alg before after vars with
      | some k =>
          simp only [hfm] at hres
          cases hres
      | none =>
          exact irFirstMismatch_none alg before after vars hfm
    · intro hall
      unfold irEquivalentModel
      simp only [show ¬ vars.length > maxEnumVars from by omega, ↓reduceIte,
        irFirstMismatch_none_of_agree alg before after vars hall]
  · intro ce hres
    have hshape := irEquivalentModel_ok_eq alg before after vars (some ce) hres
    cases hfm : irFirstMismatch alg before after vars with
    | none =>
        simp only [hfm] at hshape
        cases hshape
    | some k =>
        simp only [hfm] at hshape
        have hce : ce = { assignment := decodeEnvIR vars k
                          before := evalNamed alg (decodeEnvIR vars k) before
                          after := evalNamed alg (decodeEnvIR vars k) after } :=
          Option.some.inj hshape
        subst ce
        exact ⟨k, irFirstMismatch_some alg before after vars k hfm, rfl, rfl, rfl⟩
  · intro hle hnot
    unfold irEquivalentModel
    simp only [show ¬ vars.length > maxEnumVars from by omega, ↓reduceIte]
    cases hfm : irFirstMismatch alg before after vars with
    | none =>
        exact False.elim (hnot (irFirstMismatch_none alg before after vars hfm))
    | some k =>
        exact ⟨{ assignment := decodeEnvIR vars k
                 before := evalNamed alg (decodeEnvIR vars k) before
                 after := evalNamed alg (decodeEnvIR vars k) after }, rfl⟩

/-! ### 总契约与正反例锚点 -/

theorem irEnumerate_refines (alg : Alg) :
    (∀ e vars,
      (∃ values, irTruthTableModel alg e vars = .ok values) ↔
        vars.length ≤ maxEnumVars) ∧
    (∀ e vars, maxEnumVars < vars.length →
      irTruthTableModel alg e vars =
        .error (.tooManyVars vars.length maxEnumVars)) ∧
    (∀ before after vars,
      (∃ r, irEquivalentModel alg before after vars = .ok r) ↔
        vars.length ≤ maxEnumVars) ∧
    (∀ before after vars, maxEnumVars < vars.length →
      irEquivalentModel alg before after vars =
        .error (.tooManyVars vars.length maxEnumVars)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro e vars
    exact (irTruthTableModel_refines alg e vars).ok_iff_budget
  · intro e vars htoo
    exact (irTruthTableModel_refines alg e vars).error_of_too_many htoo
  · intro before after vars
    exact (irEquivalentModel_refines alg before after vars).ok_iff_budget
  · intro before after vars htoo
    exact (irEquivalentModel_refines alg before after vars).error_of_too_many htoo

/-- 正例锚点：`const 0` 在零变量枚举表上只有一行 `False`。 -/
theorem irEnumerate_positive :
    irTruthTableModel Alg.k3 (.const 0) [] =
      .ok [.False] := by
  rfl

/-- 反例锚点：9 个变量超过 `MAX_ENUM_VARS = 8`，不能返回成功。 -/
theorem irEnumerate_negative :
    ¬ ∃ values,
      irTruthTableModel Alg.k3 (.const 0)
        ["a", "b", "c", "d", "e", "f", "g", "h", "i"] = .ok values := by
  rintro ⟨values, hv⟩
  simp [irTruthTableModel, maxEnumVars] at hv

theorem irEnumerate_budget_error (alg : Alg) (e : AExpr) (vars : List String)
    (htoo : maxEnumVars < vars.length) :
    irTruthTableModel alg e vars =
      .error (.tooManyVars vars.length maxEnumVars) :=
  (irTruthTableModel_refines alg e vars).error_of_too_many htoo

end EnumerateRefines
end TritFormal

-- @proof-triple positive: irEnumerate_positive
-- @proof-triple negative: irEnumerate_negative
-- @proof-triple hardened: irEnumerate_refines
