/-
trit-formal / EncoderRefines.lean

**`trit-sat::encoder` 的隔离 refinement 证明**
（对应 `crates/trit-sat/src/encoder.rs` 的 dual-rail 编码器）。

证明口径：
- 经典二值快速路径的 AND/OR/IMPLIES/EQUIV 子句逐条对拍 `Algebra::*` 的 0/1 域；
- 真值表编码使用按行拆分的不变式：输入不匹配的行自动满足，匹配行强制输出导轨
  的极性，从而对任意 `f` 精确表达 `out = f(inputs)`；
- 不相等/相等断言在互斥导轨上对应值不等/相等；
- 编码状态计数与 `encoding_size` 的 8 个代表规模与 Rust 实现一致；
-/

import TritFormal.Spec.EncoderSpec

namespace TritFormal
namespace EncoderRefines

open EncoderSpec

/-! ### 辅助布尔与子句引理 -/

theorem clauseSat_append (assign : Nat → Bool) (c d : List Lit) :
    ClauseSat assign (c ++ d) = (ClauseSat assign c || ClauseSat assign d) := by
  induction c with
  | nil => simp [ClauseSat]
  | cons l ls ih =>
      change (Lit.eval assign l || ClauseSat assign (ls ++ d)) =
        ((Lit.eval assign l || ClauseSat assign ls) || ClauseSat assign d)
      rw [ih]
      cases Lit.eval assign l <;> simp

theorem clauseSat_append_single (assign : Nat → Bool) (c : List Lit) (l : Lit) :
    ClauseSat assign (c ++ [l]) = (ClauseSat assign c || Lit.eval assign l) := by
  rw [clauseSat_append]
  simp [ClauseSat]

theorem cnfSat_append (assign : Nat → Bool) (c d : List (List Lit)) :
    CnfSat assign (c ++ d) = (CnfSat assign c && CnfSat assign d) := by
  induction c with
  | nil => simp [CnfSat]
  | cons x xs ih =>
      change (ClauseSat assign x && CnfSat assign (xs ++ d)) =
        ((ClauseSat assign x && CnfSat assign xs) && CnfSat assign d)
      rw [ih]
      cases ClauseSat assign x <;> simp

theorem not_or_not_eq_not_and (p q : Bool) :
    ((!p) || (!q)) = !(p && q) := by
  cases p <;> cases q <;> rfl

theorem eqT_eq_true (a b : Ternary) : eqT a b = true ↔ a = b := by
  cases a <;> cases b <;> simp [eqT]

theorem eqT_eq_false (a b : Ternary) : eqT a b = false ↔ a ≠ b := by
  cases a <;> cases b <;> simp [eqT]

theorem bool_and_false_iff (p q : Bool) :
    ((p && q) = false) ↔ (p = false ∨ q = false) := by
  cases p <;> cases q <;> simp

/-! ### 经典快速路径 -/

theorem pair_clause_proof : ∀ assign t x,
    ClauseSat assign [lit t false, lit x false] = true ↔
      ¬ (assign t = true ∧ assign x = true) := by
  intro assign t x
  cases hT : assign t <;> cases hX : assign x <;>
    simp [ClauseSat, Lit.eval, lit, hT, hX]

theorem binary_and_proof : ∀ assign a b y,
    CnfSat assign (binaryAndClauses a b y) = true ↔
      (assign y = (assign a && assign b)) := by
  intro assign a b y
  cases hA : assign a <;> cases hB : assign b <;> cases hY : assign y <;>
    simp [binaryAndClauses, CnfSat, ClauseSat, Lit.eval, lit, hA, hB, hY]

theorem binary_or_proof : ∀ assign a b y,
    CnfSat assign (binaryOrClauses a b y) = true ↔
      (assign y = (assign a || assign b)) := by
  intro assign a b y
  cases hA : assign a <;> cases hB : assign b <;> cases hY : assign y <;>
    simp [binaryOrClauses, CnfSat, ClauseSat, Lit.eval, lit, hA, hB, hY]

