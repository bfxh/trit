/-
trit-formal / EvalEntryRefines.lean

**`trit-eval::eval` / `eval_within` / `Assignment` 的隔离 refinement 契约**
（对应 `crates/trit-eval/src/eval.rs` 的标量入口与
`crates/trit-core/src/ast.rs` 的赋值查找/覆盖）。

证明三件事：
- `setEntry_refines`：赋值写入满足同键覆盖、异键 frame；
- `evalNamed_toIndexed`：只要命名表达式的所有变量都能在变量名表中找到，
  命名求值与既有下标规格 `EvalSpec.evalScalar` 在同一赋值列表上一致，
  从而把标量入口接到既有 `eval_bitwise` 的 refinement 链上；
- `evalWithin_refines`：预算通过时返回 `evalNamed`，拒绝时返回错误。
`evalEntry_refines` 把三者和 `eval` 的契约合并为一个总定理。
-/
import TritFormal.Spec.EvalEntrySpec

namespace TritFormal
namespace EvalEntryRefines

open IrCert IrSemantics EvalSpec
open EvalEntrySpec

/-- 赋值写入：同键覆盖。 -/
theorem lookup_set_same (env : Env) (name : String) (value : Ternary) :
    lookup (setEntry env name value) name = value := by
  induction env with
  | nil => simp [setEntry, lookup]
  | cons pair rest ih =>
      rcases pair with ⟨n, v⟩
      by_cases h : n = name
      · simp [setEntry, lookup, h]
      · simp [setEntry, lookup, h, ih]

