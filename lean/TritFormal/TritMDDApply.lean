/-
trit-formal / TritMDDApply.lean

**三值 MDD 的 `apply` / `eval` 语义层**：在 `TritMDD.Tree` 上把
`crates/trit-mdd/src/mdd.rs::apply_rec` 的「按层取余因子 + `mk` 约简」写成递归，
证明它算的就是逐点二元运算，并且输出是规范树。

模型
----
- `cof t v`：取 `Tree (n+1)` 在当前变量取 `v` 时的余因子（`Tree n`）；
  `leaf` 不看变量、`skip` 直接下沉、`node` 按 `False / Unknown / True` 选孩子。
- `mk a b c`：`mdd.rs::mk` 的约简规则——三个孩子全同 ⇒ 该层退成 `skip`。
- `applyAux n op t s`：按层递归分解两个树，对三个余因子分别 `applyAux` 后用 `mk` 合并。
  这与 `apply_rec` 的同层/异层处理一致：较浅的树通过 `cof` 自动重复同一条分支。

已证
----
- `eval_cof`：余因子求值 = 补上当前变量后求值；
- `eval_apply`：**apply 正确性**：`(apply op t s).eval x = op (t.eval x) (s.eval x)`；
- `apply_eq_norm`：`apply op t s = norm (fun x => op (t.eval x) (s.eval x))` ——
  apply 的结果就是逐点运算的规范形（不依赖哈希 cons / 记忆化）；
- `isCanonical_apply`：`apply` 的输出是规范树；
- `apply_diff_eq_constFalse_iff`：`apply diffTernary t s = constFalse n ↔ ∀ x, t.eval x = s.eval x`
  —— `BinOp::Diff` 的「差集 = False」精确刻画逐点等价；
- `apply_diff_self_eq_constFalse`：同一棵树与自己 `Diff` 必得全 False。

边界：模型层；不建模 `mdd.rs` 的节点编号 / 哈希 cons / 节点预算 / 记忆化，
也不建模 radix-9 打包（`Packing::packed(..., 2)`）与 Rust 实现本身。
-/

import TritFormal.TritMDD
import Init.RCases
import Init.Data.Fin.Basic
import Init.Data.Nat.Lemmas
import Init.NotationExtra

namespace TritFormal
namespace TritMDD

/-- 取当前层的余因子：`Tree (n+1)` 在当前变量取值 `v` 后得到的 `Tree n`。 -/
def cof : {n : Nat} → Tree (n + 1) → Ternary → Tree n
  | _, .leaf v, _ => .leaf v
  | _, .skip t, _ => t
  | _, .node a b c, v =>
      match v with
      | .False => a
      | .Unknown => b
      | .True => c

/-- 余因子求值 = 在赋值最前面补上当前变量再求值。 -/
theorem eval_cof {n : Nat} (t : Tree (n + 1)) (v : Ternary)
    (y : Fin n → Ternary) :
    (cof t v).eval y = t.eval (cons v y) := by
  cases t with
  | leaf a => simp [cof, Tree.eval]
  | skip t => simp [cof, Tree.eval]
  | node a b c => cases v <;> simp [cof, Tree.eval]

/-- `mdd.rs::mk` 的约简：三个孩子全同 ⇒ 抹掉当前层（`skip`），否则三叉节点。 -/
def mk {n : Nat} (a b c : Tree n) : Tree (n + 1) :=
  if a = b ∧ b = c then .skip a else .node a b c

@[simp] theorem eval_mk_false {n : Nat} (a b c : Tree n) (y : Fin n → Ternary) :
    (mk a b c).eval (cons .False y) = a.eval y := by
  unfold mk
  by_cases h : a = b ∧ b = c <;> simp [h]

@[simp] theorem eval_mk_unknown {n : Nat} (a b c : Tree n) (y : Fin n → Ternary) :
    (mk a b c).eval (cons .Unknown y) = b.eval y := by
  unfold mk
  by_cases h : a = b ∧ b = c <;> simp [h]

@[simp] theorem eval_mk_true {n : Nat} (a b c : Tree n) (y : Fin n → Ternary) :
    (mk a b c).eval (cons .True y) = c.eval y := by
  unfold mk
  by_cases h : a = b ∧ b = c <;> simp [h]

/-- 按层递归的 `apply`：结构递归在变量层数 `n` 上，不依赖记忆化表。 -/
def applyAux : (n : Nat) → (Ternary → Ternary → Ternary) → Tree n → Tree n → Tree n
  | 0, op, .leaf a, .leaf b => .leaf (op a b)
  | n + 1, op, t, s =>
      mk
        (applyAux n op (cof t .False) (cof s .False))
        (applyAux n op (cof t .Unknown) (cof s .Unknown))
        (applyAux n op (cof t .True) (cof s .True))

/-- 两个 `Tree n` 的逐点二元运算（规范形）。 -/
def apply {n : Nat} (op : Ternary → Ternary → Ternary) (t s : Tree n) : Tree n :=
  applyAux n op t s

