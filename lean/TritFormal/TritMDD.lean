/-
trit-formal / TritMDD.lean

**三值有序决策图（radix-3 MDD）的模型层**：一层一个 trit、三路分支，
对应 `crates/trit-mdd/src/mdd.rs` 的「多进制决策图」在 `Packing` 一层一个 trit
（层基数 3）时的特例，以及 `mk` 的约简规则「小孩全同则抹掉该层」。

模型
----
- `Tree n`：剩余 `n` 个 trit 变量的有序三叉决策树。
  - `leaf v`：与剩余变量无关的常量三值；
  - `node a b c`：看当前变量 `x 0`，`False / Unknown / True` 分别走 `a / b / c`；
  - `skip t`：这一层变量不参与（`x 0` 随便取，都读 `t`）。
- `Tree.eval t x`：把赋值 `x : Fin n → Ternary` 喂进树，读回三值。
- `norm f`：按余因子（cofactor）自底向上建的规范形：三个余因子同形 ⇒ `skip`，
  否则 `node`。

已证
----
- `eval_norm`：`eval (norm f) x = f x` —— 规范形算的就是 `f`；
- `norm_congr` / `norm_eq_iff`：**规范形刻画函数**：
  `norm f = norm g ↔ ∀ x, f x = g x`（逐点相等 ⇒ 同一棵树，同一棵树 ⇒ 逐点相等）；
- `norm_eval_norm`：规范形是规范形上的左逆（`norm (eval (norm f)) = norm f`）；
- `norm_node_self`：`mdd.rs::mk` 的约简规则——三个孩子全同 ⇒ 这一层被抹掉；
- `canonical_unique`：`norm (eval t) = t` 的树对同一函数唯一 —— **同一个三值函数
  在固定变量序下只有一棵规范三叉决策树**（`mdd.rs` 的 canonical 性的模型版）；
- `fullLeaves_eq`：满三叉决策树 `n` 层有 `3^n` 个叶子；
- `three_pow_lt_four_pow`：`n > 0 ⇒ 3^n < 4^n` —— 三层原生 `3^n` 个叶子，双轨
  （2 bit/trit）是 `4^n` 个码字（含 `4^n - 3^n` 个非法态）；
- `two_trit_level`：`(3 ^ 2) ^ k = 3 ^ (2 * k)`：一层装两个 trit（层基数 9）与
  两层 radix-3 的状态数相同（`domain.rs` 混进制打包的算术）。

边界：模型层；不建模 `mdd.rs` 的哈希 cons / 节点编号 / 节点预算 / `apply` 的
记忆化，也不把 `trit-mdd` 或 `trit-bdd` 的 Rust 实现搬进 Lean（不是精化证明）。
-/

import TritFormal.Trit
import Init.RCases
import Init.Data.Fin.Basic
import Init.Data.Nat.Lemmas
import Init.NotationExtra
import Init.Data.Fin.Lemmas

namespace TritFormal
namespace TritMDD

/-- 剩余 `n` 个 trit 变量的有序三叉决策树。 -/
inductive Tree : Nat → Type where
  /-- 常量叶子：与剩余变量无关的三值。 -/
  | leaf {n : Nat} : Ternary → Tree n
  /-- 分支节点：当前变量取 `False / Unknown / True` 时走第 0 / 1 / 2 个孩子。 -/
  | node {n : Nat} : Tree n → Tree n → Tree n → Tree (n + 1)
  /-- 跳过当前变量：`x 0` 取什么都不看，往下读。 -/
  | skip {n : Nat} : Tree n → Tree (n + 1)
  deriving DecidableEq

/-- 在赋值最前面补一个 trit（当前变量的值）。 -/
def cons {n : Nat} (v : Ternary) (x : Fin n → Ternary) : Fin (n + 1) → Ternary :=
  Fin.cases v x

@[simp] theorem cons_zero {n : Nat} (v : Ternary) (x : Fin n → Ternary) :
    cons v x 0 = v := by
  simp [cons]