theorem binary_implies_proof : ∀ assign a b y,
    CnfSat assign (binaryImpliesClauses a b y) = true ↔
      (assign y = (!assign a || assign b)) := by
  intro assign a b y
  cases hA : assign a <;> cases hB : assign b <;> cases hY : assign y <;>
    simp [binaryImpliesClauses, CnfSat, ClauseSat, Lit.eval, lit, hA, hB, hY]

theorem binary_equiv_proof : ∀ assign a b y,
    CnfSat assign (binaryEquivClauses a b y) = true ↔
      (assign y = (assign a == assign b)) := by
  intro assign a b y
  cases hA : assign a <;> cases hB : assign b <;> cases hY : assign y <;>
    simp [binaryEquivClauses, CnfSat, ClauseSat, Lit.eval, lit, hA, hB, hY]

theorem binary_strong_add_proof : ∀ alg assign a b y,
    CnfSat assign (binaryStrongAddClauses alg a b y) = true ↔
      (if alg = .l3 then assign y = (assign a || assign b)
       else assign y = (assign a && assign b)) := by
  intro alg assign a b y
  cases alg <;>
    simp [binaryStrongAddClauses, binary_and_proof, binary_or_proof]

/-! ### 真值表行不变式 -/

theorem outBits_lits_iff (assign : Nat → Bool) (out : Rail) (y : Ternary)
    (hout : out.exclusive assign) :
    (Lit.eval assign (lit out.t (outBits y).1) &&
     Lit.eval assign (lit out.x (outBits y).2)) = true ↔
      Rail.value assign out = y := by
  cases hT : assign out.t <;> cases hX : assign out.x <;> cases y <;>
    simp_all [outBits, lit, Lit.eval, Rail.value, Rail.exclusive]

theorem neqLits_clauseSat_eq (assign : Nat → Bool) (n : Node) (v : Ternary)
    (hexcl : Node.exclusive assign n) :
    ClauseSat assign (neqLits n v) =
      !(eqT (Rail.value assign ⟨n.t, n.x⟩) v) := by
  cases hT : assign n.t <;> cases hX : assign n.x <;> cases v <;>
    simp_all [neqLits, ClauseSat, Lit.eval, lit, Rail.value, eqT, Node.exclusive]