/-- **apply 正确性**：结果在任意赋值上等于对两个输入分别求值后再做 `op`。 -/
theorem eval_applyAux : (n : Nat) → (op : Ternary → Ternary → Ternary) →
    (t s : Tree n) → ∀ x,
      (applyAux n op t s).eval x = op (t.eval x) (s.eval x)
  | 0, op, .leaf a, .leaf b, _ => rfl
  | n + 1, op, t, s, x => by
      rw [applyAux]
      have hx : x = cons (x 0) (Tree.tail x) := (cons_head_tail x).symm
      rw [hx]
      cases hv : x 0 with
      | False =>
          simp only [eval_mk_false]
          rw [eval_applyAux n op (cof t .False) (cof s .False) (Tree.tail x)]
          rw [eval_cof, eval_cof]
      | Unknown =>
          simp only [eval_mk_unknown]
          rw [eval_applyAux n op (cof t .Unknown) (cof s .Unknown) (Tree.tail x)]
          rw [eval_cof, eval_cof]
      | True =>
          simp only [eval_mk_true]
          rw [eval_applyAux n op (cof t .True) (cof s .True) (Tree.tail x)]
          rw [eval_cof, eval_cof]

theorem eval_apply {n : Nat} (op : Ternary → Ternary → Ternary)
    (t s : Tree n) (x : Fin n → Ternary) :
    (apply op t s).eval x = op (t.eval x) (s.eval x) :=
  eval_applyAux n op t s x

/-- `mk` 保持规范性：三个孩子都是规范树 ⇒ 合并后的树也是规范树。 -/
theorem norm_mk_canonical {n : Nat} {a b c : Tree n}
    (ha : IsCanonical a) (hb : IsCanonical b) (hc : IsCanonical c) :
    IsCanonical (mk a b c) := by
  unfold IsCanonical
  have h0 : (fun y : Fin n → Ternary => (mk a b c).eval (cons .False y)) = a.eval := by
    funext y; exact eval_mk_false a b c y
  have h1 : (fun y : Fin n → Ternary => (mk a b c).eval (cons .Unknown y)) = b.eval := by
    funext y; exact eval_mk_unknown a b c y
  have h2 : (fun y : Fin n → Ternary => (mk a b c).eval (cons .True y)) = c.eval := by
    funext y; exact eval_mk_true a b c y
  have ha' : norm a.eval = a := ha
  have hb' : norm b.eval = b := hb
  have hc' : norm c.eval = c := hc
  simp only [norm, h0, h1, h2]
  rw [ha', hb', hc']
  unfold mk
  by_cases h : a = b ∧ b = c <;> simp [h]

/-- `apply` 的输出是规范树（与 `mdd.rs::apply` 的结论一致）。 -/
theorem isCanonical_applyAux : (n : Nat) → (op : Ternary → Ternary → Ternary) →
    (t s : Tree n) → IsCanonical (applyAux n op t s)
  | 0, op, .leaf a, .leaf b => by
      unfold IsCanonical applyAux
      simp [norm, Tree.eval]
  | n + 1, op, t, s => by
      rw [applyAux]
      exact norm_mk_canonical
        (isCanonical_applyAux n op (cof t .False) (cof s .False))
        (isCanonical_applyAux n op (cof t .Unknown) (cof s .Unknown))
        (isCanonical_applyAux n op (cof t .True) (cof s .True))

theorem isCanonical_apply {n : Nat} (op : Ternary → Ternary → Ternary)
    (t s : Tree n) : IsCanonical (apply op t s) :=
  isCanonical_applyAux n op t s

/-- `apply` 的结果就是逐点运算函数的规范形。 -/
theorem apply_eq_norm {n : Nat} (op : Ternary → Ternary → Ternary)
    (t s : Tree n) :
    apply op t s = norm (fun x => op (t.eval x) (s.eval x)) := by
  apply canonical_unique (isCanonical_apply op t s) (isCanonical_norm _)
  intro x
  rw [eval_apply, eval_norm]

/-- `BinOp::Diff` 的真值表：不相等给 `True`，相等给 `False`。 -/
def diffTernary (a b : Ternary) : Ternary :=
  if a = b then .False else .True

theorem diffTernary_eq_false_iff {a b : Ternary} :
    diffTernary a b = .False ↔ a = b := by
  unfold diffTernary
  by_cases h : a = b <;> simp [h]

/-- `n` 层变量上的常量 `False` 规范树。 -/
def constFalse (n : Nat) : Tree n :=
  norm (fun _ : Fin n → Ternary => Ternary.False)

theorem eval_constFalse (n : Nat) (x : Fin n → Ternary) :
    (constFalse n).eval x = Ternary.False := by
  unfold constFalse
  exact eval_norm (fun _ : Fin n → Ternary => Ternary.False) x

/-- **差集判等**：`apply Diff t s` 是常量 False ⇔ 两棵树逐点相同。 -/
theorem apply_diff_eq_constFalse_iff {n : Nat} (t s : Tree n) :
    apply diffTernary t s = constFalse n ↔ ∀ x, t.eval x = s.eval x := by
  unfold constFalse
  rw [apply_eq_norm, norm_eq_iff]
  constructor
  · intro h x
    exact diffTernary_eq_false_iff.mp (h x)
  · intro h x
    exact diffTernary_eq_false_iff.mpr (h x)

/-- 同一棵树与自己求 `Diff` 必得全 `False`。 -/
theorem apply_diff_self_eq_constFalse {n : Nat} (t : Tree n) :
    apply diffTernary t t = constFalse n :=
  (apply_diff_eq_constFalse_iff t t).mpr (fun _ => rfl)

theorem proofTriple_TritMDDApply_negative :
    diffTernary .False .True ≠ .False := by decide

end TritMDD
end TritFormal

-- @proof-triple positive: apply_eq_norm
-- @proof-triple negative: proofTriple_TritMDDApply_negative
-- @proof-triple hardened: apply_diff_eq_constFalse_iff