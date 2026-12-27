/-
trit-formal / IrRoundtripRefines.lean

`trit-ir::{Ir::to_expr, enumerate::eval_matrix}` 的隔离 refinement 证明：
先证节点表展开对任意前缀编译结果的往返（`lowerAux_compileFrom`），再把它
收束到空表 `compile`；值表长度由 `List.length_map` 落到 `3^n`。
-/
import TritFormal.Spec.IrRoundtripSpec

namespace TritFormal
namespace IrRoundtripRefines

open IrCert IrSemantics EvalEnumSpec IrRoundtripSpec

theorem nth?_append_of_lt {α : Type} (pre suf : List α) (i : Nat)
    (h : i < pre.length) :
    nth? (pre ++ suf) i = nth? pre i := by
  induction pre generalizing i with
  | nil => simp at h
  | cons x xs ih =>
      cases i with
      | zero => rfl
      | succ k =>
          simp only [List.cons_append, nth?]
          exact ih k (by simpa using h)

theorem nth?_append_at_length {α : Type} (pre : List α) (x : α) (suf : List α) :
    nth? (pre ++ x :: suf) pre.length = some x := by
  induction pre with
  | nil => rfl
  | cons y ys ih =>
      simp only [List.cons_append, List.length_cons, nth?]
      exact ih

theorem nth?_append_right {α : Type} (xs ys : List α) (i : Nat) :
    nth? (xs ++ ys) (xs.length + i) = nth? ys i := by
  induction xs with
  | nil => simp [nth?]
  | cons x xs ih =>
      simp only [List.cons_append, List.length_cons]
      have h : xs.length + 1 + i = (xs.length + i) + 1 := by omega
      rw [h]
      simp only [nth?]
      exact ih

theorem nth?_eq_none_of_length_le {α : Type} (l : List α) (i : Nat)
    (h : l.length ≤ i) : nth? l i = none := by
  induction l generalizing i with
  | nil => rfl
  | cons x xs ih =>
      cases i with
      | zero => simp at h
      | succ k =>
          simp only [nth?]
          exact ih k (by simpa using h)

theorem nth?_some_lt {α : Type} (l : List α) (i : Nat) (x : α)
    (h : nth? l i = some x) : i < l.length := by
  induction l generalizing i with
  | nil => simp [nth?] at h
  | cons y ys ih =>
      cases i with
      | zero => simp
      | succ k =>
          simp only [nth?, List.length_cons] at h ⊢
          exact Nat.succ_lt_succ (ih k h)

/-- 节点中的下标引用必须落在给定上限内。 -/
def nodeBound (limit : Nat) : Node → Prop
  | .const _ => True
  | .var _ => True
  | .not a => a < limit
  | .bin _ a b => a < limit ∧ b < limit

theorem nodeBound_mono {l l' : Nat} (h : l ≤ l') (n : Node)
    (hb : nodeBound l n) : nodeBound l' n := by
  cases n with
  | const v => trivial
  | var i => trivial
  | not a => simp only [nodeBound] at hb ⊢; omega
  | bin op a b => simp only [nodeBound] at hb ⊢; omega

/-- 整张节点表的所有引用都落在自身长度以内。 -/
def Closed (nodes : List Node) : Prop :=
  ∀ (i : Nat) (n : Node), nth? nodes i = some n → nodeBound nodes.length n

/-- 一张追加在 `base` 之后的节点表，其引用都落在 `base + 自身长度` 内。 -/
def CompiledList (base : Nat) (nodes : List Node) : Prop :=
  ∀ (i : Nat) (n : Node), nth? nodes i = some n →
    nodeBound (base + nodes.length) n

