/-
trit-formal / DratCert.lean

`trit-sat` UNSAT 证书检查器（`crates/trit-sat/src/cert.rs`）的 Lean 语义模型：

- `Lit` / `Clause` / `Cnf`：有符号文字（变量下标从 0 开始）、子句、CNF；
- `Lit.eval` / `Clause.Satisfied` / `Cnf.Sat` / `Cnf.Unsat`：完整赋值的真值语义；
- `Lit.evalPartial` / `Clause.UnitUnder` / `Clause.FalseUnder` / `Propagates`：
  部分赋值上的单位传播（对应 `cert.rs::rup_conflict` 的传播关系）；
- `RupRefutes F C`：`F` 加上 `¬C` 作种子后单位传播到冲突（对应 RUP 判定）；
- `Cnf.RatOk F C`：非空子句 `C = p :: rest` 对每个含 `¬p` 的活跃子句，
  消解子句 `rest ++ D.filter (· ≠ ¬p)` 都满足 RUP（对应 `cert.rs::rat_ok`）；
- `ProofStep` / `CheckOK`：逐条核对添加（空子句、重言式、RUP、RAT）与删除步骤，
  初始/末尾根层冲突接受、空子句提前接受均与 `verify_drat` 的控制流一致。

主定理
------
- `rupRefutes_sound`：`RupRefutes F C → Cnf.Entails F C`（RUP 推出蕴含）；
- `sat_cons_of_rat`：若 `RatOk F C`，任何满足 `F` 且证伪 `C` 的赋值都能翻转主元
  变量得到满足 `C :: F` 的赋值（RAT 保可满足性）；
- `checkOK_sound`：**只要证书被检查器接受（`CheckOK F steps`），活跃 CNF `F`
  就不可满足**；逐条步骤保持 `Unsat F → Unsat F₀` 的不变式。

边界：模型层；不建模 DRAT 文本解析、CNF 初始化归一化（重复文字去重与初始重言式丢弃）、
`i32` / 变量越界检查、步骤与字面量预算、哈希出现表与带队列的 `rup_conflict` 实现优化，
也不建模 RAT 消解子句是否先去重。
这些由 `crates/trit-sat/tests/lean_unsat_anchor.rs` 对真实 `verify_drat` 的向量对拍
与 Rust 侧检查器测试覆盖；本文件证明的是规则语义，不声称 Rust 代码 refinement。
-/

import Init.Data.List.Basic
import Init.Data.List.Erase
import Init.Data.Option.Basic

namespace DratCert

/-- 有符号文字：变量下标从 0 开始，`pos = true` 表示正文字。 -/
structure Lit where
  /-- 变量下标（从 0 开始）。 -/
  var : Nat
  /-- 极性：`true` 为正文字，`false` 为负文字。 -/
  pos : Bool
  deriving DecidableEq, Repr

namespace Lit

/-- 取反文字。 -/
def neg (l : Lit) : Lit := ⟨l.var, !l.pos⟩

@[simp] theorem neg_var (l : Lit) : l.neg.var = l.var := rfl

@[simp] theorem neg_pos (l : Lit) : l.neg.pos = !l.pos := rfl

@[simp] theorem neg_neg (l : Lit) : l.neg.neg = l := by
  rcases l with ⟨v, p⟩
  cases p <;> rfl

theorem neg_ne_self (l : Lit) : l.neg ≠ l := by
  intro h
  have hp := congrArg Lit.pos h
  simp at hp

/-- 同变量、但不是同一个文字，就只能是对偶文字。 -/
theorem eq_or_eq_neg_of_var_eq {p l : Lit} (h : l.var = p.var) :
    l = p ∨ l = p.neg := by
  rcases l with ⟨lv, lp⟩
  rcases p with ⟨pv, pp⟩
  simp only at h
  subst h
  cases lp <;> cases pp <;> simp [Lit.neg]

/-- 文字在完整赋值下的真值。 -/
def eval (a : Nat → Bool) (l : Lit) : Bool :=
  if l.pos then a l.var else !a l.var