@[simp] theorem cons_succ {n : Nat} (v : Ternary) (x : Fin n → Ternary) (i : Fin n) :
    cons v x i.succ = x i := by
  simp [cons]

namespace Tree

/-- 赋值 `x` 去掉第一个变量留下的余赋值。 -/
def tail {n : Nat} (x : Fin (n + 1) → Ternary) : Fin n → Ternary :=
  fun i => x i.succ

/-- 求值：按当前变量的三值走三叉分支；`skip` 不看当前变量。 -/
def eval : {n : Nat} → Tree n → (Fin n → Ternary) → Ternary
  | _, .leaf v, _ => v
  | _, .skip t, x => eval t (tail x)
  | _ + 1, .node a b c, x =>
      match x 0 with
      | .False => eval a (tail x)
      | .Unknown => eval b (tail x)
      | .True => eval c (tail x)

@[simp] theorem eval_leaf {n : Nat} (v : Ternary) (x : Fin n → Ternary) :
    (Tree.leaf v : Tree n).eval x = v := rfl

@[simp] theorem eval_skip {n : Nat} (t : Tree n) (x : Fin (n + 1) → Ternary) :
    (Tree.skip t).eval x = t.eval (tail x) := rfl

@[simp] theorem eval_node_false {n : Nat} (a b c : Tree n)
    (x : Fin (n + 1) → Ternary) (h : x 0 = .False) :
    (Tree.node a b c).eval x = a.eval (tail x) := by
  simp [eval, h]

@[simp] theorem eval_node_unknown {n : Nat} (a b c : Tree n)
    (x : Fin (n + 1) → Ternary) (h : x 0 = .Unknown) :
    (Tree.node a b c).eval x = b.eval (tail x) := by
  simp [eval, h]

@[simp] theorem eval_node_true {n : Nat} (a b c : Tree n)
    (x : Fin (n + 1) → Ternary) (h : x 0 = .True) :
    (Tree.node a b c).eval x = c.eval (tail x) := by
  simp [eval, h]

end Tree

/-- 赋值可以拆回「头 + 尾」：`cons (x 0) (tail x) = x`。 -/
theorem cons_head_tail {n : Nat} (x : Fin (n + 1) → Ternary) :
    cons (x 0) (Tree.tail x) = x := by
  funext i
  refine Fin.cases ?_ ?_ i
  · simp
  · intro j
    simp [Tree.tail]

@[simp] theorem tail_cons {n : Nat} (v : Ternary) (x : Fin n → Ternary) :
    Tree.tail (cons v x) = x := by
  funext i
  simp [Tree.tail]


@[simp] theorem Tree.eval_node_cons_false {n : Nat} (a b c : Tree n) (y : Fin n → Ternary) :
    (Tree.node a b c).eval (cons .False y) = a.eval y := by
  simp [eval]

@[simp] theorem Tree.eval_node_cons_unknown {n : Nat} (a b c : Tree n) (y : Fin n → Ternary) :
    (Tree.node a b c).eval (cons .Unknown y) = b.eval y := by
  simp [eval]

@[simp] theorem Tree.eval_node_cons_true {n : Nat} (a b c : Tree n) (y : Fin n → Ternary) :
    (Tree.node a b c).eval (cons .True y) = c.eval y := by
  simp [eval]

/-- 规范形：三个余因子的规范形全同 ⇒ 跳过这一层，否则三叉节点。 -/
def norm : {n : Nat} → ((Fin n → Ternary) → Ternary) → Tree n
  | 0, f => Tree.leaf (f Fin.elim0)
  | _ + 1, f =>
      let c0 := norm (fun y => f (cons .False y))
      let c1 := norm (fun y => f (cons .Unknown y))
      let c2 := norm (fun y => f (cons .True y))
      if c0 = c1 ∧ c1 = c2 then Tree.skip c0 else Tree.node c0 c1 c2

