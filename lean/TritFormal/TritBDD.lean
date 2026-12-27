/-
trit-formal / TritBDD.lean

**二进制有序决策图（ROBDD）的模型层**：一层一个布尔变量、两路分支，
对应 `crates/trit-bdd/src/function.rs` 里「从真值表建规范 OBDD」以及
`biodivine_lib_bdd` 的 `mk` 约简规则（两个孩子全同 ⇒ 抹掉该层）。

模型
----
- `Tree n`：剩余 `n` 个布尔变量的有序二叉决策树。
  - `leaf b`：与剩余变量无关的布尔常量；
  - `node a b`：看当前变量 `x 0`，`false / true` 分别走 `a / b`；
  - `skip t`：这一层变量不参与（`x 0` 随便取，都读 `t`）。
- `Tree.eval t x`：把赋值 `x : Fin n → Bool` 喂进树，读回 `Bool`。
- `norm f`：按余因子自底向上建规范形：两个余因子同形 ⇒ `skip`，否则 `node`。
- `applyAux n op t s`：按层取余因子 + `mk` 约简的逐点二元运算，对应 BDD `apply`。

已证
----
- `eval_norm` / `norm_congr` / `norm_eq_iff`：规范形算的就是 `f`，且
  `norm f = norm g ↔ ∀ x, f x = g x`；
- `canonical_unique`：固定变量序下，同一布尔函数只有一棵规范二叉决策树；
- `eval_apply`：**apply 正确性**：`(apply op t s).eval x = op (t.eval x) (s.eval x)`；
- `apply_eq_norm`：`apply op t s = norm (fun x => op (t.eval x) (s.eval x))`；
- `isCanonical_apply`：`apply` 的输出是规范树；
- `apply_diff_eq_constFalse_iff`：`apply diffBool t s = constFalse n ↔ ∀ x, t.eval x = s.eval x`
  —— BDD 判等走「差集是否为常量 False」的语义正确性。

边界：模型层；不建模 `biodivine_lib_bdd` 的节点编号 / 哈希表 / 引用计数 / 变量序
优化，也不把 `trit-bdd` 的双导轨编码搬进 Lean（不是精化证明）。
-/

import TritFormal.Trit
import Init.RCases
import Init.Data.Fin.Basic
import Init.Data.Nat.Lemmas
import Init.Data.Fin.Lemmas
import Init.NotationExtra

namespace TritFormal
namespace TritBDD

/-- 剩余 `n` 个布尔变量的有序二叉决策树。 -/
inductive Tree : Nat → Type where
  /-- 常量叶子：与剩余变量无关的布尔值。 -/
  | leaf {n : Nat} : Bool → Tree n
  /-- 分支节点：当前变量取 `false / true` 时分别走两个孩子。 -/
  | node {n : Nat} : Tree n → Tree n → Tree (n + 1)
  /-- 跳过当前变量：`x 0` 取什么都不看，往下读。 -/
  | skip {n : Nat} : Tree n → Tree (n + 1)
  deriving DecidableEq

/-- 在赋值最前面补一个布尔值（当前变量的值）。 -/
def cons {n : Nat} (v : Bool) (x : Fin n → Bool) : Fin (n + 1) → Bool :=
  Fin.cases v x

@[simp] theorem cons_zero {n : Nat} (v : Bool) (x : Fin n → Bool) :
    cons v x 0 = v := by
  simp [cons]

@[simp] theorem cons_succ {n : Nat} (v : Bool) (x : Fin n → Bool) (i : Fin n) :
    cons v x i.succ = x i := by
  simp [cons]

namespace Tree

/-- 赋值 `x` 去掉第一个变量留下的余赋值。 -/
def tail {n : Nat} (x : Fin (n + 1) → Bool) : Fin n → Bool :=
  fun i => x i.succ

/-- 求值：按当前变量的布尔值走分支；`skip` 不看当前变量。 -/
def eval : {n : Nat} → Tree n → (Fin n → Bool) → Bool
  | _, .leaf v, _ => v
  | _, .skip t, x => eval t (tail x)
  | _ + 1, .node a b, x =>
      match x 0 with
      | false => eval a (tail x)
      | true => eval b (tail x)

@[simp] theorem eval_leaf {n : Nat} (v : Bool) (x : Fin n → Bool) :
    (Tree.leaf v : Tree n).eval x = v := rfl

@[simp] theorem eval_skip {n : Nat} (t : Tree n) (x : Fin (n + 1) → Bool) :
    (Tree.skip t).eval x = t.eval (tail x) := rfl