@[simp] theorem eval_neg (a : Nat → Bool) (l : Lit) :
    l.neg.eval a = !l.eval a := by
  rcases l with ⟨v, p⟩
  cases p <;> simp [Lit.neg, Lit.eval]

theorem eval_eq_true_iff (a : Nat → Bool) (l : Lit) :
    l.eval a = true ↔ a l.var = l.pos := by
  rcases l with ⟨v, p⟩
  cases p <;> simp [Lit.eval]

theorem eval_eq_false_iff (a : Nat → Bool) (l : Lit) :
    l.eval a = false ↔ a l.var = !l.pos := by
  rcases l with ⟨v, p⟩
  cases p <;> simp [Lit.eval]

/-- 在部分赋值下的三态真值：未赋值返回 `none`，已赋值返回 `some` 真值。 -/
def evalPartial (A : Nat → Option Bool) (l : Lit) : Option Bool :=
  match A l.var with
  | none => none
  | some b => some (if l.pos then b else !b)

@[simp] theorem evalPartial_none {A : Nat → Option Bool} {l : Lit}
    (h : A l.var = none) : l.evalPartial A = none := by
  simp [Lit.evalPartial, h]

@[simp] theorem evalPartial_some {A : Nat → Option Bool} {l : Lit} {b : Bool}
    (h : A l.var = some b) :
    l.evalPartial A = some (if l.pos then b else !b) := by
  simp [Lit.evalPartial, h]

end Lit

/-- 子句：文字的列表（允许重复，语义按集合理解）。 -/
abbrev Clause := List Lit

/-- CNF：子句的列表。 -/
abbrev Cnf := List Clause

namespace Clause

/-- 完整赋值满足一个子句：存在文字为真。 -/
def Satisfied (a : Nat → Bool) (c : Clause) : Prop :=
  ∃ l ∈ c, l.eval a = true

/-- 完整赋值证伪一个子句：所有文字都为假。 -/
def Falsified (a : Nat → Bool) (c : Clause) : Prop :=
  ∀ l ∈ c, l.eval a = false

theorem falsified_iff_not_satisfied (a : Nat → Bool) (c : Clause) :
    c.Falsified a ↔ ¬ c.Satisfied a := by
  constructor
  · intro h hs
    rcases hs with ⟨l, hl, hv⟩
    have hf := h l hl
    rw [hf] at hv
    exact Bool.noConfusion hv
  · intro h l hl
    cases hv : l.eval a with
    | false => rfl
    | true => exact False.elim (h ⟨l, hl, hv⟩)

/-- 重言式子句：同时含某个文字及其对偶文字。 -/
def Tautology (c : Clause) : Prop :=
  ∃ l, l ∈ c ∧ l.neg ∈ c

/-- `cert.rs::same_clause` 的布尔版：长度相同且逐文字在对方中可查（忽略顺序）。 -/
def SameBool (a b : Clause) : Bool :=
  a.length == b.length && a.all (fun l => b.any (fun x => decide (x = l)))

theorem satisfied_of_tautology (a : Nat → Bool) {c : Clause}
    (h : c.Tautology) : c.Satisfied a := by
  rcases h with ⟨l, hl, hneg⟩
  cases hv : l.eval a with
  | true => exact ⟨l, hl, hv⟩
  | false =>
      refine ⟨l.neg, hneg, ?_⟩
      rw [Lit.eval_neg, hv]
      rfl

end Clause

namespace Cnf

/-- 完整赋值满足整个 CNF。 -/
def Sat (a : Nat → Bool) (F : Cnf) : Prop :=
  ∀ c ∈ F, c.Satisfied a

/-- CNF 不可满足。 -/
def Unsat (F : Cnf) : Prop :=
  ¬ ∃ a : Nat → Bool, F.Sat a