theorem compiledList_mono {base base' : Nat} (nodes : List Node)
    (hbase : base ≤ base') (h : CompiledList base nodes) :
    CompiledList base' nodes := by
  intro i n hn
  have hb := h i n hn
  exact nodeBound_mono (by omega) n hb

theorem closed_append (pre suf : List Node) (hpre : Closed pre)
    (hsuf : CompiledList pre.length suf) : Closed (pre ++ suf) := by
  intro i n hn
  by_cases hi : i < pre.length
  · rw [nth?_append_of_lt pre suf i hi] at hn
    have hb := hpre i n hn
    have hle : pre.length ≤ (pre ++ suf).length := by simp
    exact nodeBound_mono hle n hb
  · have hle : pre.length ≤ i := Nat.le_of_not_gt hi
    let k := i - pre.length
    have hik : i = pre.length + k := by omega
    rw [hik, nth?_append_right] at hn
    have hb := hsuf k n hn
    simpa [CompiledList, List.length_append] using hb

theorem compileFrom_closed (e : Expr) (base : Nat) :
    CompiledList base (compileFrom base e).1 := by
  induction e generalizing base with
  | const v =>
      intro i n hn
      simp only [compileFrom] at hn ⊢
      cases i with
      | zero =>
          simp only [nth?] at hn
          injection hn with hEq
          subst hEq
          trivial
      | succ k => simp [nth?] at hn
  | var i =>
      intro j n hn
      simp only [compileFrom] at hn ⊢
      cases j with
      | zero =>
          simp only [nth?] at hn
          injection hn with hEq
          subst hEq
          trivial
      | succ k => simp [nth?] at hn
  | not a iha =>
      intro i n hn
      generalize hcomp : compileFrom base a = pair
      obtain ⟨na, ra⟩ := pair
      have hA : CompiledList base na := by
        have h := iha base
        rw [hcomp] at h
        simpa using h
      have hbound : base ≤ ra ∧ ra < base + na.length := by
        have h := compileFrom_bounds a base
        rw [hcomp] at h
        simpa using h
      simp only [compileFrom, hcomp] at hn ⊢
      have hlen : (na ++ [Node.not ra]).length = na.length + 1 := by simp
      rw [hlen]
      by_cases hi : i < na.length
      · have hsame : nth? (na ++ [Node.not ra]) i = nth? na i :=
          nth?_append_of_lt na [Node.not ra] i hi
        rw [hsame] at hn
        have hb := hA i n hn
        exact nodeBound_mono (by omega) n hb
      · have hilt : i < (na ++ [Node.not ra]).length := nth?_some_lt _ i n hn
        have hiEq : i = na.length := by
          rw [hlen] at hilt
          omega
        subst hiEq
        have hlast : nth? (na ++ [Node.not ra]) na.length = some (Node.not ra) :=
          nth?_append_at_length na (Node.not ra) []
        rw [hlast] at hn
        injection hn with hEq
        subst hEq
        simp only [nodeBound]
        omega
  | bin op a b iha ihb =>
      intro i n hn
      generalize ha : compileFrom base a = pairA
      obtain ⟨na, ra⟩ := pairA
      generalize hb : compileFrom (base + na.length) b = pairB
      obtain ⟨nb, rb⟩ := pairB
      have hA : CompiledList base na := by
        have h := iha base
        rw [ha] at h
        simpa using h
      have hB : CompiledList (base + na.length) nb := by
        have h := ihb (base + na.length)
        rw [hb] at h
        simpa using h
      have hboundA : base ≤ ra ∧ ra < base + na.length := by
        have h := compileFrom_bounds a base
        rw [ha] at h
        simpa using h
      have hboundB : base + na.length ≤ rb ∧ rb < base + na.length + nb.length := by
        have h := compileFrom_bounds b (base + na.length)
        rw [hb] at h
        simpa using h
      simp only [compileFrom, ha, hb] at hn
      rw [List.append_assoc] at hn
      simp only [compileFrom, ha, hb]
      rw [List.append_assoc]
      have hlen : (na ++ (nb ++ [Node.bin op ra rb])).length =
          na.length + nb.length + 1 := by
        simp only [List.length_append, List.length_singleton]
        omega
      rw [hlen]
      by_cases hiA : i < na.length
      · have hsame1 : nth? (na ++ (nb ++ [Node.bin op ra rb])) i = nth? na i :=
          nth?_append_of_lt na (nb ++ [Node.bin op ra rb]) i hiA
        rw [hsame1] at hn
        have hbnd := hA i n hn
        exact nodeBound_mono (by omega) n hbnd
      · by_cases hiB : i < na.length + nb.length
        · let k := i - na.length
          have hik : i = na.length + k := by omega
          have hk : k < nb.length := by omega
          have hsame2 : nth? (na ++ (nb ++ [Node.bin op ra rb])) i =
              nth? (nb ++ [Node.bin op ra rb]) k := by
            rw [hik]
            exact nth?_append_right na (nb ++ [Node.bin op ra rb]) k
          rw [hsame2] at hn
          have hsame3 : nth? (nb ++ [Node.bin op ra rb]) k = nth? nb k :=
            nth?_append_of_lt nb [Node.bin op ra rb] k hk
          rw [hsame3] at hn
          have hbnd := hB k n hn
          exact nodeBound_mono (by omega) n hbnd
        · have hilt : i < (na ++ (nb ++ [Node.bin op ra rb])).length :=
            nth?_some_lt _ i n hn
          have hiEq : i = na.length + nb.length := by
            rw [hlen] at hilt
            omega
          subst hiEq
          have hlast : nth? (na ++ (nb ++ [Node.bin op ra rb]))
              (na.length + nb.length) = some (Node.bin op ra rb) := by
            have hpre : (na ++ nb).length = na.length + nb.length := by simp
            rw [← hpre]
            have h := nth?_append_at_length (na ++ nb) (Node.bin op ra rb) []
            simpa [List.append_assoc] using h
          rw [hlast] at hn
          injection hn with hEq
          subst hEq
          simp only [nodeBound]
          exact ⟨by omega, by omega⟩

theorem lowerAux_append_of_lt (pre suf : List Node) (fuel id : Nat)
    (hclosed : Closed pre) (h : id < pre.length) :
    lowerAux (pre ++ suf) fuel id = lowerAux pre fuel id := by
  induction fuel generalizing id with
  | zero => rfl
  | succ k ih =>
      simp only [lowerAux]
      rw [nth?_append_of_lt pre suf id h]
      cases hn : nth? pre id with
      | none => rfl
      | some node =>
          have hb := hclosed id node hn
          cases node with
          | const v => rfl
          | var i => rfl
          | not a =>
              have ha : a < pre.length := by simpa [nodeBound] using hb
              dsimp only
              rw [ih a ha]
          | bin op a b =>
              have hab : a < pre.length ∧ b < pre.length := by
                simpa [nodeBound] using hb
              dsimp only
              rw [ih a hab.1, ih b hab.2]

theorem lowerAux_compileFrom (e : Expr) (pre : List Node) (fuel : Nat)
    (hclosed : Closed pre) (hfuel : treeDepth e ≤ fuel) :
    lowerAux (pre ++ (compileFrom pre.length e).1) fuel
      (compileFrom pre.length e).2 = some e := by
  induction e generalizing pre fuel with
  | const v =>
      cases fuel with
      | zero => simp [treeDepth] at hfuel
      | succ k =>
          simp only [compileFrom, lowerAux]
          rw [nth?_append_at_length pre (.const v) []]
  | var i =>
      cases fuel with
      | zero => simp [treeDepth] at hfuel
      | succ k =>
          simp only [compileFrom, lowerAux]
          rw [nth?_append_at_length pre (Node.var i) []]
  | not a ih =>
      cases fuel with
      | zero => simp [treeDepth] at hfuel
      | succ k =>
          have hA : treeDepth a ≤ k := by
            have hs : treeDepth (.not a) = treeDepth a + 1 := rfl
            omega
          generalize hcomp : compileFrom pre.length a = pair
          obtain ⟨na, ra⟩ := pair
          have hcompiledA : CompiledList pre.length na := by
            have h := compileFrom_closed a pre.length
            rw [hcomp] at h
            simpa using h
          have ihA := ih pre k hclosed hA
          rw [hcomp] at ihA
          simp only at ihA
          have hbounds := compileFrom_bounds a pre.length
          rw [hcomp] at hbounds
          simp only at hbounds
          have hclosedNew : Closed (pre ++ na) :=
            closed_append pre na hclosed hcompiledA
          have hlt : ra < (pre ++ na).length := by
            simp only [List.length_append]
            omega
          have hstep : lowerAux (pre ++ (na ++ [.not ra])) k ra =
              lowerAux (pre ++ na) k ra := by
            have h := lowerAux_append_of_lt (pre ++ na) [.not ra] k ra hclosedNew hlt
            simpa [List.append_assoc] using h
          simp only [compileFrom, hcomp, lowerAux]
          have hroot : nth? (pre ++ (na ++ [.not ra])) (pre.length + na.length) =
              some (.not ra) := by
            have hpre : (pre ++ na).length = pre.length + na.length := by simp
            rw [← hpre]
            simpa [List.append_assoc] using
              (nth?_append_at_length (pre ++ na) (.not ra) [])
          simp only [hroot, hstep]
          rw [ihA]
  | bin op a b iha ihb =>
      cases fuel with
      | zero => simp [treeDepth] at hfuel
      | succ k =>
          have hsizeA : treeDepth a ≤ k := by
            have hs : treeDepth (.bin op a b) = max (treeDepth a) (treeDepth b) + 1 := rfl
            omega
          have hsizeB : treeDepth b ≤ k := by
            have hs : treeDepth (.bin op a b) = max (treeDepth a) (treeDepth b) + 1 := rfl
            omega
          generalize ha : compileFrom pre.length a = pairA
          obtain ⟨na, ra⟩ := pairA
          generalize hb : compileFrom (pre.length + na.length) b = pairB
          obtain ⟨nb, rb⟩ := pairB
          have hcompiledA : CompiledList pre.length na := by
            have h := compileFrom_closed a pre.length
            rw [ha] at h
            simpa using h
          have hcompiledB : CompiledList (pre.length + na.length) nb := by
            have h := compileFrom_closed b (pre.length + na.length)
            rw [hb] at h
            simpa using h
          have iha' := iha pre k hclosed hsizeA
          rw [ha] at iha'
          simp only at iha'
          have hprefixB : (pre ++ na).length = pre.length + na.length := by simp
          have hclosedA : Closed (pre ++ na) :=
            closed_append pre na hclosed hcompiledA
          have ihb' := ihb (pre ++ na) k hclosedA hsizeB
          rw [hprefixB, hb] at ihb'
          simp only at ihb'
          have hboundsA := compileFrom_bounds a pre.length
          rw [ha] at hboundsA
          simp only at hboundsA
          have hboundsB := compileFrom_bounds b (pre.length + na.length)
          rw [hb] at hboundsB
          simp only at hboundsB
          have hclosedB : Closed (pre ++ na ++ nb) := by
            have hcompB : CompiledList (pre ++ na).length nb := by
              rw [hprefixB]
              exact hcompiledB
            exact closed_append (pre ++ na) nb hclosedA hcompB
          have hraLt : ra < (pre ++ na).length := by
            simp only [List.length_append]
            omega
          have hrbLt : rb < (pre ++ na ++ nb).length := by
            simp only [List.length_append]
            omega
          simp only [compileFrom, ha, hb]
          rw [List.append_assoc]
          simp only [lowerAux]
          have hroot : nth? (pre ++ (na ++ (nb ++ [Node.bin op ra rb])))
              (pre.length + na.length + nb.length) = some (.bin op ra rb) := by
            have hpre : (pre ++ na ++ nb).length = pre.length + na.length + nb.length := by
              simp only [List.length_append]
            rw [← hpre]
            have h := nth?_append_at_length (pre ++ na ++ nb) (Node.bin op ra rb) []
            simpa [List.append_assoc] using h
          have hstepA : lowerAux (pre ++ (na ++ (nb ++ [Node.bin op ra rb]))) k ra =
              lowerAux (pre ++ na) k ra := by
            have h := lowerAux_append_of_lt (pre ++ na) (nb ++ [Node.bin op ra rb]) k ra
              hclosedA hraLt
            simpa [List.append_assoc] using h
          have hstepB : lowerAux (pre ++ (na ++ (nb ++ [Node.bin op ra rb]))) k rb =
              lowerAux (pre ++ na ++ nb) k rb := by
            have h := lowerAux_append_of_lt (pre ++ na ++ nb) [Node.bin op ra rb] k rb
              hclosedB hrbLt
            simpa [List.append_assoc] using h
          simp only [hroot, hstepA, hstepB]
          rw [iha', ihb']

theorem irToExpr_refines (e : Expr) : RoundtripRefines e := by
  refine ⟨?toExpr_eq⟩
  intro hdepth
  unfold toExprModel
  have hclosedNil : Closed [] := by
    intro i n hn
    simp [nth?] at hn
  have h := lowerAux_compileFrom e [] (maxLowerDepth + 1) hclosedNil hdepth
  simpa [compile] using h

theorem evalMatrixModel_length (alg : Alg) (n : Nat) (e : Expr) :
    (evalMatrixModel alg n e).length = pow3 n := by
  simp [evalMatrixModel]

theorem irEvalMatrix_refines (alg : Alg) (n : Nat) (e : Expr) :
    MatrixRefines alg n e (evalMatrixModel alg n e) := by
  exact ⟨rfl, evalMatrixModel_length alg n e⟩

theorem irRoundtrip_refines (e : Expr) :
    RoundtripRefines e ∧ MatrixRefines .k3 1 e (evalMatrixModel .k3 1 e) := by
  exact ⟨irToExpr_refines e, irEvalMatrix_refines .k3 1 e⟩

theorem irRoundtrip_positive :
    toExprModel (compile (.const 2)).1 (compile (.const 2)).2 = some (.const 2) := by
  have h := (irToExpr_refines (.const 2)).toExpr_eq (by decide)
  simpa [toExprModel] using h

theorem lowerAux_self_not_none (fuel : Nat) : lowerAux [.not 0] fuel 0 = none := by
  induction fuel with
  | zero => rfl
  | succ k ih =>
      simp [lowerAux, nth?, ih]

theorem irRoundtrip_negative :
    toExprModel [.not 0] 0 ≠ some (.const 0) := by
  simp [toExprModel, lowerAux_self_not_none]

-- @proof-triple positive: irRoundtrip_positive
-- @proof-triple negative: irRoundtrip_negative
-- @proof-triple hardened: irRoundtrip_refines

end IrRoundtripRefines
end TritFormal