@[simp] theorem eval_node_false {n : Nat} (a b : Tree n)
    (x : Fin (n + 1) → Bool) (h : x 0 = false) :
    (Tree.node a b).eval x = a.eval (tail x) := by
  simp [eval, h]

@[simp] theorem eval_node_true {n : Nat} (a b : Tree n)
    (x : Fin (n + 1) → Bool) (h : x 0 = true) :
    (Tree.node a b).eval x = b.eval (tail x) := by
  simp [eval, h]

end Tree

/-- 赋值可以拆回「头 + 尾」：`cons (x 0) (tail x) = x`。 -/
theorem cons_head_tail {n : Nat} (x : Fin (n + 1) → Bool) :
    cons (x 0) (Tree.tail x) = x := by
  funext i
  refine Fin.cases ?_ ?_ i
  · simp
  · intro j
    simp [Tree.tail]

@[simp] theorem tail_cons {n : Nat} (v : Bool) (x : Fin n → Bool) :
    Tree.tail (cons v x) = x := by
  funext i
  simp [Tree.tail]

@[simp] theorem Tree.eval_node_cons_false {n : Nat} (a b : Tree n) (y : Fin n → Bool) :
    (Tree.node a b).eval (cons false y) = a.eval y := by
  simp [eval]

@[simp] theorem Tree.eval_node_cons_true {n : Nat} (a b : Tree n) (y : Fin n → Bool) :
    (Tree.node a b).eval (cons true y) = b.eval y := by
  simp [eval]

/-- 规范形：两个余因子的规范形相同 ⇒ 跳过这一层，否则二叉节点。 -/
def norm : {n : Nat} → ((Fin n → Bool) → Bool) → Tree n
  | 0, f => Tree.leaf (f Fin.elim0)
  | _ + 1, f =>
      let c0 := norm (fun y => f (cons false y))
      let c1 := norm (fun y => f (cons true y))
      if c0 = c1 then Tree.skip c0 else Tree.node c0 c1