theorem rowBaseLits_clauseSat_eq (assign : Nat → Bool) :
    ∀ (ins : List Node) (vals : List Ternary),
      ins.length = vals.length →
      (∀ n, List.Mem n ins → Node.exclusive assign n) →
      ClauseSat assign (rowBaseLits ins vals) = !(rowMatches assign ins vals) := by
  intro ins
  induction ins with
  | nil =>
      intro vals hlen _hexcl
      cases vals with
      | nil => simp [rowBaseLits, rowMatches, ClauseSat]
      | cons v vs => simp at hlen
  | cons n ns ih =>
      intro vals hlen hexcl
      cases vals with
      | nil => simp at hlen
      | cons v vs =>
          have hlen' : ns.length = vs.length := Nat.succ.inj hlen
          have hexcl_n : Node.exclusive assign n := hexcl n (List.Mem.head ns)
          have hexcl_ns : ∀ m, List.Mem m ns → Node.exclusive assign m := by
            intro m hm
            exact hexcl m (List.Mem.tail n hm)
          have ih' := ih vs hlen' hexcl_ns
          have hn := neqLits_clauseSat_eq assign n v hexcl_n
          rw [rowBaseLits, clauseSat_append, hn, ih']
          simp only [rowMatches]
          exact not_or_not_eq_not_and _ _

theorem rowClauses_sat_iff (assign : Nat → Bool) (ins : List Node)
    (vals : List Ternary) (out : Rail) (y : Ternary)
    (hlen : ins.length = vals.length)
    (hexcl : ∀ n, List.Mem n ins → Node.exclusive assign n)
    (hout : out.exclusive assign) :
    CnfSat assign (rowClauses ins vals out y) = true ↔
      rowMatches assign ins vals = false ∨ Rail.value assign out = y := by
  have hbase := rowBaseLits_clauseSat_eq assign ins vals hlen hexcl
  have houtl := outBits_lits_iff assign out y hout
  have hc1 : ClauseSat assign
        (rowBaseLits ins vals ++ [lit out.t (outBits y).1]) =
      (ClauseSat assign (rowBaseLits ins vals) ||
        Lit.eval assign (lit out.t (outBits y).1)) :=
    clauseSat_append_single assign _ _
  have hc2 : ClauseSat assign
        (rowBaseLits ins vals ++ [lit out.x (outBits y).2]) =
      (ClauseSat assign (rowBaseLits ins vals) ||
        Lit.eval assign (lit out.x (outBits y).2)) :=
    clauseSat_append_single assign _ _
  rw [rowClauses]
  simp only [CnfSat, List.all_cons, List.all_nil, Bool.and_true]
  rw [hc1, hc2, hbase]
  cases rowMatches assign ins vals <;> simp [houtl]

theorem row1_sat_iff (assign : Nat → Bool) (inp : Node) (out : Rail)
    (v y : Ternary) (hexcl : Node.exclusive assign inp) (hout : out.exclusive assign) :
    CnfSat assign (rowClauses [inp] [v] out y) = true ↔
      Rail.value assign ⟨inp.t, inp.x⟩ ≠ v ∨ Rail.value assign out = y := by
  have h := rowClauses_sat_iff assign [inp] [v] out y (by rfl)
    (by
      intro n hn
      cases hn with
      | head => exact hexcl
      | tail _ h => cases h) hout
  simpa [rowMatches, eqT_eq_false] using h

theorem row2_sat_iff (assign : Nat → Bool) (a b : Node) (out : Rail)
    (va vb y : Ternary) (ha : Node.exclusive assign a) (hb : Node.exclusive assign b)
    (hout : out.exclusive assign) :
    CnfSat assign (rowClauses [a, b] [va, vb] out y) = true ↔
      Rail.value assign ⟨a.t, a.x⟩ ≠ va ∨
      Rail.value assign ⟨b.t, b.x⟩ ≠ vb ∨
      Rail.value assign out = y := by
  have h := rowClauses_sat_iff assign [a, b] [va, vb] out y (by rfl)
    (by
      intro n hn
      cases hn with
      | head => exact ha
      | tail _ h1 =>
          cases h1 with
          | head => exact hb
          | tail _ h2 => cases h2) hout
  have hm : rowMatches assign [a, b] [va, vb] =
      (eqT (Rail.value assign ⟨a.t, a.x⟩) va && eqT (Rail.value assign ⟨b.t, b.x⟩) vb) := by
    simp [rowMatches]
  rw [hm, bool_and_false_iff] at h
  rw [eqT_eq_false, eqT_eq_false] at h
  simpa [or_assoc] using h

theorem table1_exact_proof : ∀ assign inp out f,
    Node.exclusive assign inp → out.exclusive assign →
    (CnfSat assign (table1Clauses inp out f) = true ↔
      Rail.value assign out = f (Rail.value assign ⟨inp.t, inp.x⟩)) := by
  intro assign inp out f hexcl hout
  rw [table1Clauses]
  simp only [cnfSat_append]
  simp [row1_sat_iff, hexcl, hout]
  cases Rail.value assign ⟨inp.t, inp.x⟩ <;>
    simp

theorem table2_exact_proof : ∀ assign a b out f,
    Node.exclusive assign a → Node.exclusive assign b → out.exclusive assign →
    (CnfSat assign (table2Clauses a b out f) = true ↔
      Rail.value assign out =
        f (Rail.value assign ⟨a.t, a.x⟩) (Rail.value assign ⟨b.t, b.x⟩)) := by
  intro assign a b out f ha hb hout
  rw [table2Clauses]
  simp only [cnfSat_append]
  simp [row2_sat_iff, ha, hb, hout]
  cases Rail.value assign ⟨a.t, a.x⟩ <;>
    cases Rail.value assign ⟨b.t, b.x⟩ <;>
    simp

/-! ### 相等 / 不相等断言 -/

theorem assert_unequal_proof : ∀ assign a b,
    Node.exclusive assign a → Node.exclusive assign b →
    (CnfSat assign (assertUnequalClauses a b) = true ↔
      Rail.value assign ⟨a.t, a.x⟩ ≠ Rail.value assign ⟨b.t, b.x⟩) := by
  intro assign a b ha hb
  cases hAt : assign a.t <;> cases hAx : assign a.x <;>
    cases hBt : assign b.t <;> cases hBx : assign b.x <;>
    simp_all [assertUnequalClauses, CnfSat, ClauseSat, Lit.eval, lit, Rail.value,
      Node.exclusive]

theorem assert_equal_proof : ∀ assign a b,
    Node.exclusive assign a → Node.exclusive assign b →
    (CnfSat assign (assertEqualClauses a b) = true ↔
      Rail.value assign ⟨a.t, a.x⟩ = Rail.value assign ⟨b.t, b.x⟩) := by
  intro assign a b ha hb
  cases hAt : assign a.t <;> cases hAx : assign a.x <;>
    cases hBt : assign b.t <;> cases hBx : assign b.x <;>
    simp_all [assertEqualClauses, neqPairs, CnfSat, ClauseSat, Lit.eval, lit,
      Rail.value, Node.exclusive, neqLits]

theorem gateSpec_proof : GateSpec :=
  ⟨pair_clause_proof, binary_and_proof, binary_or_proof, binary_implies_proof,
    binary_equiv_proof, binary_strong_add_proof, table1_exact_proof,
    table2_exact_proof, assert_unequal_proof, assert_equal_proof⟩

/-! ### 计数与规模 -/

theorem pair_step_proof : ∀ st,
    (ternaryPair st).2.next = st.next + 2 ∧
    (ternaryPair st).2.clauses = st.clauses + 1 := by
  intro st
  simp [ternaryPair, freshVar, addClauses]

theorem table1_len_proof : ∀ inp out f,
    (table1Clauses inp out f).length = 6 := by
  intro inp out f
  simp [table1Clauses, rowClauses]

theorem table2_len_proof : ∀ a b out f,
    (table2Clauses a b out f).length = 18 := by
  intro a b out f
  simp [table2Clauses, rowClauses]

theorem unequal_len_proof : ∀ a b, (assertUnequalClauses a b).length = 3 := by
  intro a b
  simp [assertUnequalClauses]

theorem equal_len_proof : ∀ a b, (assertEqualClauses a b).length = 6 := by
  intro a b
  simp [assertEqualClauses, neqPairs, neqLits]

theorem countSpec_proof : CountSpec := by
  refine ⟨⟨rfl, rfl⟩, pair_step_proof, table1_len_proof, table2_len_proof,
    unequal_len_proof, equal_len_proof, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

/-! ### 主 refinement 定理 -/

theorem encoder_refines : EncoderRefines :=
  ⟨gateSpec_proof, countSpec_proof⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：二值 AND、三值真值表、不相等断言、代表性规模。 -/
theorem encoder_positive :
    (encodingSizeModel (.const .False) (.const .True) .k3 []).clauses = 6 ∧
    (encodingSizeModel (.var 10) (.var 11) .k3 []).variables = 5 ∧
    (encodingSizeModel (.and (.var 10) (.var 11)) (.var 10) .k3 [10, 11]).clauses = 7 ∧
    CnfSat (fun n => decide (n = 1)) (binaryAndClauses 1 2 3) = true := by
  decide

/-- 反例锚点：二值快速路径不能把二值变量当三值展开、真值表不能少一行、相等断言不能当不相等。 -/
theorem encoder_negative :
    (encodingSizeModel (.var 10) (.var 11) .k3 [10, 11]).clauses ≠ 6 ∧
    (encodingSizeModel (.not (.var 10)) (.var 10) .k3 []).clauses ≠ 6 ∧
    (assertEqualClauses ⟨1, 2, false⟩ ⟨3, 4, false⟩).length ≠ 3 := by
  decide

-- @proof-triple positive: encoder_positive
-- @proof-triple negative: encoder_negative
-- @proof-triple hardened: encoder_refines

end EncoderRefines
end TritFormal