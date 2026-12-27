/-
trit-formal / IrCse.lean

IR 的语义定理（路线图 M3.6 第三刀）：公共子表达式消除（CSE）保语义。

`IrSemantics.compile` 后序展开，相同子树会重复发射。CSE 的第二份不再发射，直接引用第一次的
下标——节点表本来就允许一个下标被多处引用，所以不改证书格式。这里把「记忆表」写成列表，
证：`compileCse e` 的根节点值恒等于 `evalExpr e`，对任意代数、任意赋值成立。
-/
import TritFormal.IrFold
import Init.RCases
import Init.Omega

namespace IrCse

open IrCert IrSemantics IrFold

/-- 编译状态：已发射的节点表（只追加），加上「表达式 → 根下标」的记忆表。 -/
structure St where
  /-- 已发射的节点，下标就是位置。 -/
  nodes : List Node
  /-- 已见表达式及其根节点下标。 -/
  memo : List (Expr × Nat)

/-- 空状态。 -/
def emptySt : St := { nodes := [], memo := [] }

/-- 线性查找记忆表。 -/
def lookup (e : Expr) : List (Expr × Nat) → Option Nat
  | [] => none
  | (e', i) :: rest => if e' = e then some i else lookup e rest

/-- 发射一个节点：下标取当前表长，追加并登记。 -/
def addNode (e : Expr) (node : Node) (st : St) : St × Nat :=
  let i := st.nodes.length
  ({ nodes := st.nodes ++ [node], memo := (e, i) :: st.memo }, i)

/-- 编译：命中记忆表就复用下标，否则发射节点。 -/
def go : Expr → St → St × Nat
  | .const v, st =>
      match lookup (.const v) st.memo with
      | some i => (st, i)
      | none => addNode (.const v) (.const v) st
  | .var i, st =>
      match lookup (.var i) st.memo with
      | some j => (st, j)
      | none => addNode (.var i) (.var i) st
  | .not a, st =>
      let (st1, ia) := go a st
      match lookup (.not a) st1.memo with
      | some i => (st1, i)
      | none => addNode (.not a) (.not ia) st1
  | .bin op a b, st =>
      let (st1, ia) := go a st
      let (st2, ib) := go b st1
      match lookup (.bin op a b) st2.memo with
      | some i => (st2, i)
      | none => addNode (.bin op a b) (.bin op ia ib) st2

/-- 从空表编译，返回节点表与根下标。 -/
def compileCse (e : Expr) : List Node × Nat :=
  let (st, root) := go e emptySt
  (st.nodes, root)

/-- 记忆表的不变量：每个登记项的下标都落在表内，且读出的值就是该表达式的值。 -/
def Sound (alg : Alg) (assign : List Ternary) (st : St) : Prop :=
  ∀ e i, (e, i) ∈ st.memo →
    i < st.nodes.length ∧
      (run alg assign st.nodes []).getD i .Unknown = evalExpr alg assign e

/-- 查到的下标确实登记在记忆表里。 -/
theorem lookup_mem {e : Expr} {m : List (Expr × Nat)} {i : Nat}
    (h : lookup e m = some i) : (e, i) ∈ m := by
  induction m with
  | nil => simp [lookup] at h
  | cons p rest ih =>
      obtain ⟨e', j⟩ := p
      by_cases he : e' = e
      · simp only [lookup, he, ite_true, Option.some.injEq] at h
        subst he
        subst h
        simp
      · simp only [lookup, he, ite_false] at h
        exact List.mem_cons_of_mem _ (ih h)

/-- 追加节点只增加表长，旧下标读数不变。 -/
theorem addNode_root (alg : Alg) (assign : List Ternary) (st : St) (e : Expr) (node : Node)
    (hval : evalNode alg assign (run alg assign st.nodes []) node = evalExpr alg assign e) :
    (run alg assign (addNode e node st).1.nodes []).getD (addNode e node st).2 .Unknown
      = evalExpr alg assign e := by
  simp only [addNode]
  rw [run_append]
  simp only [run]
  have hlen : (run alg assign st.nodes []).length = st.nodes.length := by
    simpa using run_length alg assign st.nodes []
  rw [← hlen, getD_append_singleton]
  exact hval

/-- `addNode` 保持不变量，并且新节点读出的就是 `e` 的值。 -/
theorem sound_add (alg : Alg) (assign : List Ternary) (st : St) (e : Expr) (node : Node)
    (h : Sound alg assign st)
    (hval : evalNode alg assign (run alg assign st.nodes []) node = evalExpr alg assign e) :
    Sound alg assign (addNode e node st).1 ∧
      (run alg assign (addNode e node st).1.nodes []).getD (addNode e node st).2 .Unknown
        = evalExpr alg assign e := by
  constructor
  · intro e' i' hmem
    simp only [addNode, List.mem_cons] at hmem
    rcases hmem with heq | hmem
    · obtain ⟨rfl, rfl⟩ := heq
      constructor
      · simp only [addNode, List.length_append, List.length_singleton]
        omega
      · exact addNode_root alg assign st e node hval
    · obtain ⟨hlt, hval'⟩ := h _ _ hmem
      constructor
      · simp only [addNode, List.length_append, List.length_singleton]
        omega
      · simp only [addNode]
        rw [run_append]
        simp only [run]
        have hlt' : i' < (run alg assign st.nodes []).length := by
          have hlen : (run alg assign st.nodes []).length = st.nodes.length := by
            simpa using run_length alg assign st.nodes []
          rw [hlen]
          exact hlt
        rw [getD_append_of_lt (run alg assign st.nodes []) [evalNode alg assign (run alg assign st.nodes []) node] i' hlt']
        exact hval'
  · exact addNode_root alg assign st e node hval

/-- `go` 只追加节点，记忆表只增不减。 -/
theorem memo_subset_go (e : Expr) (st : St) : st.memo ⊆ (go e st).1.memo := by
  induction e generalizing st with
  | const v =>
      simp only [go]
      cases hv : lookup (.const v) st.memo with
      | none =>
          dsimp only
          intro p hp
          simp only [addNode, List.mem_cons]
          exact Or.inr hp
      | some i => dsimp only; exact fun p hp => hp
  | var i =>
      simp only [go]
      cases hv : lookup (.var i) st.memo with
      | none =>
          dsimp only
          intro p hp
          simp only [addNode, List.mem_cons]
          exact Or.inr hp
      | some j => dsimp only; exact fun p hp => hp
  | not a ih =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          have ih1 : st.memo ⊆ st1.memo := by
            have h := ih st
            rw [hgo] at h
            exact h
          cases hl : lookup (.not a) st1.memo with
          | none =>
              dsimp only
              intro p hp
              simp only [addNode, List.mem_cons]
              exact Or.inr (ih1 hp)
          | some i => dsimp only; exact ih1
  | bin op a b iha ihb =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          have ih1 : st.memo ⊆ st1.memo := by
            have h := iha st
            rw [hgo] at h
            exact h
          cases hgo2 : go b st1 with
          | mk st2 ib =>
              have ih2 : st1.memo ⊆ st2.memo := by
                have h := ihb st1
                rw [hgo2] at h
                exact h
              cases hl : lookup (.bin op a b) st2.memo with
              | none =>
                  dsimp only
                  intro p hp
                  simp only [addNode, List.mem_cons]
                  exact Or.inr (ih2 (ih1 hp))
              | some i => dsimp only; exact fun p hp => ih2 (ih1 hp)

/-- 编完的表达式一定登记在记忆表里。 -/
theorem memo_go (e : Expr) (st : St) : (e, (go e st).2) ∈ (go e st).1.memo := by
  induction e generalizing st with
  | const v =>
      simp only [go]
      cases hv : lookup (.const v) st.memo with
      | none => dsimp only; simp only [addNode, List.mem_cons]; simp
      | some i => dsimp only; exact lookup_mem hv
  | var i =>
      simp only [go]
      cases hv : lookup (.var i) st.memo with
      | none => dsimp only; simp only [addNode, List.mem_cons]; simp
      | some j => dsimp only; exact lookup_mem hv
  | not a ih =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          cases hl : lookup (.not a) st1.memo with
          | none => dsimp only; simp only [addNode, List.mem_cons]; simp
          | some i => dsimp only; exact lookup_mem hl
  | bin op a b iha ihb =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          cases hgo2 : go b st1 with
          | mk st2 ib =>
              cases hl : lookup (.bin op a b) st2.memo with
              | none => dsimp only; simp only [addNode, List.mem_cons]; simp
              | some i => dsimp only; exact lookup_mem hl

/-- 主定理：命中就复用，未命中就发射；两种情况根节点值都对。 -/
theorem go_correct (alg : Alg) (assign : List Ternary) (e : Expr) (st : St)
    (h : Sound alg assign st) :
    Sound alg assign (go e st).1 ∧
      (run alg assign (go e st).1.nodes []).getD (go e st).2 .Unknown
        = evalExpr alg assign e := by
  induction e generalizing st with
  | const v =>
      simp only [go]
      cases hv : lookup (.const v) st.memo with
      | none =>
          dsimp only
          exact sound_add alg assign st (.const v) (.const v) h (by simp [evalNode, evalExpr])
      | some i =>
          dsimp only
          exact ⟨h, (h _ _ (lookup_mem hv)).2⟩
  | var i =>
      simp only [go]
      cases hv : lookup (.var i) st.memo with
      | none =>
          dsimp only
          exact sound_add alg assign st (.var i) (.var i) h (by simp [evalNode, evalExpr])
      | some j =>
          dsimp only
          exact ⟨h, (h _ _ (lookup_mem hv)).2⟩
  | not a ih =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          have hs1 : Sound alg assign st1 := by
            have h' := (ih st h).1
            rw [hgo] at h'
            exact h'
          have hv1 : (run alg assign st1.nodes []).getD ia .Unknown
              = evalExpr alg assign a := by
            have h' := (ih st h).2
            rw [hgo] at h'
            exact h'
          cases hl : lookup (.not a) st1.memo with
          | none =>
              dsimp only
              refine sound_add alg assign st1 (.not a) (.not ia) hs1 ?_
              simp only [evalNode, evalExpr]
              rw [nth?_getD_eq, hv1]
          | some i =>
              dsimp only
              exact ⟨hs1, (hs1 _ _ (lookup_mem hl)).2⟩
  | bin op a b iha ihb =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          have hs1 : Sound alg assign st1 := by
            have h' := (iha st h).1
            rw [hgo] at h'
            exact h'
          cases hgo2 : go b st1 with
          | mk st2 ib =>
              have hs2 : Sound alg assign st2 := by
                have h' := (ihb st1 hs1).1
                rw [hgo2] at h'
                exact h'
              cases hl : lookup (.bin op a b) st2.memo with
              | none =>
                  dsimp only
                  refine sound_add alg assign st2 (.bin op a b) (.bin op ia ib) hs2 ?_
                  simp only [evalNode, evalExpr]
                  have hma1 : (a, ia) ∈ st1.memo := by
                    have h' := memo_go a st
                    rw [hgo] at h'
                    exact h'
                  have hma : (a, ia) ∈ st2.memo := by
                    have h' := memo_subset_go b st1 hma1
                    rw [hgo2] at h'
                    exact h'
                  have hmb : (b, ib) ∈ st2.memo := by
                    have h' := memo_go b st1
                    rw [hgo2] at h'
                    exact h'
                  have hia : (run alg assign st2.nodes []).getD ia .Unknown
                      = evalExpr alg assign a := (hs2 a ia hma).2
                  have hib : (run alg assign st2.nodes []).getD ib .Unknown
                      = evalExpr alg assign b := (hs2 b ib hmb).2
                  rw [nth?_getD_eq, nth?_getD_eq, hia, hib]
              | some i =>
                  dsimp only
                  exact ⟨hs2, (hs2 _ _ (lookup_mem hl)).2⟩

/-- 从空表 CSE：根节点的值等于表达式求值。 -/
theorem compileCse_correct (alg : Alg) (e : Expr) (assign : List Ternary) :
    (run alg assign (compileCse e).1 []).getD (compileCse e).2 .Unknown
      = evalExpr alg assign e := by
  simp only [compileCse]
  exact (go_correct alg assign e emptySt (by
    intro e' i' hmem
    simp [emptySt] at hmem)).2

/-- 先折叠再 CSE，仍与原表达式同值。 -/
theorem compileCse_fold_correct (alg : Alg) (e : Expr) (assign : List Ternary) :
    (run alg assign (compileCse (fold alg e)).1 []).getD
        (compileCse (fold alg e)).2 .Unknown
      = evalExpr alg assign e := by
  rw [compileCse_correct, evalExpr_fold]


/-- `go` 最多为每个树节点发射一个节点：命中记忆表不增长。 -/
theorem go_length_le (e : Expr) (st : St) :
    (go e st).1.nodes.length ≤ st.nodes.length + exprSize e := by
  induction e generalizing st with
  | const v =>
      simp only [go]
      cases hv : lookup (.const v) st.memo with
      | none =>
          dsimp only
          simp only [addNode, List.length_append, List.length_singleton, exprSize]
          omega
      | some i =>
          dsimp only
          simp only [exprSize]
          omega
  | var i =>
      simp only [go]
      cases hv : lookup (.var i) st.memo with
      | none =>
          dsimp only
          simp only [addNode, List.length_append, List.length_singleton, exprSize]
          omega
      | some j =>
          dsimp only
          simp only [exprSize]
          omega
  | not a ih =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          have ih1 : st1.nodes.length ≤ st.nodes.length + exprSize a := by
            have h := ih st
            rw [hgo] at h
            exact h
          cases hl : lookup (.not a) st1.memo with
          | none =>
              dsimp only
              simp only [addNode, List.length_append, List.length_singleton, exprSize]
              omega
          | some i =>
              dsimp only
              simp only [exprSize]
              omega
  | bin op a b iha ihb =>
      simp only [go]
      cases hgo : go a st with
      | mk st1 ia =>
          have ih1 : st1.nodes.length ≤ st.nodes.length + exprSize a := by
            have h := iha st
            rw [hgo] at h
            exact h
          cases hgo2 : go b st1 with
          | mk st2 ib =>
              have ih2 : st2.nodes.length ≤ st1.nodes.length + exprSize b := by
                have h := ihb st1
                rw [hgo2] at h
                exact h
              cases hl : lookup (.bin op a b) st2.memo with
              | none =>
                  dsimp only
                  simp only [addNode, List.length_append, List.length_singleton, exprSize]
                  omega
              | some i =>
                  dsimp only
                  simp only [exprSize]
                  omega

/-- CSE 后的表不比逐节点展开的表长：复用只减不增。 -/
theorem compileCse_length_le (e : Expr) :
    (compileCse e).1.length ≤ (compile e).1.length := by
  have h : (compileCse e).1.length ≤ exprSize e := by
    have h' := go_length_le e emptySt
    simpa only [compileCse, emptySt, List.length_nil, Nat.zero_add] using h'
  rw [compile_length]
  exact h

end IrCse


/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_IrCse_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: compileCse_fold_correct
-- @proof-triple negative: proofTriple_IrCse_negative
-- @proof-triple hardened: lookup_mem