/-- `F` 蕴含子句 `C`：每个满足 `F` 的赋值都满足 `C`。 -/
def Entails (F : Cnf) (C : Clause) : Prop :=
  ∀ a : Nat → Bool, F.Sat a → C.Satisfied a

end Cnf

/-- 部分赋值：未赋值为 `none`，已赋值为 `some` 布尔值。 -/
abbrev Partial := Nat → Option Bool

/-- 在部分赋值中写入一个变量。 -/
def setVal (A : Partial) (v : Nat) (b : Bool) : Partial :=
  fun x => if x = v then some b else A x

@[simp] theorem setVal_same (A : Partial) (v : Nat) (b : Bool) :
    setVal A v b v = some b := by
  simp [setVal]

theorem setVal_ne (A : Partial) (v : Nat) (b : Bool) (x : Nat) (h : x ≠ v) :
    setVal A v b x = A x := by
  simp [setVal, h]

namespace Partial

/-- 完整赋值与部分赋值一致：部分赋值已确定的变量，完整赋值取相同值。 -/
def Agree (A : Partial) (a : Nat → Bool) : Prop :=
  ∀ v b, A v = some b → a v = b

end Partial

theorem agree_setVal {A : Partial} {a : Nat → Bool} {v : Nat} {b : Bool}
    (h : A.Agree a) (hv : a v = b) : (setVal A v b).Agree a := by
  intro x c hx
  by_cases hxv : x = v
  · subst x
    simp [setVal] at hx
    rw [← hx]
    exact hv
  · rw [setVal_ne A v b x hxv] at hx
    exact h x c hx

/-- 部分赋值下的文字值若为 `some b`，则任何一致的完整赋值也得到 `b`。 -/
theorem eval_eq_of_evalPartial_some {A : Partial} {a : Nat → Bool} {l : Lit} {b : Bool}
    (hA : A.Agree a) (h : l.evalPartial A = some b) : l.eval a = b := by
  unfold Lit.evalPartial at h
  cases hv : A l.var with
  | none => simp [hv] at h
  | some v =>
      simp [hv] at h
      subst h
      have hav : a l.var = v := hA l.var v hv
      cases hp : l.pos <;> simp [Lit.eval, hav, hp]

namespace Clause

/-- 部分赋值证伪子句：所有文字均已赋值为假。 -/
def FalseUnder (A : Partial) (c : Clause) : Prop :=
  ∀ l ∈ c, l.evalPartial A = some false

/-- `u` 是子句在部分赋值下的唯一未赋值文字，其余文字均为假。 -/
def UnitUnder (A : Partial) (c : Clause) (u : Lit) : Prop :=
  u ∈ c ∧ u.evalPartial A = none ∧
    ∀ l ∈ c, l ≠ u → l.evalPartial A = some false

end Clause

