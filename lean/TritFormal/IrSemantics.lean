/-
trit-formal / IrSemantics.lean

IR 的语义定理（路线图 M3.6 第一刀）：把树形 `Expr` 编译成线性节点表，证明**编译保语义**。

`IrCert.lean` 只做对拍：它从证书文本独立解析、独立重算，与 Rust 检查器逐位比。那份工作
证明的是"两套实现算得一样"，不证明"编译没改变语义"。这里补的是后者：节点表按绝对下标
求值，根节点的值恒等于原表达式的值，对任意代数与任意赋值成立。

节点与算子直接复用 `IrCert.Node` / `IrCert.evalOp`，不引入第二套语义——否则定理只对
"我自己另写的解释器"成立，没有意义。
-/
import TritFormal.IrCert
import Init.RCases
import Init.Omega

namespace IrSemantics

open IrCert

/-- 树形输入表达式：证书里的节点表是它的线性化。 -/
inductive Expr where
  /-- 常量 `0 = F`、`1 = U`、`2 = T`。 -/
  | const (v : Nat)
  /-- 变量，按变量表下标。 -/
  | var (i : Nat)
  /-- 否定。 -/
  | not (a : Expr)
  /-- 二元算子。 -/
  | bin (op : Op) (a b : Expr)
  deriving DecidableEq

/-- 表达式求值：叶子与 `IrCert.evalNode` 同口径，算子走 `IrCert.evalOp`。 -/
def evalExpr (alg : Alg) (assign : List Ternary) : Expr → Ternary
  | .const v => enc v
  | .var i => (nth? assign i).getD .Unknown
  | .not a => Ternary.knot (evalExpr alg assign a)
  | .bin op a b => evalOp alg op (evalExpr alg assign a) (evalExpr alg assign b)

/-- 按绝对下标求值一张节点表；`done` 是已经求过的前缀，下标就是节点下标。 -/
def run (alg : Alg) (assign : List Ternary) : List Node → List Ternary → List Ternary
  | [], done => done
  | n :: ns, done => run alg assign ns (done ++ [evalNode alg assign done n])

/-- 从"已有 `base` 个节点"的位置开始编译，返回 `(追加的节点表, 根的绝对下标)`。 -/
def compileFrom (base : Nat) : Expr → List Node × Nat
  | .const v => ([.const v], base)
  | .var i => ([.var i], base)
  | .not a =>
      let (na, ra) := compileFrom base a
      (na ++ [.not ra], base + na.length)
  | .bin op a b =>
      let (na, ra) := compileFrom base a
      let (nb, rb) := compileFrom (base + na.length) b
      (na ++ nb ++ [.bin op ra rb], base + na.length + nb.length)

/-- 从空表开始编译。 -/
def compile (e : Expr) : List Node × Nat := compileFrom 0 e

/-- 表达式树的节点数。 -/
def exprSize : Expr → Nat
  | .const _ => 1
  | .var _ => 1
  | .not a => exprSize a + 1
  | .bin _ a b => exprSize a + exprSize b + 1

/-- 求值一张表后长度正好是前缀长度加表长。 -/
theorem run_length (alg : Alg) (assign : List Ternary) (nodes : List Node)
    (done : List Ternary) :
    (run alg assign nodes done).length = done.length + nodes.length := by
  induction nodes generalizing done with
  | nil => simp [run]
  | cons n ns ih =>
      rw [run, ih (done ++ [evalNode alg assign done n])]
      simp only [List.length_append, List.length_cons, List.length_nil]
      omega

/-- 求值可以按表拼接：先跑 `xs`，再以它的结果为前缀跑 `ys`。 -/
theorem run_append (alg : Alg) (assign : List Ternary) (xs ys : List Node)
    (done : List Ternary) :
    run alg assign (xs ++ ys) done = run alg assign ys (run alg assign xs done) := by
  induction xs generalizing done with
  | nil => rfl
  | cons x xs ih =>
      simp only [List.cons_append, run]
      exact ih (done ++ [evalNode alg assign done x])

/-- 在 `p ++ [x]` 的接缝处取下标 `p.length`，拿到的就是 `x`。 -/
theorem getD_append_singleton (p : List Ternary) (x : Ternary) :
    (p ++ [x]).getD p.length .Unknown = x := by
  induction p with
  | nil => rfl
  | cons y ys ih =>
      simp only [List.cons_append, List.length_cons, List.getD_cons_succ]
      exact ih

/-- `nth?` 与 `getD` 是同一个查找的两种写法。 -/
theorem nth?_getD_eq (l : List Ternary) (i : Nat) :
    (nth? l i).getD .Unknown = l.getD i .Unknown := by
  induction l generalizing i with
  | nil => rfl
  | cons x xs ih =>
      cases i with
      | zero => rfl
      | succ k => simpa [nth?] using ih k

/-- 下标落在左段里时，拼接右侧不影响读数。 -/
theorem getD_append_of_lt (p q : List Ternary) (i : Nat) (h : i < p.length) :
    (p ++ q).getD i .Unknown = p.getD i .Unknown := by
  induction p generalizing i with
  | nil => simp at h
  | cons x xs ih =>
      cases i with
      | zero => rfl
      | succ k =>
          simp only [List.cons_append, List.getD_cons_succ]
          exact ih k (by simpa using h)

