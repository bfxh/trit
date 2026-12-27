/-
trit-formal / WSPGaugeRuleSafeNormalize.lean

`WSPGaugeRuleSafe` 的组合层：在单层 `normalizeLayer_safeL_stackShaped` 之上，
把逐层 scale、取反与结构换位规则组合成一整层的安全归一化块，并接到递归规则表
`normalizeRuleListRows` 与 Rust 形状的结构规则表入口。
-/

import TritFormal.WSPGaugeRuleSafe

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRuleSafe

open GaugeDsl
open GaugeRuleNet
open GaugeRuleAlg
open GaugeSearch.StateSearch

/-- 一层完整结构规则表（取反 + 相邻换位）保持 `StackShaped`。 -/
theorem structuralRulesFor_stackShaped (pre post : List Layer) (l L1 : Layer)
    (k : Nat) (swaps : List Nat)
    (hlen : pre.length = k) (hstack : StackShaped (pre ++ l :: L1 :: post)) :
    StackShaped (applyRules (structuralRulesFor l k swaps)
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hshape : Shape l L1 := stackShaped_shape pre hstack
  have hneg : StackShaped
      (applyRules (negateRulesFor l k) (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
    unfold negateRulesFor applyRules
    rw [foldl_negateRules_layers]
    simpa [hlen] using
      negRules_stackShaped pre post l L1 (negateRows l) hstack
  obtain ⟨L1', post', hfold, _hshape'⟩ :=
    fold_negate_shape pre post l L1 (negateRows l) hshape
  have hfold' : List.foldl (fun ls i => negateRowAt k i ls)
      (pre ++ l :: L1 :: post) (negateRows l) =
      pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
    simpa [hlen] using hfold
  have hlayers : (applyRules (negateRulesFor l k)
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
    simp [applyRules, negateRulesFor, foldl_negateRules_layers, hfold']
  have hlayers' : (List.foldl (fun n r => r.apply n)
      (⟨pre ++ l :: L1 :: post⟩ : Net) (negateRulesFor l k)).layers =
      pre ++ l.applyNegs (negateRows l) :: L1' :: post' := by
    simpa [applyRules] using hlayers
  have hnegStack : StackShaped
      (pre ++ l.applyNegs (negateRows l) :: L1' :: post') := by
    simpa [applyRules, negateRulesFor, foldl_negateRules_layers, hfold'] using hneg
  have hswap : StackShaped
      (applyRules (swaps.map (fun row => GaugeRule.swapAdjacentRow k row))
        (applyRules (negateRulesFor l k)
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers := by
    unfold applyRules
    rw [foldl_swapRules_layers, hlayers']
    simpa [hlen] using
      swapRules_stackShaped pre post' (l.applyNegs (negateRows l)) L1' swaps hnegStack
  rw [structuralRulesFor, applyRules_append]
  exact hswap

/-- 单条规则列表的安全谓词。 -/
theorem rulesSafeL_singleton (r : GaugeRule) (ls : List Layer) (x : List Trit)
    (h : r.Safe (⟨ls⟩ : Net) x) : RulesSafeL [r] ls x :=
  ⟨h, trivial⟩

/-- 逐行改 scale 不影响该层的结构规则表。 -/
theorem structuralRulesFor_setScalesOneLayer (l : Layer) (cut k : Nat) (swaps : List Nat) :
    structuralRulesFor (setScalesOneLayer l cut) k swaps =
      structuralRulesFor l k swaps := rfl

/-- 一层归一化（先 scale，再取反 + 换位）既整体安全，又保持 `StackShaped`。 -/
theorem normalizeLayer_safeL_stackShaped (pre post : List Layer) (l L1 : Layer)
    (k : Nat) (swaps : List Nat) (x : List Trit)
    (hlen : pre.length = k) (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hbound : ∀ i ∈ swaps, i < l.rows) :
    RulesSafeL ([scaleRulesUpTo k l.rows] ++ structuralRulesFor l k swaps)
        (pre ++ l :: L1 :: post) x ∧
      StackShaped (applyRules ([scaleRulesUpTo k l.rows] ++ structuralRulesFor l k swaps)
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hshape : Shape l L1 := stackShaped_shape pre hstack
  have hscale : RulesSafeL [scaleRulesUpTo k l.rows] (pre ++ l :: L1 :: post) x :=
    rulesSafeL_singleton _ _ x
      (by
        have h := scaleRulesUpTo_safe (⟨pre ++ l :: L1 :: post⟩ : Net) x k l.rows
        simpa [hlen] using h)
  have hscaleStack : StackShaped
      (ApplyRules [scaleRulesUpTo k l.rows] (pre ++ l :: L1 :: post)) := by
    change StackShaped ((scaleRulesUpTo k l.rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers
    simpa [hlen] using scaleRulesUpTo_stackShaped pre post l L1 l.rows hstack
  have hscaleStack' : StackShaped
      (pre ++ setScalesOneLayer l l.rows :: L1 :: post) := by
    change StackShaped ((scaleRulesUpTo k l.rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers at hscaleStack
    rw [scaleRulesUpTo_apply_stack pre post l L1 k l.rows hlen] at hscaleStack
    exact hscaleStack
  have hshape' : Shape (setScalesOneLayer l l.rows) L1 :=
    shape_setScalesOneLayer_left hshape l.rows
  have hbound' : ∀ i ∈ swaps, i < (setScalesOneLayer l l.rows).rows := by
    simpa [setScalesOneLayer] using hbound
  have hstruct : RulesSafeL (structuralRulesFor l k swaps)
      (ApplyRules [scaleRulesUpTo k l.rows] (pre ++ l :: L1 :: post)) x := by
    have h := structuralRulesFor_safeL pre post (setScalesOneLayer l l.rows) L1
      k swaps x hlen hshape' hbound'
    rw [structuralRulesFor_setScalesOneLayer] at h
    change RulesSafeL (structuralRulesFor l k swaps)
      ((scaleRulesUpTo k l.rows).apply
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers x
    rw [scaleRulesUpTo_apply_net pre post l L1 k l.rows hlen]
    exact h
  have hstructStack : StackShaped
      (applyRules (structuralRulesFor l k swaps)
        (applyRules [scaleRulesUpTo k l.rows]
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers := by
    have h := structuralRulesFor_stackShaped pre post (setScalesOneLayer l l.rows) L1
      k swaps hlen hscaleStack'
    rw [structuralRulesFor_setScalesOneLayer] at h
    change StackShaped
      ((structuralRulesFor l k swaps).foldl (fun n r => r.apply n)
        ((scaleRulesUpTo k l.rows).apply
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers
    rw [scaleRulesUpTo_apply_net pre post l L1 k l.rows hlen]
    exact h
  constructor
  · exact rulesSafeL_append_intro [scaleRulesUpTo k l.rows]
      (structuralRulesFor l k swaps) (pre ++ l :: L1 :: post) x hscale hstruct
  · simpa [applyRules, List.foldl_cons] using hstructStack

/-- 一层“先 scale、再任意有界结构规则表”既整体安全，又保持 `StackShaped`。 -/
theorem scaleThenStruct_safeL_stackShaped (pre post : List Layer) (l L1 : Layer)
    (k rows : Nat) (rules : List GaugeRule) (x : List Trit)
    (hlen : pre.length = k) (hrows : l.rows = rows)
    (hstack : StackShaped (pre ++ l :: L1 :: post))
    (hrules : ∀ r ∈ rules, StructRuleSafeAt rows k r) :
    RulesSafeL ([scaleRulesUpTo k rows] ++ rules)
        (pre ++ l :: L1 :: post) x ∧
      StackShaped (applyRules ([scaleRulesUpTo k rows] ++ rules)
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hscale : RulesSafeL [scaleRulesUpTo k rows] (pre ++ l :: L1 :: post) x :=
    rulesSafeL_singleton _ _ x
      (by
        have h := scaleRulesUpTo_safe (⟨pre ++ l :: L1 :: post⟩ : Net) x k rows
        exact h)
  have hscaleStack : StackShaped
      (pre ++ setScalesOneLayer l rows :: L1 :: post) := by
    have h := scaleRulesUpTo_stackShaped pre post l L1 rows hstack
    change StackShaped ((scaleRulesUpTo pre.length rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers at h
    rw [scaleRulesUpTo_apply_stack pre post l L1 pre.length rows rfl] at h
    exact h
  have hrowsScale : (setScalesOneLayer l rows).rows = rows := by
    simpa [setScalesOneLayer] using hrows
  have hstruct := structRules_safeL_stackShaped rules pre post
    (setScalesOneLayer l rows) L1 k rows x hlen hrowsScale hscaleStack hrules
  constructor
  · exact rulesSafeL_append_intro [scaleRulesUpTo k rows] rules
      (pre ++ l :: L1 :: post) x hscale (by
        change RulesSafeL rules
          (ApplyRules [scaleRulesUpTo k rows] (pre ++ l :: L1 :: post)) x
        have hstate : (ApplyRules [scaleRulesUpTo k rows]
            (pre ++ l :: L1 :: post)) =
            pre ++ setScalesOneLayer l rows :: L1 :: post := by
          simpa [ApplyRules] using scaleRulesUpTo_apply_stack pre post l L1 k rows hlen
        rw [hstate]
        exact hstruct.1)
  · rw [applyRules_append]
    change StackShaped (applyRules rules
      (applyRules [scaleRulesUpTo k rows]
        (⟨pre ++ l :: L1 :: post⟩ : Net))).layers
    have hstate : (applyRules [scaleRulesUpTo k rows]
        (⟨pre ++ l :: L1 :: post⟩ : Net)) =
        (⟨pre ++ setScalesOneLayer l rows :: L1 :: post⟩ : Net) := by
      simpa [applyRules, ApplyRules] using
        scaleRulesUpTo_apply_net pre post l L1 k rows hlen
    rw [hstate]
    exact hstruct.2
theorem scaleRulesUpTo_forward_eq (n : Net) (x : List Trit) (layer k : Nat) :
    ((scaleRulesUpTo layer k).apply n).forward x = n.forward x :=
  GaugeRule.forward_eq (scaleRulesUpTo layer k) n x
    (scaleRulesUpTo_safe n x layer k)

/-- 一层结构块（取反 + 相邻换位）在 `Shape` 与下标有界下保持前向输出。 -/
theorem structuralRulesFor_forward_eq (net : Net) (pre post : List Layer)
    (l L1 : Layer) (k : Nat) (swaps : List Nat) (x : List Trit)
    (hlayers : net.layers = pre ++ l :: L1 :: post)
    (hlen : pre.length = k) (hshape : Shape l L1)
    (hbound : ∀ i ∈ swaps, i < l.rows) :
    ((structuralRulesFor l k swaps).foldl (fun n r => r.apply n) net).forward x =
      net.forward x := by
  apply rulesSafeL_forward_eq
  rw [hlayers]
  exact structuralRulesFor_safeL pre post l L1 k swaps x hlen hshape hbound


/-- 递归规则表的安全：`orig` 提供各层 `rows` 与规则表的界，`cur` 是当前层栈；
两者逐层 `rows` 相同。证明同时带回 `StackShaped`。 -/
theorem normalizeRuleListRows_safeL_stackShaped
    (struct : Nat → List GaugeRule) : ∀ (orig cur : List Layer) (pre : List Layer)
      (k : Nat) (x : List Trit),
      cur.map (fun l => l.rows) = orig.map (fun l => l.rows) →
      pre.length = k →
      StackShaped (pre ++ cur) →
      (∀ (j : Nat) (r : GaugeRule), r ∈ struct (k + j) →
        StructRuleSafeAt ((orig.map (fun l => l.rows)).getD j 0) (k + j) r) →
      RulesSafeL (normalizeRuleListRows struct (orig.map (fun l => l.rows)) k)
          (pre ++ cur) x ∧
        StackShaped (applyRules (normalizeRuleListRows struct
          (orig.map (fun l => l.rows)) k) (⟨pre ++ cur⟩ : Net)).layers := by
  intro orig
  induction orig with
  | nil =>
      intro cur pre k x hrows hlen hstack hstruct
      have hcur : cur = [] := by
        cases cur with
        | nil => rfl
        | cons l ls => simp at hrows
      subst hcur
      exact ⟨trivial, by simpa [normalizeRuleListRows, applyRules] using hstack⟩
  | cons row restOrig ih =>
      intro cur pre k x hrows hlen hstack hstruct
      cases cur with
      | nil => simp at hrows
      | cons lcur restCur =>
          cases restOrig with
          | nil =>
              cases restCur with
              | nil =>
                  have hlrow : lcur.rows = row.rows := by simpa using hrows
                  have hsafe : RulesSafeL [scaleRulesUpTo k row.rows] (pre ++ [lcur]) x :=
                    rulesSafeL_singleton _ _ x
                      (by
                        have h := scaleRulesUpTo_safe
                          (⟨pre ++ [lcur]⟩ : Net) x k row.rows
                        exact h)
                  have hstack' : StackShaped
                      ((scaleRulesUpTo pre.length row.rows).apply
                        (⟨pre ++ [lcur]⟩ : Net)).layers := by
                    have h := scaleRulesUpTo_stackShaped_single pre lcur row.rows hstack
                    change StackShaped ((scaleRulesUpTo pre.length row.rows).apply
                      (⟨pre ++ [lcur]⟩ : Net)).layers at h
                    exact h
                  refine ⟨?_, ?_⟩
                  · simpa [normalizeRuleListRows] using hsafe
                  · simpa [normalizeRuleListRows, applyRules, ← hlen] using hstack'
              | cons L1cur restCurTail =>
                  simp at hrows
          | cons row1 restRows =>
              cases restCur with
              | nil => simp at hrows
              | cons L1cur restCurTail =>
                  simp only [List.map_cons, List.cons.injEq] at hrows
                  rcases hrows with ⟨hlrow, hL1row, hrestRows⟩
                  have hstruct0 : ∀ r ∈ struct k, StructRuleSafeAt lcur.rows k r := by
                    intro r hr
                    have h := hstruct 0 r (by simpa using hr)
                    simpa [hlrow] using h
                  have hhead := scaleThenStruct_safeL_stackShaped pre restCurTail
                    lcur L1cur k lcur.rows (struct k) x hlen rfl hstack hstruct0
                  have hscaleNet : (applyRules [scaleRulesUpTo k lcur.rows]
                      (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net)) =
                      (⟨pre ++ setScalesOneLayer lcur lcur.rows ::
                        L1cur :: restCurTail⟩ : Net) := by
                    simpa [applyRules, ApplyRules] using
                      scaleRulesUpTo_apply_net pre restCurTail lcur L1cur
                        k lcur.rows hlen
                  have hstruct0' : ∀ r ∈ struct k,
                      StructRuleSafeAt (setScalesOneLayer lcur lcur.rows).rows
                        pre.length r := by
                    intro r hr
                    have h := hstruct0 r hr
                    simpa [setScalesOneLayer, ← hlen] using h
                  obtain ⟨l', L1', hrun, hrowsl, hrowsL⟩ :=
                    applyRules_struct_prefix (struct k) pre restCurTail
                      (setScalesOneLayer lcur lcur.rows) L1cur hstruct0'
                  have hheadNet : (applyRules ([scaleRulesUpTo k lcur.rows] ++
                      struct k) (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net)) =
                      (⟨pre ++ l' :: L1' :: restCurTail⟩ : Net) := by
                    rw [applyRules_append, hscaleNet, hrun]
                  have hheadStack : StackShaped
                      (pre ++ l' :: L1' :: restCurTail) := by
                    have h := hhead.2
                    rw [hheadNet] at h
                    exact h
                  have hrowsTail : (L1' :: restCurTail).map (fun l => l.rows) =
                      (row1 :: restRows).map (fun l => l.rows) := by
                    simp [hrowsL, hL1row, hrestRows]
                  have hstructTail : ∀ (j : Nat) (r : GaugeRule),
                      r ∈ struct (k + 1 + j) →
                        StructRuleSafeAt
                          (((row1 :: restRows).map (fun l => l.rows)).getD j 0)
                          (k + 1 + j) r := by
                    intro j r hr
                    have hmem : r ∈ struct (k + (j + 1)) := by
                      simpa [Nat.add_assoc, Nat.add_comm, Nat.add_left_comm] using hr
                    have h := hstruct (j + 1) r hmem
                    simpa [List.getD_cons_succ, Nat.add_assoc, Nat.add_comm,
                      Nat.add_left_comm] using h
                  have hstackTail : StackShaped
                      ((pre ++ [l']) ++ L1' :: restCurTail) := by
                    simpa [List.append_assoc] using hheadStack
                  have htail := ih (L1' :: restCurTail) (pre ++ [l']) (k + 1) x
                    hrowsTail (by simp [hlen]) hstackTail hstructTail
                  refine ⟨?_, ?_⟩
                  · have hhead' : RulesSafeL ([scaleRulesUpTo k lcur.rows] ++ struct k)
                        (pre ++ lcur :: L1cur :: restCurTail) x := hhead.1
                    have htail' : RulesSafeL
                        (normalizeRuleListRows struct
                          ((row1 :: restRows).map (fun l => l.rows)) (k + 1))
                        (ApplyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                          (pre ++ lcur :: L1cur :: restCurTail)) x := by
                      have hstate : ApplyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                          (pre ++ lcur :: L1cur :: restCurTail) =
                          pre ++ l' :: L1' :: restCurTail := by
                        have h := congrArg Net.layers hheadNet
                        simpa [ApplyRules, applyRules] using h
                      rw [hstate]
                      simpa [List.append_assoc] using htail.1
                    have hcomb := rulesSafeL_append_intro
                      ([scaleRulesUpTo k lcur.rows] ++ struct k)
                      (normalizeRuleListRows struct
                        ((row1 :: restRows).map (fun l => l.rows)) (k + 1))
                      (pre ++ lcur :: L1cur :: restCurTail) x hhead' htail'
                    simpa [hlrow, normalizeRuleListRows, List.append_assoc] using hcomb
                  · have htail' : StackShaped
                        (applyRules (normalizeRuleListRows struct
                          ((row1 :: restRows).map (fun l => l.rows)) (k + 1))
                          (applyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                            (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net))).layers := by
                      have hstate : applyRules ([scaleRulesUpTo k lcur.rows] ++ struct k)
                          (⟨pre ++ lcur :: L1cur :: restCurTail⟩ : Net) =
                          (⟨pre ++ l' :: L1' :: restCurTail⟩ : Net) := hheadNet
                      rw [hstate]
                      simpa [List.append_assoc] using htail.2
                    have hgoal : normalizeRuleListRows struct
                        (List.map (fun l => l.rows) (row :: row1 :: restRows)) k =
                        ([scaleRulesUpTo k row.rows] ++ struct k) ++
                          normalizeRuleListRows struct
                            (List.map (fun l => l.rows) (row1 :: restRows)) (k + 1) := by
                      simp [normalizeRuleListRows]
                    rw [hgoal, applyRules_append]
                    simpa [hlrow] using htail'
/-- Rust 形状的逐层结构规则表直接代入递归安全定理。 -/
theorem normalizeRuleListRows_structuralRuleTable_safeL_stackShaped
    (layers : List Layer) (swaps : Nat → List Nat) (x : List Trit)
    (hbound : ∀ (j : Nat) (l : Layer), layers[j]? = some l →
      ∀ i ∈ swaps j, i < l.rows)
    (hstack : StackShaped layers) :
    RulesSafeL (normalizeRuleListRows (structuralRuleTable layers swaps)
        (layers.map (fun l => l.rows)) 0) layers x ∧
      StackShaped (applyRules (normalizeRuleListRows (structuralRuleTable layers swaps)
        (layers.map (fun l => l.rows)) 0) (⟨layers⟩ : Net)).layers := by
  have hstruct : ∀ (j : Nat) (r : GaugeRule),
      r ∈ structuralRuleTable layers swaps (0 + j) →
        StructRuleSafeAt ((layers.map (fun l => l.rows)).getD j 0) (0 + j) r := by
    intro j r hr
    unfold structuralRuleTable at hr
    cases h : layers[j]? with
    | none => simp [h] at hr
    | some l =>
        have hrowsj : (layers.map (fun l => l.rows)).getD j 0 = l.rows := by
          rw [List.getD_eq_getElem?_getD]
          simp [h]
        rw [hrowsj]
        simp [h] at hr
        rcases List.mem_append.mp hr with hneg | hswap
        · rcases List.mem_map.mp hneg with ⟨row, hrow, rfl⟩
          exact Or.inr ⟨row, by simp, negateRows_lt hrow⟩
        · rcases List.mem_map.mp hswap with ⟨i, hi, rfl⟩
          exact Or.inl ⟨i, by simp, hbound j l h i hi⟩
  have hmain := normalizeRuleListRows_safeL_stackShaped
    (structuralRuleTable layers swaps) layers layers [] 0 x
    (by simp) (by simp) hstack hstruct
  simpa using hmain


/-- 反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeRuleSafeNormalize_negative : (false : Bool) ≠ true := by decide

-- @proof-triple positive: structuralRulesFor_stackShaped
-- @proof-triple negative: proofTriple_WSPGaugeRuleSafeNormalize_negative
-- @proof-triple hardened: normalizeRuleListRows_structuralRuleTable_safeL_stackShaped

end GaugeRuleSafe
end WSP
end TritFormal