/-- 对活跃子句集 `F` 的单位传播关系（步数是任意有限步，非算法实现）。 -/
inductive Propagates (F : Cnf) : Partial → Partial → Prop where
  | refl (A : Partial) : Propagates F A A
  | unit {A A' : Partial} {c : Clause} {u : Lit}
      (hc : c ∈ F) (hu : c.UnitUnder A u)
      (hnext : Propagates F (setVal A u.var u.pos) A') : Propagates F A A'

/-- 传播一步仍与任何满足 `F` 的完整赋值一致。 -/
theorem unit_step_agree {F : Cnf} {a : Nat → Bool} {A : Partial} {c : Clause} {u : Lit}
    (hSat : F.Sat a) (hAgree : A.Agree a) (hc : c ∈ F) (hu : c.UnitUnder A u) :
    (setVal A u.var u.pos).Agree a := by
  apply agree_setVal hAgree
  rcases hSat c hc with ⟨l, hl, hlt⟩
  have hlu : l = u := by
    by_cases hne : l = u
    · exact hne
    · have hfalse : l.evalPartial A = some false := hu.2.2 l hl hne
      have hval := eval_eq_of_evalPartial_some hAgree hfalse
      rw [hval] at hlt
      exact False.elim (Bool.noConfusion hlt)
  subst hlu
  cases hp : l.pos <;> simp [Lit.eval, hp] at hlt ⊢
  · exact hlt
  · exact hlt

/-- 单位传播的任意有限步都保持与满足 `F` 的完整赋值一致。 -/
theorem propagates_agree {F : Cnf} {A A' : Partial} (h : Propagates F A A') :
    ∀ {a : Nat → Bool}, F.Sat a → A.Agree a → A'.Agree a := by
  induction h with
  | refl => intro a _ hg; exact hg
  | unit hc hu _ ih =>
      intro a hs hg
      exact ih hs (unit_step_agree hs hg hc hu)

namespace Cnf

/-- 当前活跃子句集在部分赋值下已经出现全假子句（单位传播冲突）。 -/
def UPConflict (F : Cnf) (A : Partial) : Prop :=
  ∃ c ∈ F, c.FalseUnder A

theorem not_sat_of_conflict {F : Cnf} {A : Partial} {a : Nat → Bool}
    (hConf : F.UPConflict A) (hAg : A.Agree a) : ¬ F.Sat a := by
  intro hsat
  rcases hConf with ⟨c, hc, hf⟩
  rcases hsat c hc with ⟨l, hl, hlt⟩
  have hfalse := eval_eq_of_evalPartial_some hAg (hf l hl)
  rw [hfalse] at hlt
  exact Bool.noConfusion hlt

end Cnf

/-- `A` 恰好是子句 `C` 取反后的部分赋值种子（未出现的变量保持 `none`）。 -/
def SeedAgrees (C : Clause) (A : Partial) : Prop :=
  (∀ l ∈ C, A l.var = some (!l.pos)) ∧
    (∀ v b, A v = some b → ∃ l ∈ C, l.var = v ∧ b = !l.pos)

theorem seedAgrees_agree {C : Clause} {A : Partial} {a : Nat → Bool}
    (hSeed : SeedAgrees C A) (hFalse : C.Falsified a) : A.Agree a := by
  intro v b hv
  rcases hSeed.2 v b hv with ⟨l, hl, hvar, hb⟩
  have hlf : l.eval a = false := hFalse l hl
  have ha : a l.var = !l.pos := (Lit.eval_eq_false_iff a l).mp hlf
  rw [← hvar, hb, ha]

/-- RUP 判定：`C` 是重言式，或在 `¬C` 的种子上单位传播到冲突。 -/
def RupRefutes (F : Cnf) (C : Clause) : Prop :=
  C.Tautology ∨
    ∃ A0 A : Partial, SeedAgrees C A0 ∧ Propagates F A0 A ∧ F.UPConflict A

/-- **RUP 的可靠性**：单位传播到冲突说明 `F` 蕴含 `C`。 -/
theorem rupRefutes_sound {F : Cnf} {C : Clause} (h : RupRefutes F C) :
    F.Entails C := by
  intro a hSat
  by_cases hC : C.Satisfied a
  · exact hC
  · have hFalse : C.Falsified a :=
      (Clause.falsified_iff_not_satisfied a C).mpr hC
    rcases h with hTaut | ⟨A0, A, hSeed, hProp, hConf⟩
    · exact False.elim (hC (Clause.satisfied_of_tautology a hTaut))
    · have hAg0 := seedAgrees_agree hSeed hFalse
      have hAgA := propagates_agree hProp hSat hAg0
      exact False.elim (Cnf.not_sat_of_conflict hConf hAgA hSat)

/-- 空子句不可被任何完整赋值满足；因此 `F` 蕴含空子句即 `F` 不可满足。 -/
theorem unsat_of_entails_empty {F : Cnf} (h : F.Entails []) : F.Unsat := by
  intro hs
  rcases hs with ⟨a, hSat⟩
  rcases h a hSat with ⟨l, hl, _⟩
  cases hl

namespace Cnf

/-- RAT 判定：`C = p :: rest`，对每个含 `¬p` 的活跃子句 `D`，
消解子句 `rest ++ D.filter (· ≠ ¬p)` 都满足 RUP。 -/
def RatOk (F : Cnf) : Clause → Prop
  | [] => False
  | p :: rest =>
      ∀ D ∈ F, p.neg ∈ D →
        RupRefutes F (rest ++ D.filter (fun l => l ≠ p.neg))

end Cnf

/-- 在完整赋值中写入一个变量。 -/
def setTotal (a : Nat → Bool) (v : Nat) (b : Bool) : Nat → Bool :=
  fun x => if x = v then b else a x

@[simp] theorem eval_setTotal_same (a : Nat → Bool) (p : Lit) :
    p.eval (setTotal a p.var p.pos) = true := by
  rcases p with ⟨v, hp⟩
  cases hp <;> simp [Lit.eval, setTotal]

theorem eval_setTotal_of_var_ne {a : Nat → Bool} {p l : Lit} (h : l.var ≠ p.var) :
    l.eval (setTotal a p.var p.pos) = l.eval a := by
  simp [Lit.eval, setTotal, h]

theorem eval_setTotal_of_var_eq {a : Nat → Bool} {p l : Lit} (h : l.var = p.var) :
    l.eval (setTotal a p.var p.pos) = (l.pos == p.pos) := by
  rcases l with ⟨lv, lp⟩
  rcases p with ⟨pv, pp⟩
  simp only at h
  subst h
  cases lp <;> cases pp <;> simp [Lit.eval, setTotal]

/-- **RAT 保可满足性**：若 `RatOk F C` 且某赋值满足 `F` 但证伪 `C`，
翻转 `C` 的主元变量可得到一个满足 `C :: F` 的赋值。 -/
theorem sat_cons_of_rat {F : Cnf} {C : Clause} {a : Nat → Bool}
    (hRat : F.RatOk C) (hSat : F.Sat a) (hFalse : C.Falsified a) :
    ∃ a' : Nat → Bool, Cnf.Sat a' (C :: F) := by
  cases C with
  | nil => exact False.elim hRat
  | cons p rest =>
      have hpFalse : p.eval a = false := by
        simpa using hFalse p (by simp)
      have hRestFalse : Clause.Falsified a rest := by
        intro l hl
        exact hFalse l (by simp [hl])
      let a' := setTotal a p.var p.pos
      refine ⟨a', ?_⟩
      intro E hE
      rcases List.mem_cons.mp hE with rfl | hEF
      · exact ⟨p, by simp, eval_setTotal_same a p⟩
      · by_cases hpE : p ∈ E
        · exact ⟨p, hpE, eval_setTotal_same a p⟩
        · by_cases hnegE : p.neg ∈ E
          · by_cases hOther : Clause.Satisfied a (E.filter (fun l => l ≠ p.neg))
            · rcases hOther with ⟨l, hl, hlt⟩
              rw [List.mem_filter] at hl
              rcases hl with ⟨hlE, hlne⟩
              have hlne' : l ≠ p.neg := of_decide_eq_true hlne
              have hlpne : l ≠ p := by
                intro heq
                subst l
                exact hpE hlE
              have hlvne : l.var ≠ p.var := by
                intro hv
                rcases Lit.eq_or_eq_neg_of_var_eq hv with h | h
                · exact hlpne h
                · exact hlne' h
              refine ⟨l, hlE, ?_⟩
              rw [eval_setTotal_of_var_ne hlvne]
              exact hlt
            · have hFilterFalse :
                  Clause.Falsified a (E.filter (fun l => l ≠ p.neg)) :=
                (Clause.falsified_iff_not_satisfied a _).mpr hOther
              have hResFalse :
                  Clause.Falsified a (rest ++ E.filter (fun l => l ≠ p.neg)) := by
                intro l hl
                rcases List.mem_append.mp hl with hlr | hlf
                · exact hRestFalse l hlr
                · exact hFilterFalse l hlf
              have hEnt := rupRefutes_sound (hRat E hEF hnegE)
              rcases hEnt a hSat with ⟨l, hl, htrue⟩
              have hfalse := hResFalse l hl
              rw [hfalse] at htrue
              exact False.elim (Bool.noConfusion htrue)
          · rcases hSat E hEF with ⟨l, hlE, hlt⟩
            have hlvne : l.var ≠ p.var := by
              intro hv
              rcases Lit.eq_or_eq_neg_of_var_eq hv with h | h
              · subst l
                exact hpE hlE
              · subst l
                exact hnegE hlE
            refine ⟨l, hlE, ?_⟩
            rw [eval_setTotal_of_var_ne hlvne]
            exact hlt

/-- 在 `C :: F` 不可满足时，RUP 蕴含关系反推 `F` 不可满足。 -/
theorem unsat_of_unsat_cons_of_rup {F : Cnf} {C : Clause}
    (hEnt : F.Entails C) (hUnsat : Cnf.Unsat (C :: F)) : F.Unsat := by
  intro hs
  rcases hs with ⟨a, hF⟩
  apply hUnsat
  refine ⟨a, ?_⟩
  intro E hE
  rcases List.mem_cons.mp hE with rfl | hEF
  · exact hEnt a hF
  · exact hF E hEF

/-- 在 `C :: F` 不可满足时，RAT 条件反推 `F` 不可满足。 -/
theorem unsat_of_unsat_cons_of_rat {F : Cnf} {C : Clause}
    (hRat : F.RatOk C) (hUnsat : Cnf.Unsat (C :: F)) : F.Unsat := by
  intro hs
  rcases hs with ⟨a, hF⟩
  by_cases hC : C.Satisfied a
  · apply hUnsat
    refine ⟨a, ?_⟩
    intro E hE
    rcases List.mem_cons.mp hE with rfl | hEF
    · exact hC
    · exact hF E hEF
  · have hFalse : C.Falsified a :=
      (Clause.falsified_iff_not_satisfied a C).mpr hC
    rcases sat_cons_of_rat hRat hF hFalse with ⟨a', hSat'⟩
    exact hUnsat ⟨a', hSat'⟩

/-- 删除一条子句（按 `cert.rs::same_clause` 的顺序无关比较，删去最前面一条相同子句）。 -/
def removeClause : Cnf → Clause → Cnf
  | [], _ => []
  | c :: rest, target =>
      if Clause.SameBool c target then rest else c :: removeClause rest target

theorem mem_of_mem_removeClause {F : Cnf} {C x : Clause}
    (h : x ∈ removeClause F C) : x ∈ F := by
  induction F with
  | nil => cases h
  | cons c rest ih =>
      simp only [removeClause] at h
      cases hb : Clause.SameBool c C with
      | true =>
          simp [hb] at h
          exact List.mem_cons_of_mem c h
      | false =>
          simp [hb] at h
          rcases h with rfl | hrest
          · exact List.mem_cons_self
          · exact List.mem_cons_of_mem c (ih hrest)

/-- 子集不可满足则超集也不可满足：撤销删除只能加强约束，不会造出假 UNSAT。 -/
theorem unsat_of_removeClause_unsat {F : Cnf} {C : Clause}
    (h : Cnf.Unsat (removeClause F C)) : Cnf.Unsat F := by
  intro hs
  rcases hs with ⟨a, hF⟩
  apply h
  refine ⟨a, ?_⟩
  intro x hx
  exact hF x (mem_of_mem_removeClause hx)

/-- DRAT 证明步骤：添加或删除一条子句。 -/
inductive ProofStep where
  /-- 添加一条子句；非空子句的第一个文字是 RAT 主元。 -/
  | add (c : Clause)
  /-- 删除一条子句；不存在时为空操作。 -/
  | delete (c : Clause)
  deriving DecidableEq, Repr

/-- 检查器接受关系：逐步镜像 `verify_drat` 的规则与提前接受分支。 -/
inductive CheckOK : Cnf → List ProofStep → Prop where
  /-- 初始根层单位传播冲突：与 `verify_drat` 进入步骤循环前的提前接受一致。 -/
  | init {F : Cnf} (steps : List ProofStep) (h : RupRefutes F []) : CheckOK F steps
  /-- 末尾根层单位传播冲突：接受。 -/
  | last {F : Cnf} (h : RupRefutes F []) : CheckOK F []
  /-- 添加空子句：只要当前活跃子句集已有根层 RUP 冲突就立即接受。 -/
  | addEmpty {F : Cnf} {rest : List ProofStep}
      (h : RupRefutes F []) : CheckOK F (.add [] :: rest)
  /-- 添加重言式：计为 RUP 通过但不变更活跃子句集。 -/
  | addTaut {F : Cnf} {C : Clause} {rest : List ProofStep}
      (hTaut : C.Tautology) (hrest : CheckOK F rest) :
      CheckOK F (.add C :: rest)
  /-- 添加 RUP 子句：并入活跃子句集后继续检查。 -/
  | addRup {F : Cnf} {C : Clause} {rest : List ProofStep}
      (hRup : RupRefutes F C) (hrest : CheckOK (C :: F) rest) :
      CheckOK F (.add C :: rest)
  /-- 添加 RAT 子句：并入活跃子句集后继续检查。 -/
  | addRat {F : Cnf} {C : Clause} {rest : List ProofStep}
      (hRat : F.RatOk C) (hrest : CheckOK (C :: F) rest) :
      CheckOK F (.add C :: rest)
  /-- 删除子句：从活跃子句集中删去最前面一条相同子句后继续检查。 -/
  | delete {F : Cnf} {C : Clause} {rest : List ProofStep}
      (hrest : CheckOK (removeClause F C) rest) :
      CheckOK F (.delete C :: rest)

/-- **检查器可靠性主定理**：只要 `CheckOK` 接受，活跃 CNF 就不可满足。 -/
theorem checkOK_sound {F : Cnf} {steps : List ProofStep}
    (h : CheckOK F steps) : Cnf.Unsat F := by
  induction h with
  | init _ hrup => exact unsat_of_entails_empty (rupRefutes_sound hrup)
  | last hrup => exact unsat_of_entails_empty (rupRefutes_sound hrup)
  | addEmpty hrup => exact unsat_of_entails_empty (rupRefutes_sound hrup)
  | addTaut _ _ ih => exact ih
  | addRup hrup _ ih =>
      exact unsat_of_unsat_cons_of_rup (rupRefutes_sound hrup) ih
  | addRat hrat _ ih => exact unsat_of_unsat_cons_of_rat hrat ih
  | delete _ ih => exact unsat_of_removeClause_unsat ih

/-- 反证锚点：去掉 RAT 消解子句 RUP 检查时，`{p} ⊢ ¬p` 的“RAT 步骤”不成立。 -/
theorem proofTriple_DratCert_negative :
    ∃ p : Lit, ¬ Cnf.RatOk [[p]] [p.neg] := by
  refine ⟨⟨0, true⟩, ?_⟩
  intro hRat
  have hRup : RupRefutes [[⟨0, true⟩]] [] := by
    have h := hRat [⟨0, true⟩] (by simp) (by simp)
    simpa using h
  have hEnt : Cnf.Entails [[⟨0, true⟩]] [] := rupRefutes_sound hRup
  have hSat : Cnf.Sat (fun _ => true) [[⟨0, true⟩]] := by
    intro c hc
    simp only [List.mem_singleton] at hc
    subst c
    exact ⟨⟨0, true⟩, by simp, by simp [Lit.eval]⟩
  rcases hEnt (fun _ => true) hSat with ⟨l, hl, _⟩
  cases hl

end DratCert

-- @proof-triple positive: checkOK_sound
-- @proof-triple negative: proofTriple_DratCert_negative
-- @proof-triple hardened: sat_cons_of_rat