/-- 赋值写入：异键 frame。 -/
theorem lookup_set_other (env : Env) (name : String) (value : Ternary)
    (other : String) (hother : other ≠ name) :
    lookup (setEntry env name value) other = lookup env other := by
  induction env with
  | nil =>
      have hno : name ≠ other := fun heq => hother heq.symm
      simp [setEntry, lookup, hno]
  | cons pair rest ih =>
      rcases pair with ⟨n, v⟩
      by_cases h : n = name
      · have hno : n ≠ other := by
          intro hn
          exact hother (hn.symm.trans h)
        have hno' : name ≠ other := fun heq => hno (h.trans heq)
        simp [setEntry, lookup, h, hno']
      · by_cases hnother : n = other
        · subst other
          simp [setEntry, lookup, h]
        · simp [setEntry, lookup, h, hnother, ih]

/-- `Assignment::set` / `get` refinement。 -/
theorem setEntry_refines (env : Env) (name : String) (value : Ternary) :
    SetEntryRefines env name value :=
  ⟨lookup_set_same env name value,
   fun other hother => lookup_set_other env name value other hother⟩

/-- `eval` 的隔离 refinement。 -/
theorem eval_refines (alg : Alg) (env : Env) (e : AExpr) :
    EvalRefines alg env e (evalNamed alg env e) :=
  ⟨rfl⟩

/-- 名字查找命中时，下标表读出就是对应名字的值。 -/
theorem indexOf?_get? {names : List String} {name : String} {k : Nat}
    (h : indexOf? names name = some k) :
    names[k]? = some name := by
  induction names generalizing k with
  | nil => simp [indexOf?] at h
  | cons n rest ih =>
      by_cases hn : n = name
      · simp only [indexOf?, hn, ↓reduceIte, Option.some.injEq] at h
        subst h
        simp [hn]
      · simp only [indexOf?, hn, ite_false] at h
        cases hi : indexOf? rest name with
        | none =>
            simp [hi] at h
        | some j =>
            have hk : j + 1 = k := by simpa [hi] using h
            subst k
            simp only [List.getElem?_cons_succ]
            exact ih hi

/-- 变量名列表映射到赋值列表后，对应下标的 `nth?` 读回该名字的值。 -/
theorem nth?_map_lookup_eq {names : List String} {name : String} {k : Nat}
    (h : names[k]? = some name) (env : Env) :
    (nth? (names.map (fun n => lookup env n)) k).getD .Unknown =
      lookup env name := by
  induction names generalizing k with
  | nil => simp at h
  | cons n rest ih =>
      cases k with
      | zero =>
          simp only [List.getElem?_cons_zero, Option.some.injEq] at h
          subst h
          simp [nth?]
      | succ j =>
          simp only [List.getElem?_cons_succ] at h
          simpa [nth?] using ih h

/-- 翻译成功的命名表达式与下标标量规格同值。 -/
theorem evalNamed_toIndexed (alg : Alg) (names : List String) (env : Env)
    (e : AExpr) (ie : Expr) (ht : toIndexed names e = some ie) :
    evalScalar alg (names.map (fun n => lookup env n)) ie =
      evalNamed alg env e := by
  induction e generalizing ie with
  | const v =>
      simp only [toIndexed, Option.some.injEq] at ht
      subst ie
      rfl
  | var name =>
      unfold toIndexed at ht
      cases hi : indexOf? names name with
      | none =>
          simp [hi] at ht
      | some k =>
          simp only [hi, Option.map_some, Option.some.injEq] at ht
          subst ie
          simp only [evalScalar, evalNamed]
          exact nth?_map_lookup_eq (indexOf?_get? hi) env
  | not a ih =>
      unfold toIndexed at ht
      cases ha : toIndexed names a with
      | none =>
          simp [ha] at ht
      | some x =>
          simp only [ha, Option.some.injEq] at ht
          subst ie
          simp only [evalScalar, evalNamed]
          rw [ih x ha]
  | bin op a b iha ihb =>
      unfold toIndexed at ht
      cases ha : toIndexed names a with
      | none =>
          simp [ha] at ht
      | some x =>
          cases hb : toIndexed names b with
          | none =>
              simp [ha, hb] at ht
          | some y =>
              simp only [ha, hb, Option.some.injEq] at ht
              subst ie
              simp only [evalScalar, evalNamed]
              rw [iha x ha, ihb y hb]

/-- 命名标量求值与既有下标标量规格一致（翻译方向对称写法）。 -/
theorem evalNamed_agrees_with_scalar (alg : Alg) (names : List String)
    (env : Env) (e : AExpr) (ie : Expr) (ht : toIndexed names e = some ie) :
    evalNamed alg env e =
      evalScalar alg (names.map (fun n => lookup env n)) ie :=
  (evalNamed_toIndexed alg names env e ie ht).symm

/-- `eval_within` refinement：预算通过则成功且值等于 `eval`，否则返回错误。 -/
theorem evalWithin_refines (alg : Alg) (env : Env) (limits : Limits)
    (e : AExpr) :
    EvalWithinRefines alg env limits e (evalWithinModel alg env limits e) := by
  by_cases hd : depth e > limits.maxDepth
  · have hnot : ¬ Allowed limits e := by
      intro h
      have := h.1
      omega
    have hres : evalWithinModel alg env limits e = .error .depth := by
      simp [evalWithinModel, hd]
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · rintro ⟨v, hv⟩
        rw [hres] at hv
        cases hv
      · intro h
        exact absurd h hnot
    · intro v hv
      rw [hres] at hv
      cases hv
    · intro _
      exact ⟨.depth, hres⟩
  · by_cases hn : nodes e > limits.maxNodes
    · have hnot : ¬ Allowed limits e := by
        intro h
        have := h.2
        omega
      have hres : evalWithinModel alg env limits e = .error .nodes := by
        simp [evalWithinModel, hd, hn]
      refine ⟨?_, ?_, ?_⟩
      · constructor
        · rintro ⟨v, hv⟩
          rw [hres] at hv
          cases hv
        · intro h
          exact absurd h hnot
      · intro v hv
        rw [hres] at hv
        cases hv
      · intro _
        exact ⟨.nodes, hres⟩
    · have hallowed : Allowed limits e := ⟨by omega, by omega⟩
      have hres : evalWithinModel alg env limits e = .ok (evalNamed alg env e) := by
        simp [evalWithinModel, hd, hn]
      refine ⟨?_, ?_, ?_⟩
      · constructor
        · intro _
          exact hallowed
        · intro _
          exact ⟨evalNamed alg env e, hres⟩
      · intro v hv
        rw [hres] at hv
        injection hv with hv
        exact hv.symm
      · intro h
        exact absurd hallowed h

/-- **标量入口总 refinement**：`eval`、`eval_within` 与 `Assignment` 写读同时成立。 -/
theorem evalEntry_refines :
    (∀ alg env e, EvalRefines alg env e (evalNamed alg env e)) ∧
    (∀ alg env limits e,
      EvalWithinRefines alg env limits e (evalWithinModel alg env limits e)) ∧
    (∀ env name value, SetEntryRefines env name value) :=
  ⟨eval_refines, evalWithin_refines, setEntry_refines⟩

/-- 正例锚点：K3 下 `True ∧ False = False`。 -/
theorem evalEntry_positive :
    evalNamed .k3 [("a", .True), ("b", .False)]
      (.bin .and (.var "a") (.var "b")) = .False := by
  decide

/-- 反例锚点：`Unknown ∧ False` 在 K3 与 B3 下不同值。 -/
theorem evalEntry_negative :
    evalNamed .k3 [("a", .Unknown), ("b", .False)]
      (.bin .and (.var "a") (.var "b")) ≠
    evalNamed .b3 [("a", .Unknown), ("b", .False)]
      (.bin .and (.var "a") (.var "b")) := by
  decide

end EvalEntryRefines
end TritFormal

-- @proof-triple positive: evalEntry_positive
-- @proof-triple negative: evalEntry_negative
-- @proof-triple hardened: evalEntry_refines