/-- **约简**：根不为裸 `leaf`（`n ≥ 1` 时规范形只会是 `skip` 或 `node`），
`node` 的三个孩子不全同，且递归成立。`norm` 的输出自动满足它。 -/
def Reduced : {n : Nat} → Tree n → Prop
  | 0, .leaf _ => True
  | _ + 1, .leaf _ => False
  | _, .skip t => Reduced t
  | _, .node a b c => Reduced a ∧ Reduced b ∧ Reduced c ∧ ¬ (a = b ∧ b = c)

/-- `norm` 的输出是约简树。 -/
theorem reduced_norm : {n : Nat} → (f : (Fin n → Ternary) → Ternary) → Reduced (norm f)
  | 0, f => by simp [norm, Reduced]
  | n + 1, f => by
      simp only [norm]
      by_cases h : norm (fun y => f (cons .False y)) = norm (fun y => f (cons .Unknown y)) ∧
          norm (fun y => f (cons .Unknown y)) = norm (fun y => f (cons .True y))
      · rw [ite_eq_left h]
        exact reduced_norm (fun y => f (cons .False y))
      · rw [ite_eq_right h]
        exact ⟨reduced_norm (fun y => f (cons .False y)),
          reduced_norm (fun y => f (cons .Unknown y)),
          reduced_norm (fun y => f (cons .True y)), h⟩

/-- 约简树上 `norm` 是左逆：`norm (eval t) = t`。 -/
theorem norm_eval_of_reduced : {n : Nat} → (t : Tree n) → Reduced t → norm t.eval = t
  | 0, .leaf v, _ => by simp [norm, Tree.eval]
  | _ + 1, .leaf _, h => h.elim
  | n + 1, .skip t, h => by
      have ih := norm_eval_of_reduced t h
      have h0 : (fun y : Fin n → Ternary => (Tree.skip t).eval (cons .False y)) = t.eval := by
        funext y; simp [Tree.eval]
      have h1 : (fun y : Fin n → Ternary => (Tree.skip t).eval (cons .Unknown y)) = t.eval := by
        funext y; simp [Tree.eval]
      have h2 : (fun y : Fin n → Ternary => (Tree.skip t).eval (cons .True y)) = t.eval := by
        funext y; simp [Tree.eval]
      simp only [norm, h0, h1, h2]
      simp only [and_self, ite_true, ih]
  | n + 1, .node a b c, h => by
      obtain ⟨ha, hb, hc, hne⟩ := h
      have iha := norm_eval_of_reduced a ha
      have ihb := norm_eval_of_reduced b hb
      have ihc := norm_eval_of_reduced c hc
      have h0 : (fun y : Fin n → Ternary => (Tree.node a b c).eval (cons .False y)) = a.eval := by
        funext y; simp [Tree.eval]
      have h1 : (fun y : Fin n → Ternary => (Tree.node a b c).eval (cons .Unknown y)) = b.eval := by
        funext y; simp [Tree.eval]
      have h2 : (fun y : Fin n → Ternary => (Tree.node a b c).eval (cons .True y)) = c.eval := by
        funext y; simp [Tree.eval]
      have hcond : ¬ (norm a.eval = norm b.eval ∧ norm b.eval = norm c.eval) := by
        intro hh
        rw [iha, ihb, ihc] at hh
        exact hne hh
      simp only [norm, h0, h1, h2]
      rw [ite_eq_right hcond, iha, ihb, ihc]

/-- `mdd.rs::mk` 的约简规则：三个孩子全同 ⇒ 这一层被抹掉，规范形退到 `skip`。 -/
theorem norm_node_self {n : Nat} (a : Tree n) :
    norm (Tree.node a a a).eval = Tree.skip (norm a.eval) := by
  have h0 : (fun y : Fin n → Ternary => (Tree.node a a a).eval (cons .False y)) = a.eval := by
    funext y; exact Tree.eval_node_cons_false a a a y
  have h1 : (fun y : Fin n → Ternary => (Tree.node a a a).eval (cons .Unknown y)) = a.eval := by
    funext y; exact Tree.eval_node_cons_unknown a a a y
  have h2 : (fun y : Fin n → Ternary => (Tree.node a a a).eval (cons .True y)) = a.eval := by
    funext y; exact Tree.eval_node_cons_true a a a y
  simp only [norm, h0, h1, h2]
  simp