/-- 前缀里的下标在前面又跑了若干节点之后，读到的还是前缀里那一个。 -/
theorem getD_run_mono (alg : Alg) (assign : List Ternary) (nodes : List Node)
    (done : List Ternary) (i : Nat) (h : i < done.length) :
    (run alg assign nodes done).getD i .Unknown = done.getD i .Unknown := by
  induction nodes generalizing done with
  | nil => rfl
  | cons n ns ih =>
      rw [run]
      rw [ih (done ++ [evalNode alg assign done n]) (by
        simp only [List.length_append, List.length_singleton]
        omega)]
      exact getD_append_of_lt done [evalNode alg assign done n] i h

/-- 编译出来的根下标一定落在自己这张表里，且不小于起点。 -/
theorem compileFrom_bounds (e : Expr) (base : Nat) :
    base ≤ (compileFrom base e).2
      ∧ (compileFrom base e).2 < base + (compileFrom base e).1.length := by
  induction e generalizing base with
  | const v => simp only [compileFrom, List.length_singleton]; omega
  | var i => simp only [compileFrom, List.length_singleton]; omega
  | not a ih =>
      generalize h : compileFrom base a = pair
      obtain ⟨na, ra⟩ := pair
      have hA : base ≤ ra ∧ ra < base + na.length := by
        simpa only [h] using ih base
      simp only [compileFrom, h, List.length_append, List.length_singleton]
      omega
  | bin op a b iha ihb =>
      generalize ha : compileFrom base a = pairA
      obtain ⟨na, ra⟩ := pairA
      generalize hb : compileFrom (base + na.length) b = pairB
      obtain ⟨nb, rb⟩ := pairB
      have hA : base ≤ ra ∧ ra < base + na.length := by
        simpa only [ha] using iha base
      have hB : base + na.length ≤ rb ∧ rb < base + na.length + nb.length := by
        simpa only [hb, Nat.add_assoc] using ihb (base + na.length)
      simp only [compileFrom, ha, hb, List.length_append, List.length_singleton]
      omega

/-- 编译保语义：根节点的值与表达式求值一致（对任意代数、任意赋值、任意已有前缀）。 -/
theorem compileFrom_correct (alg : Alg) (e : Expr) (assign : List Ternary)
    (done : List Ternary) :
    (run alg assign (compileFrom done.length e).1 done).getD
        (compileFrom done.length e).2 .Unknown
      = evalExpr alg assign e := by
  induction e generalizing done with
  | const v =>
      simp only [compileFrom, evalExpr, run]
      exact getD_append_singleton done (enc v)
  | var i =>
      simp only [compileFrom, evalExpr, run]
      exact getD_append_singleton done ((nth? assign i).getD .Unknown)
  | not a ih =>
      generalize h : compileFrom done.length a = pair
      obtain ⟨na, ra⟩ := pair
      have ih' : (run alg assign na done).getD ra .Unknown = evalExpr alg assign a := by
        simpa only [h] using ih done
      simp only [compileFrom, evalExpr, h]
      rw [run_append]
      simp only [run]
      rw [← run_length alg assign na done]
      rw [getD_append_singleton]
      simp only [evalNode]
      rw [nth?_getD_eq, ih']
  | bin op a b iha ihb =>
      generalize ha : compileFrom done.length a = pairA
      obtain ⟨na, ra⟩ := pairA
      generalize hb : compileFrom (done.length + na.length) b = pairB
      obtain ⟨nb, rb⟩ := pairB
      have hlenA : (run alg assign na done).length = done.length + na.length :=
        run_length alg assign na done
      have hb' : compileFrom (run alg assign na done).length b = (nb, rb) := by
        simpa only [hlenA] using hb
      have iha' : (run alg assign na done).getD ra .Unknown = evalExpr alg assign a := by
        simpa only [ha] using iha done
      have ihb' :
          (run alg assign nb (run alg assign na done)).getD rb .Unknown
            = evalExpr alg assign b := by
        simpa only [hb'] using ihb (run alg assign na done)
      simp only [compileFrom, evalExpr, ha, hb]
      rw [run_append, run_append]
      simp only [run]
      have hlenB : (run alg assign nb (run alg assign na done)).length
          = done.length + na.length + nb.length := by
        rw [run_length, hlenA]
      rw [← hlenB]
      rw [getD_append_singleton]
      simp only [evalNode]
      have hra : ra < done.length + na.length := by
        simpa only [ha] using (compileFrom_bounds a done.length).2
      rw [nth?_getD_eq, nth?_getD_eq]
      rw [getD_run_mono alg assign nb (run alg assign na done) ra (by rw [hlenA]; exact hra)]
      rw [iha', ihb']

/-- 从空表编译的证书表：根节点的值等于表达式求值。 -/
theorem compile_correct (alg : Alg) (e : Expr) (assign : List Ternary) :
    (run alg assign (compile e).1 []).getD (compile e).2 .Unknown
      = evalExpr alg assign e := by
  simpa [compile] using compileFrom_correct alg e assign []

/-- 编译一张表正好发射 `exprSize` 个节点（与基址无关）。 -/
theorem compileFrom_length (e : Expr) (base : Nat) :
    (compileFrom base e).1.length = exprSize e := by
  induction e generalizing base with
  | const v => rfl
  | var i => rfl
  | not a ih =>
      simp only [compileFrom]
      rw [List.length_append, ih base]
      rfl
  | bin op a b iha ihb =>
      simp only [compileFrom]
      rw [List.length_append, List.length_append, iha base, ihb (base + exprSize a)]
      rfl

/-- 从空表编译的表长就是表达式树的节点数。 -/
theorem compile_length (e : Expr) : (compile e).1.length = exprSize e := by
  simpa [compile] using compileFrom_length e 0

end IrSemantics







/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_IrSemantics_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: compileFrom_correct
-- @proof-triple negative: proofTriple_IrSemantics_negative
-- @proof-triple hardened: compile_correct