/-- 规范形正确性（语义层）：`norm f` 算的就是 `f`。 -/
theorem eval_norm : {n : Nat} → (f : (Fin n → Bool) → Bool) →
    ∀ x : Fin n → Bool, (norm f).eval x = f x
  | 0, f, x => by
      simp only [norm, Tree.eval_leaf]
      have hx : x = Fin.elim0 := by funext i; exact Fin.elim0 i
      rw [hx]
  | n + 1, f, x => by
      simp only [norm]
      by_cases h : norm (fun y => f (cons false y)) = norm (fun y => f (cons true y))
      · rw [ite_eq_left h]
        simp only [Tree.eval_skip]
        have h01 : ∀ y, f (cons false y) = f (cons true y) := by
          intro y
          have e := eval_norm (fun y => f (cons false y)) y
          have e' := eval_norm (fun y => f (cons true y)) y
          rw [← e, ← e', h]
        have hx0 : f (cons (x 0) (Tree.tail x)) = f (cons false (Tree.tail x)) := by
          cases hxx : x 0 with
          | false => rfl
          | true => exact (h01 (Tree.tail x)).symm
        have hsz : f (cons (x 0) (Tree.tail x)) = f x := congrArg f (cons_head_tail x)
        rw [eval_norm (fun y => f (cons false y)) (Tree.tail x)]
        exact hx0.symm.trans hsz
      · rw [ite_eq_right h]
        have hsz : f (cons (x 0) (Tree.tail x)) = f x := congrArg f (cons_head_tail x)
        cases hx : x 0 with
        | false =>
            simp only [Tree.eval_node_false _ _ x hx]
            rw [eval_norm (fun y => f (cons false y)) (Tree.tail x), ← hsz, hx]
        | true =>
            simp only [Tree.eval_node_true _ _ x hx]
            rw [eval_norm (fun y => f (cons true y)) (Tree.tail x), ← hsz, hx]

/-- 逐点相等的布尔函数，规范形相同。 -/
theorem norm_congr : {n : Nat} → {f g : (Fin n → Bool) → Bool} →
    (∀ x, f x = g x) → norm f = norm g
  | 0, f, g, h => by
      simp only [norm]
      rw [h Fin.elim0]
  | n + 1, f, g, h => by
      simp only [norm]
      have h0 : norm (fun y => f (cons false y)) = norm (fun y => g (cons false y)) :=
        norm_congr (f := fun y => f (cons false y)) (g := fun y => g (cons false y))
          (fun y => h (cons false y))
      have h1 : norm (fun y => f (cons true y)) = norm (fun y => g (cons true y)) :=
        norm_congr (f := fun y => f (cons true y)) (g := fun y => g (cons true y))
          (fun y => h (cons true y))
      rw [h0, h1]

/-- **规范形刻画函数**：两个规范形相等 ⇔ 两个布尔函数逐点相等。 -/
theorem norm_eq_iff {n : Nat} (f g : (Fin n → Bool) → Bool) :
    norm f = norm g ↔ ∀ x, f x = g x := by
  constructor
  · intro h x
    rw [← eval_norm f x, ← eval_norm g x, h]
  · intro h
    exact norm_congr h

/-- 一个树是**规范的**：它就是自己语义的规范形。 -/
def IsCanonical {n : Nat} (t : Tree n) : Prop := norm t.eval = t

theorem isCanonical_norm {n : Nat} (f : (Fin n → Bool) → Bool) :
    IsCanonical (norm f) :=
  norm_congr (fun x => eval_norm f x)

/-- **唯一性**：同一布尔语义的两棵规范树相等（固定变量序下只有一棵 ROBDD）。 -/
theorem canonical_unique {n : Nat} {t s : Tree n} (ht : IsCanonical t) (hs : IsCanonical s)
    (h : ∀ x, t.eval x = s.eval x) : t = s := by
  have hn : norm t.eval = norm s.eval := norm_congr h
  exact ht.symm.trans (hn.trans hs)

/-- 取当前层的余因子：`Tree (n+1)` 在当前变量取 `v` 后得到的 `Tree n`。 -/
def cof : {n : Nat} → Tree (n + 1) → Bool → Tree n
  | _, .leaf v, _ => .leaf v
  | _, .skip t, _ => t
  | _, .node a _, false => a
  | _, .node _ b, true => b

/-- 余因子求值 = 在赋值最前面补上当前变量再求值。 -/
theorem eval_cof {n : Nat} (t : Tree (n + 1)) (v : Bool)
    (y : Fin n → Bool) :
    (cof t v).eval y = t.eval (cons v y) := by
  cases t with
  | leaf a => simp [cof, Tree.eval]
  | skip t => simp [cof, Tree.eval]
  | node a b => cases v <;> simp [cof, Tree.eval]

/-- `mk` 约简：两个孩子全同 ⇒ 抹掉当前层（`skip`），否则二叉节点。 -/
def mk {n : Nat} (a b : Tree n) : Tree (n + 1) :=
  if a = b then .skip a else .node a b

@[simp] theorem eval_mk_false {n : Nat} (a b : Tree n) (y : Fin n → Bool) :
    (mk a b).eval (cons false y) = a.eval y := by
  unfold mk
  by_cases h : a = b <;> simp [h]

@[simp] theorem eval_mk_true {n : Nat} (a b : Tree n) (y : Fin n → Bool) :
    (mk a b).eval (cons true y) = b.eval y := by
  unfold mk
  by_cases h : a = b <;> simp [h]

/-- 按层递归的 `apply`：结构递归在变量层数 `n` 上，不依赖记忆化表。 -/
def applyAux : (n : Nat) → (Bool → Bool → Bool) → Tree n → Tree n → Tree n
  | 0, op, .leaf a, .leaf b => .leaf (op a b)
  | n + 1, op, t, s =>
      mk
        (applyAux n op (cof t false) (cof s false))
        (applyAux n op (cof t true) (cof s true))

/-- 两个 `Tree n` 的逐点布尔二元运算（规范形）。 -/
def apply {n : Nat} (op : Bool → Bool → Bool) (t s : Tree n) : Tree n :=
  applyAux n op t s

/-- **apply 正确性**：结果在任意赋值上等于对两个输入分别求值后再做 `op`。 -/
theorem eval_applyAux : (n : Nat) → (op : Bool → Bool → Bool) →
    (t s : Tree n) → ∀ x,
      (applyAux n op t s).eval x = op (t.eval x) (s.eval x)
  | 0, op, .leaf a, .leaf b, _ => rfl
  | n + 1, op, t, s, x => by
      rw [applyAux]
      have hx : x = cons (x 0) (Tree.tail x) := (cons_head_tail x).symm
      rw [hx]
      cases hv : x 0 with
      | false =>
          simp only [eval_mk_false]
          rw [eval_applyAux n op (cof t false) (cof s false) (Tree.tail x)]
          rw [eval_cof, eval_cof]
      | true =>
          simp only [eval_mk_true]
          rw [eval_applyAux n op (cof t true) (cof s true) (Tree.tail x)]
          rw [eval_cof, eval_cof]

theorem eval_apply {n : Nat} (op : Bool → Bool → Bool)
    (t s : Tree n) (x : Fin n → Bool) :
    (apply op t s).eval x = op (t.eval x) (s.eval x) :=
  eval_applyAux n op t s x

/-- `mk` 保持规范性：两个孩子都是规范树 ⇒ 合并后的树也是规范树。 -/
theorem norm_mk_canonical {n : Nat} {a b : Tree n}
    (ha : IsCanonical a) (hb : IsCanonical b) :
    IsCanonical (mk a b) := by
  unfold IsCanonical
  have h0 : (fun y : Fin n → Bool => (mk a b).eval (cons false y)) = a.eval := by
    funext y; exact eval_mk_false a b y
  have h1 : (fun y : Fin n → Bool => (mk a b).eval (cons true y)) = b.eval := by
    funext y; exact eval_mk_true a b y
  have ha' : norm a.eval = a := ha
  have hb' : norm b.eval = b := hb
  simp only [norm, h0, h1]
  rw [ha', hb']
  unfold mk
  by_cases h : a = b <;> simp [h]

/-- `apply` 的输出是规范树。 -/
theorem isCanonical_applyAux : (n : Nat) → (op : Bool → Bool → Bool) →
    (t s : Tree n) → IsCanonical (applyAux n op t s)
  | 0, op, .leaf a, .leaf b => by
      unfold IsCanonical applyAux
      simp [norm, Tree.eval]
  | n + 1, op, t, s => by
      rw [applyAux]
      exact norm_mk_canonical
        (isCanonical_applyAux n op (cof t false) (cof s false))
        (isCanonical_applyAux n op (cof t true) (cof s true))

theorem isCanonical_apply {n : Nat} (op : Bool → Bool → Bool)
    (t s : Tree n) : IsCanonical (apply op t s) :=
  isCanonical_applyAux n op t s

/-- `apply` 的结果就是逐点运算函数的规范形。 -/
theorem apply_eq_norm {n : Nat} (op : Bool → Bool → Bool)
    (t s : Tree n) :
    apply op t s = norm (fun x => op (t.eval x) (s.eval x)) := by
  apply canonical_unique (isCanonical_apply op t s) (isCanonical_norm _)
  intro x
  rw [eval_apply, eval_norm]

/-- 差集真值表：不相等给 `true`，相等给 `false`。 -/
def diffBool (a b : Bool) : Bool :=
  if a = b then false else true

theorem diffBool_eq_false_iff {a b : Bool} :
    diffBool a b = false ↔ a = b := by
  unfold diffBool
  by_cases h : a = b <;> simp [h]

/-- `n` 层变量上的常量 `false` 规范树。 -/
def constFalse (n : Nat) : Tree n :=
  norm (fun _ : Fin n → Bool => false)

theorem eval_constFalse (n : Nat) (x : Fin n → Bool) :
    (constFalse n).eval x = false := by
  unfold constFalse
  exact eval_norm (fun _ : Fin n → Bool => false) x

/-- **差集判等**：`apply diffBool t s` 是常量 false ⇔ 两棵树逐点相同。 -/
theorem apply_diff_eq_constFalse_iff {n : Nat} (t s : Tree n) :
    apply diffBool t s = constFalse n ↔ ∀ x, t.eval x = s.eval x := by
  unfold constFalse
  rw [apply_eq_norm, norm_eq_iff]
  constructor
  · intro h x
    exact diffBool_eq_false_iff.mp (h x)
  · intro h x
    exact diffBool_eq_false_iff.mpr (h x)

/-- 同一棵树与自己求差必得全 `false`。 -/
theorem apply_diff_self_eq_constFalse {n : Nat} (t : Tree n) :
    apply diffBool t t = constFalse n :=
  (apply_diff_eq_constFalse_iff t t).mpr (fun _ => rfl)

theorem proofTriple_TritBDD_negative :
    diffBool true false ≠ false := by decide

end TritBDD
end TritFormal

-- @proof-triple positive: apply_eq_norm
-- @proof-triple negative: proofTriple_TritBDD_negative
-- @proof-triple hardened: apply_diff_eq_constFalse_iff