/-- 规范形正确性（语义层）：`norm f` 算的就是 `f`。 -/
theorem eval_norm : {n : Nat} → (f : (Fin n → Ternary) → Ternary) →
    ∀ x : Fin n → Ternary, (norm f).eval x = f x
  | 0, f, x => by
      simp only [norm, Tree.eval_leaf]
      have hx : x = Fin.elim0 := by funext i; exact Fin.elim0 i
      rw [hx]
  | n + 1, f, x => by
      simp only [norm]
      by_cases h : norm (fun y => f (cons .False y)) = norm (fun y => f (cons .Unknown y)) ∧
          norm (fun y => f (cons .Unknown y)) = norm (fun y => f (cons .True y))
      · rw [ite_eq_left h]
        simp only [Tree.eval_skip]
        -- 三个余因子逐点相等
        have h01 : ∀ y, f (cons .False y) = f (cons .Unknown y) := by
          intro y
          have e := eval_norm (fun y => f (cons .False y)) y
          have e' := eval_norm (fun y => f (cons .Unknown y)) y
          rw [← e, ← e', h.1]
        have h12 : ∀ y, f (cons .Unknown y) = f (cons .True y) := by
          intro y
          have e := eval_norm (fun y => f (cons .Unknown y)) y
          have e' := eval_norm (fun y => f (cons .True y)) y
          rw [← e, ← e', h.2]
        -- 当前值无论是哪个，余因子都一样
        have hx0 : f (cons (x 0) (Tree.tail x)) = f (cons .False (Tree.tail x)) := by
          cases hxx : x 0 with
          | False => rfl
          | Unknown => exact (h01 (Tree.tail x)).symm
          | True => exact (h12 (Tree.tail x)).symm.trans (h01 (Tree.tail x)).symm
        have hsz : f (cons (x 0) (Tree.tail x)) = f x := congrArg f (cons_head_tail x)
        rw [eval_norm (fun y => f (cons .False y)) (Tree.tail x)]
        exact hx0.symm.trans hsz
      · rw [ite_eq_right h]
        have hsz : f (cons (x 0) (Tree.tail x)) = f x := congrArg f (cons_head_tail x)
        cases hx : x 0 with
        | False =>
            simp only [Tree.eval_node_false _ _ _ x hx]
            rw [eval_norm (fun y => f (cons .False y)) (Tree.tail x), ← hsz, hx]
        | Unknown =>
            simp only [Tree.eval_node_unknown _ _ _ x hx]
            rw [eval_norm (fun y => f (cons .Unknown y)) (Tree.tail x), ← hsz, hx]
        | True =>
            simp only [Tree.eval_node_true _ _ _ x hx]
            rw [eval_norm (fun y => f (cons .True y)) (Tree.tail x), ← hsz, hx]

/-- 逐点相等的函数，规范形相同。 -/
theorem norm_congr : {n : Nat} → {f g : (Fin n → Ternary) → Ternary} →
    (∀ x, f x = g x) → norm f = norm g
  | 0, f, g, h => by
      simp only [norm]
      rw [h Fin.elim0]
  | n + 1, f, g, h => by
      simp only [norm]
      have h0 : norm (fun y => f (cons .False y)) = norm (fun y => g (cons .False y)) :=
        norm_congr (f := fun y => f (cons .False y)) (g := fun y => g (cons .False y))
          (fun y => h (cons .False y))
      have h1 : norm (fun y => f (cons .Unknown y)) = norm (fun y => g (cons .Unknown y)) :=
        norm_congr (f := fun y => f (cons .Unknown y)) (g := fun y => g (cons .Unknown y))
          (fun y => h (cons .Unknown y))
      have h2 : norm (fun y => f (cons .True y)) = norm (fun y => g (cons .True y)) :=
        norm_congr (f := fun y => f (cons .True y)) (g := fun y => g (cons .True y))
          (fun y => h (cons .True y))
      rw [h0, h1, h2]

/-- **规范形刻画函数**：两个规范形相等 ⇔ 两个函数逐点相等。 -/
theorem norm_eq_iff {n : Nat} (f g : (Fin n → Ternary) → Ternary) :
    norm f = norm g ↔ ∀ x, f x = g x := by
  constructor
  · intro h x
    rw [← eval_norm f x, ← eval_norm g x, h]
  · intro h
    exact norm_congr h

/-- 规范形是 `Tree` 上的左逆：对规范形 `t = norm f`，`norm (eval t) = t`。 -/
theorem norm_eval_norm {n : Nat} (f : (Fin n → Ternary) → Ternary) :
    norm (norm f).eval = norm f :=
  norm_congr (fun x => eval_norm f x)

/-- 一个树是**规范的**：它就是自己语义的规范形。 -/
def IsCanonical {n : Nat} (t : Tree n) : Prop := norm t.eval = t

theorem isCanonical_norm {n : Nat} (f : (Fin n → Ternary) → Ternary) :
    IsCanonical (norm f) := norm_eval_norm f

/-- **唯一性**：同一语义的两棵规范树相等（固定变量序 `Fin n` 下只有一棵规范树）。 -/
theorem canonical_unique {n : Nat} {t s : Tree n} (ht : IsCanonical t) (hs : IsCanonical s)
    (h : ∀ x, t.eval x = s.eval x) : t = s := by
  have hn : norm t.eval = norm s.eval := norm_congr h
  exact ht.symm.trans (hn.trans hs)

/-- 满三叉决策树的叶子数（每层都三分，不约简）：`n` 个 trit 就是 `3^n` 个叶子。 -/
def fullLeaves : Nat → Nat
  | 0 => 1
  | n + 1 => 3 * fullLeaves n

theorem fullLeaves_eq (n : Nat) : fullLeaves n = 3 ^ n := by
  induction n with
  | zero => rfl
  | succ k ih => rw [fullLeaves, ih, Nat.pow_succ, Nat.mul_comm]

/-- **约简树唯一性**：同一语义的两棵约简三叉决策树相等。 -/
theorem reduced_unique {n : Nat} {t s : Tree n} (ht : Reduced t) (hs : Reduced s)
    (h : ∀ x, t.eval x = s.eval x) : t = s := by
  rw [← norm_eval_of_reduced t ht, ← norm_eval_of_reduced s hs]
  exact norm_congr h

/-- 三值原生 vs 双轨：`n > 0` 时 `3^n < 4^n`。 -/
theorem three_pow_lt_four_pow (n : Nat) (h : 0 < n) : 3 ^ n < 4 ^ n := by
  have hn : n ≠ 0 := Nat.ne_of_gt h
  exact Nat.pow_lt_pow_left (by decide : 3 < 4) hn

/-- 双轨编码里非法的码字数（每 trit 4 个 2-bit 码字里只有 3 个合法）。 -/
def invalidCodes (n : Nat) : Nat := 4 ^ n - 3 ^ n

theorem invalidCodes_pos (n : Nat) (h : 0 < n) : 0 < invalidCodes n := by
  unfold invalidCodes
  exact Nat.sub_pos_of_lt (three_pow_lt_four_pow n h)

/-- 一层装两个 trit（层基数 9）与两层 radix-3 的状态数相同。 -/
theorem two_trit_level (k : Nat) : (3 ^ 2) ^ k = 3 ^ (2 * k) := by
  rw [Nat.pow_mul]

end TritMDD
end TritFormal

-- @proof-triple positive: norm_eq_iff
-- @proof-triple negative: eval_node_false
-- @proof-triple hardened: invalidCodes_pos
