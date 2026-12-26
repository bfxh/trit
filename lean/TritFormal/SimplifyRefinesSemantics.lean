/-
trit-formal / SimplifyRefinesSemantics.lean

`SimplifyRefines` 的模型与结构重写语义保持层：与 Rust 化简器逐条对齐的结构重写模型
（`rewrite` / `simplifyWith`）、代数小引理，以及各重写规则与整棵递归重写
`evalExpr_rewrite` 的语义保持。主文件 `SimplifyRefines` 保留表达式大小不增与最终
refinement 结论。
-/

import TritFormal.Spec.SimplifySpec
import TritFormal.IrFold
import Init.Omega

namespace TritFormal
namespace SimplifyRefines

open Classical
open IrCert
open IrSemantics
open IrFold
open SimplifySpec

/-! ## 模型：与 Rust 化简器逐条对齐的结构重写 -/

/-- 是否为常量 `X`（编码 `1`）。 -/
def isUnknownC : Expr → Bool
  | .const v => v == 1
  | _ => false

/-- 是否为常量 `1`（真，编码 `2`）。 -/
def isConstTrue : Expr → Bool
  | .const v => v == 2
  | _ => false

/-- 是否为常量 `0`（假，编码 `0`）。 -/
def isConstFalse : Expr → Bool
  | .const v => v == 0
  | _ => false

/-- 确定的结构排序键（代替 Rust 的字符串 `to_infix` 键，只用于交换律规范化）。 -/
def exprKey : Expr → Nat
  | .const v => v
  | .var i => 3 + i
  | .not a => 2 * exprKey a + 1
  | .bin op a b =>
      let opTag :=
        match op with
        | .and => 0
        | .or => 1
        | .xor => 2
        | .implies => 3
        | .equiv => 4
      5 + opTag * 1000003 + exprKey a * 101 + exprKey b

/-- 交换律规范化：按键稳定排序。 -/
def ordered (a b : Expr) : Expr × Expr :=
  if exprKey b < exprKey a then (b, a) else (a, b)

/-- 否定重写：双否定消去、常量否定折叠。 -/
def rewriteNot (inner : Expr) : Expr :=
  match inner with
  | .not x => x
  | .const v => .const (code (Ternary.knot (enc v)))
  | _ => .not inner

/-- `x ∧ (x ∨ c) = x` 的吸收候选。 -/
def absorbAnd (x y : Expr) : Option Expr :=
  match y with
  | .bin .or p q => if p = x ∨ q = x then some x else none
  | _ => none

/-- `x ∨ (x ∧ c) = x` 的吸收候选。 -/
def absorbOr (x y : Expr) : Option Expr :=
  match y with
  | .bin .and p q => if p = x ∨ q = x then some x else none
  | _ => none

/-- `∧` 的重写规则（常量、毒值、单位元、幂等、吸收、交换律规范化）。 -/
def rewriteAnd (alg : Alg) (x y : Expr) : Expr :=
  match x, y with
  | .const a, .const b => .const (code (evalOp alg .and (enc a) (enc b)))
  | _, _ =>
      if alg = .b3 then
        if isUnknownC x || isUnknownC y then .const 1
        else if isConstTrue x then y
        else if isConstTrue y then x
        else
          let p := ordered x y
          .bin .and p.1 p.2
      else
        if isConstFalse x || isConstFalse y then .const 0
        else if isConstTrue x then y
        else if isConstTrue y then x
        else if x = y then x
        else
          match absorbAnd x y with
          | some r => r
          | none =>
              match absorbAnd y x with
              | some r => r
              | none =>
                  let p := ordered x y
                  .bin .and p.1 p.2

/-- `∨` 的重写规则（常量、毒值、单位元、幂等、吸收、交换律规范化）。 -/
def rewriteOr (alg : Alg) (x y : Expr) : Expr :=
  match x, y with
  | .const a, .const b => .const (code (evalOp alg .or (enc a) (enc b)))
  | _, _ =>
      if alg = .b3 then
        if isUnknownC x || isUnknownC y then .const 1
        else if isConstFalse x then y
        else if isConstFalse y then x
        else
          let p := ordered x y
          .bin .or p.1 p.2
      else
        if isConstTrue x || isConstTrue y then .const 2
        else if isConstFalse x then y
        else if isConstFalse y then x
        else if x = y then x
        else
          match absorbOr x y with
          | some r => r
          | none =>
              match absorbOr y x with
              | some r => r
              | none =>
                  let p := ordered x y
                  .bin .or p.1 p.2

/-- `⊕` 的重写规则（常量、未知传播、Ł3 的 `X ⊕ X = 1`、幂等、交换律规范化）。 -/
def rewriteXor (alg : Alg) (x y : Expr) : Expr :=
  match x, y with
  | .const a, .const b => .const (code (evalOp alg .xor (enc a) (enc b)))
  | _, _ =>
      match alg with
      | .l3 =>
          if isUnknownC x && isUnknownC y then .const 2
          else
            let p := ordered x y
            .bin .xor p.1 p.2
      | _ =>
          if isUnknownC x || isUnknownC y then .const 1
          else if x = y then x
          else
            let p := ordered x y
            .bin .xor p.1 p.2

/-- `⇒` 的重写规则（常量、K3/Ł3 的 `0 ⇒ b = 1`）。 -/
def rewriteImplies (alg : Alg) (x y : Expr) : Expr :=
  match x, y with
  | .const a, .const b => .const (code (evalOp alg .implies (enc a) (enc b)))
  | _, _ =>
      if alg = .b3 then .bin .implies x y
      else if isConstFalse x then .const 2
      else .bin .implies x y

/-- `≡` 的重写规则（常量、Ł3 的 `a ≡ a = 1`）。 -/
def rewriteEquiv (alg : Alg) (x y : Expr) : Expr :=
  match x, y with
  | .const a, .const b => .const (code (evalOp alg .equiv (enc a) (enc b)))
  | _, _ =>
      match alg with
      | .l3 => if x = y then .const 2 else .bin .equiv x y
      | _ => .bin .equiv x y

/-- 递归结构重写。 -/
def rewrite (alg : Alg) (opts : SimplifyOptions) : Expr → Expr
  | .const v => .const v
  | .var i => .var i
  | .not a => rewriteNot (rewrite alg opts a)
  | .bin op a b =>
      let x := rewrite alg opts a
      let y := rewrite alg opts b
      match op with
      | .and => rewriteAnd alg x y
      | .or => rewriteOr alg x y
      | .xor => rewriteXor alg x y
      | .implies =>
          match opts.expand_implies, alg with
          | true, .k3 => rewriteOr alg (.not x) y
          | _, _ => rewriteImplies alg x y
      | .equiv => rewriteEquiv alg x y

/-- 收集表达式出现的变量下标。 -/
def collectVars : Expr → List Nat → List Nat
  | .const _, acc => acc
  | .var i, acc => if i ∈ acc then acc else i :: acc
  | .not a, acc => collectVars a acc
  | .bin _ a b, acc => collectVars b (collectVars a acc)

/-- 表达式变量数（去重后的下标数）。 -/
def varCount (e : Expr) : Nat := (collectVars e []).length

/-- 语义常量检测的抽象模型：仅当存在全赋值同值常量时才返回该值。 -/
noncomputable def semanticConst? (alg : Alg) (e : Expr) : Option Ternary :=
  if h : ∃ v : Ternary, ∀ assign : List Ternary, evalExpr alg assign e = v then
    some (Classical.choose h)
  else none

/-- 带选项的化简模型：先结构重写，再做预算内的语义常量检测。 -/
noncomputable def simplifyWith (alg : Alg) (opts : SimplifyOptions) (e : Expr) : Expr :=
  let step1 := rewrite alg opts e
  if opts.fold_constants then
    if varCount step1 > opts.max_vars_for_constant_fold then step1
    else
      match semanticConst? alg step1 with
      | some v => .const (code v)
      | none => step1
  else step1

/-! ## 代数小引理 -/

theorem evalOp_and_comm (alg : Alg) (a b : Ternary) :
    evalOp alg .and a b = evalOp alg .and b a := by
  cases alg <;> cases a <;> cases b <;> rfl

theorem evalOp_or_comm (alg : Alg) (a b : Ternary) :
    evalOp alg .or a b = evalOp alg .or b a := by
  cases alg <;> cases a <;> cases b <;> rfl

theorem evalOp_xor_comm (alg : Alg) (a b : Ternary) :
    evalOp alg .xor a b = evalOp alg .xor b a := by
  cases alg <;> cases a <;> cases b <;> rfl

theorem kand_or_absorb (a b : Ternary) :
    K3.kand a (K3.kor a b) = a := by
  cases a <;> cases b <;> rfl

private theorem kand_or_absorb_right (a b : Ternary) :
    K3.kand a (K3.kor b a) = a := by
  cases a <;> cases b <;> rfl

theorem kor_and_absorb (a b : Ternary) :
    K3.kor a (K3.kand a b) = a := by
  cases a <;> cases b <;> rfl

private theorem kor_and_absorb_right (a b : Ternary) :
    K3.kor a (K3.kand b a) = a := by
  cases a <;> cases b <;> rfl

/-! ## 语义保持：结构重写 -/

theorem evalExpr_rewriteNot (alg : Alg) (assign : List Ternary) (inner : Expr) :
    evalExpr alg assign (rewriteNot inner)
      = Ternary.knot (evalExpr alg assign inner) := by
  cases inner with
  | const v => simp [rewriteNot, evalExpr, IrFold.enc_code]
  | var i => simp [rewriteNot, evalExpr]
  | not a => simp [rewriteNot, evalExpr, Ternary.knot_knot]
  | bin op a b => simp [rewriteNot, evalExpr]


theorem evalExpr_eq_unknown_of_isUnknownC {alg : Alg} {assign : List Ternary} {e : Expr}
    (h : isUnknownC e = true) : evalExpr alg assign e = .Unknown := by
  cases e with
  | const v => simp [isUnknownC] at h; subst h; rfl
  | var i => simp [isUnknownC] at h
  | not a => simp [isUnknownC] at h
  | bin op a b => simp [isUnknownC] at h

theorem evalExpr_eq_true_of_isConstTrue {alg : Alg} {assign : List Ternary} {e : Expr}
    (h : isConstTrue e = true) : evalExpr alg assign e = .True := by
  cases e with
  | const v => simp [isConstTrue] at h; subst h; rfl
  | var i => simp [isConstTrue] at h
  | not a => simp [isConstTrue] at h
  | bin op a b => simp [isConstTrue] at h

theorem evalExpr_eq_false_of_isConstFalse {alg : Alg} {assign : List Ternary} {e : Expr}
    (h : isConstFalse e = true) : evalExpr alg assign e = .False := by
  cases e with
  | const v => simp [isConstFalse] at h; subst h; rfl
  | var i => simp [isConstFalse] at h
  | not a => simp [isConstFalse] at h
  | bin op a b => simp [isConstFalse] at h

theorem ordered_and (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalOp alg .and (evalExpr alg assign (ordered x y).1) (evalExpr alg assign (ordered x y).2)
      = evalOp alg .and (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold ordered
  split
  · exact evalOp_and_comm alg _ _
  · rfl

theorem ordered_or (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalOp alg .or (evalExpr alg assign (ordered x y).1) (evalExpr alg assign (ordered x y).2)
      = evalOp alg .or (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold ordered
  split
  · exact evalOp_or_comm alg _ _
  · rfl

theorem ordered_xor (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalOp alg .xor (evalExpr alg assign (ordered x y).1) (evalExpr alg assign (ordered x y).2)
      = evalOp alg .xor (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold ordered
  split
  · exact evalOp_xor_comm alg _ _
  · rfl

theorem evalOp_and_true_left (alg : Alg) (b : Ternary) :
    evalOp alg .and .True b = b := by
  cases alg <;> cases b <;> rfl

theorem evalOp_and_true_right (alg : Alg) (a : Ternary) :
    evalOp alg .and a .True = a := by
  cases alg <;> cases a <;> rfl

theorem evalOp_and_false_left (alg : Alg) (h : alg ≠ .b3) (b : Ternary) :
    evalOp alg .and .False b = .False := by
  cases alg with
  | k3 => cases b <;> rfl
  | l3 => cases b <;> rfl
  | b3 => exact absurd rfl h

theorem evalOp_and_false_right (alg : Alg) (h : alg ≠ .b3) (a : Ternary) :
    evalOp alg .and a .False = .False := by
  cases alg with
  | k3 => cases a <;> rfl
  | l3 => cases a <;> rfl
  | b3 => exact absurd rfl h

theorem evalOp_and_idem (alg : Alg) (a : Ternary) :
    evalOp alg .and a a = a := by
  cases alg <;> cases a <;> rfl

theorem evalOp_and_unknown_b3_left (b : Ternary) :
    evalOp .b3 .and .Unknown b = .Unknown := by
  cases b <;> rfl

theorem evalOp_and_unknown_b3_right (a : Ternary) :
    evalOp .b3 .and a .Unknown = .Unknown := by
  cases a <;> rfl

theorem evalOp_and_absorb_k3l3_left (alg : Alg) (h : alg ≠ .b3) (a b : Ternary) :
    evalOp alg .and a (evalOp alg .or a b) = a := by
  cases alg with
  | k3 => cases a <;> cases b <;> rfl
  | l3 => cases a <;> cases b <;> rfl
  | b3 => exact absurd rfl h

theorem evalOp_and_absorb_k3l3_right (alg : Alg) (h : alg ≠ .b3) (a b : Ternary) :
    evalOp alg .and a (evalOp alg .or b a) = a := by
  cases alg with
  | k3 => cases a <;> cases b <;> rfl
  | l3 => cases a <;> cases b <;> rfl
  | b3 => exact absurd rfl h

theorem evalOp_or_true_left (alg : Alg) (h : alg ≠ .b3) (b : Ternary) :
    evalOp alg .or .True b = .True := by
  cases alg with
  | k3 => cases b <;> rfl
  | l3 => cases b <;> rfl
  | b3 => exact absurd rfl h

theorem evalOp_or_true_right (alg : Alg) (h : alg ≠ .b3) (a : Ternary) :
    evalOp alg .or a .True = .True := by
  cases alg with
  | k3 => cases a <;> rfl
  | l3 => cases a <;> rfl
  | b3 => exact absurd rfl h

theorem evalOp_or_false_left (alg : Alg) (b : Ternary) :
    evalOp alg .or .False b = b := by
  cases alg <;> cases b <;> rfl

theorem evalOp_or_false_right (alg : Alg) (a : Ternary) :
    evalOp alg .or a .False = a := by
  cases alg <;> cases a <;> rfl

theorem evalOp_or_idem (alg : Alg) (a : Ternary) :
    evalOp alg .or a a = a := by
  cases alg <;> cases a <;> rfl

theorem evalOp_or_unknown_b3_left (b : Ternary) :
    evalOp .b3 .or .Unknown b = .Unknown := by
  cases b <;> rfl

theorem evalOp_or_unknown_b3_right (a : Ternary) :
    evalOp .b3 .or a .Unknown = .Unknown := by
  cases a <;> rfl

theorem evalOp_or_absorb_k3l3_left (alg : Alg) (h : alg ≠ .b3) (a b : Ternary) :
    evalOp alg .or a (evalOp alg .and a b) = a := by
  cases alg with
  | k3 => cases a <;> cases b <;> rfl
  | l3 => cases a <;> cases b <;> rfl
  | b3 => exact absurd rfl h

theorem evalOp_or_absorb_k3l3_right (alg : Alg) (h : alg ≠ .b3) (a b : Ternary) :
    evalOp alg .or a (evalOp alg .and b a) = a := by
  cases alg with
  | k3 => cases a <;> cases b <;> rfl
  | l3 => cases a <;> cases b <;> rfl
  | b3 => exact absurd rfl h


theorem evalExpr_absorbAnd {alg : Alg} {assign : List Ternary} {x y r : Expr}
    (hb : alg ≠ .b3) (h : absorbAnd x y = some r) :
    evalExpr alg assign r
      = evalOp alg .and (evalExpr alg assign x) (evalExpr alg assign y) := by
  cases y with
  | const v => simp [absorbAnd] at h
  | var i => simp [absorbAnd] at h
  | not a => simp [absorbAnd] at h
  | bin op p q =>
      cases op with
      | and => simp [absorbAnd] at h
      | or =>
          by_cases hc : p = x ∨ q = x
          · simp only [absorbAnd, if_pos hc] at h
            have hr : r = x := by injection h with hx; exact hx.symm
            subst hr
            rcases hc with hp | hq
            · subst hp
              exact (evalOp_and_absorb_k3l3_left alg hb _ _).symm
            · subst hq
              exact (evalOp_and_absorb_k3l3_right alg hb _ _).symm
          · simp [absorbAnd, hc] at h
      | xor => simp [absorbAnd] at h
      | implies => simp [absorbAnd] at h
      | equiv => simp [absorbAnd] at h

theorem evalExpr_absorbOr {alg : Alg} {assign : List Ternary} {x y r : Expr}
    (hb : alg ≠ .b3) (h : absorbOr x y = some r) :
    evalExpr alg assign r
      = evalOp alg .or (evalExpr alg assign x) (evalExpr alg assign y) := by
  cases y with
  | const v => simp [absorbOr] at h
  | var i => simp [absorbOr] at h
  | not a => simp [absorbOr] at h
  | bin op p q =>
      cases op with
      | and =>
          by_cases hc : p = x ∨ q = x
          · simp only [absorbOr, if_pos hc] at h
            have hr : r = x := by injection h with hx; exact hx.symm
            subst hr
            rcases hc with hp | hq
            · subst hp
              exact (evalOp_or_absorb_k3l3_left alg hb _ _).symm
            · subst hq
              exact (evalOp_or_absorb_k3l3_right alg hb _ _).symm
          · simp [absorbOr, hc] at h
      | or => simp [absorbOr] at h
      | xor => simp [absorbOr] at h
      | implies => simp [absorbOr] at h
      | equiv => simp [absorbOr] at h

theorem evalExpr_rewriteAnd (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalExpr alg assign (rewriteAnd alg x y)
      = evalOp alg .and (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold rewriteAnd
  split
  · simp [evalExpr, IrFold.enc_code]
  · rename_i hnotcc
    by_cases hb : alg = .b3
    · subst hb
      simp only [if_true]
      by_cases hun : (isUnknownC x || isUnknownC y) = true
      · rw [if_pos hun]
        simp only [evalExpr, enc]
        rcases Bool.or_eq_true_iff.mp hun with hx | hy
        · rw [evalExpr_eq_unknown_of_isUnknownC hx]
          exact (evalOp_and_unknown_b3_left _).symm
        · rw [evalExpr_eq_unknown_of_isUnknownC hy]
          exact (evalOp_and_unknown_b3_right _).symm
      · rw [if_neg hun]
        by_cases htx : isConstTrue x = true
        · rw [if_pos htx, evalExpr_eq_true_of_isConstTrue htx]
          exact (evalOp_and_true_left _ _).symm
        · rw [if_neg htx]
          by_cases hty : isConstTrue y = true
          · rw [if_pos hty, evalExpr_eq_true_of_isConstTrue hty]
            exact (evalOp_and_true_right _ _).symm
          · rw [if_neg hty]
            simp only [evalExpr]
            exact ordered_and .b3 assign x y
    · simp only [hb, if_false]
      by_cases hfc : (isConstFalse x || isConstFalse y) = true
      · rw [if_pos hfc]
        simp only [evalExpr, enc]
        rcases Bool.or_eq_true_iff.mp hfc with hx | hy
        · rw [evalExpr_eq_false_of_isConstFalse hx]
          exact (evalOp_and_false_left alg hb _).symm
        · rw [evalExpr_eq_false_of_isConstFalse hy]
          exact (evalOp_and_false_right alg hb _).symm
      · rw [if_neg hfc]
        by_cases htx : isConstTrue x = true
        · rw [if_pos htx, evalExpr_eq_true_of_isConstTrue htx]
          exact (evalOp_and_true_left _ _).symm
        · rw [if_neg htx]
          by_cases hty : isConstTrue y = true
          · rw [if_pos hty, evalExpr_eq_true_of_isConstTrue hty]
            exact (evalOp_and_true_right _ _).symm
          · rw [if_neg hty]
            by_cases hxy : x = y
            · rw [if_pos hxy]
              subst hxy
              exact (evalOp_and_idem alg _).symm
            · rw [if_neg hxy]
              cases habs : absorbAnd x y with
              | some r =>
                  exact evalExpr_absorbAnd hb habs
              | none =>
                  cases habs2 : absorbAnd y x with
                  | some r =>
                      have h := evalExpr_absorbAnd (assign := assign) hb habs2
                      rw [h]
                      exact (evalOp_and_comm alg (evalExpr alg assign x) (evalExpr alg assign y)).symm
                  | none =>
                      simp only [evalExpr]
                      exact ordered_and alg assign x y


theorem evalExpr_rewriteOr (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalExpr alg assign (rewriteOr alg x y)
      = evalOp alg .or (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold rewriteOr
  split
  · simp [evalExpr, IrFold.enc_code]
  · rename_i hnotcc
    by_cases hb : alg = .b3
    · subst hb
      simp only [if_true]
      by_cases hun : (isUnknownC x || isUnknownC y) = true
      · rw [if_pos hun]
        simp only [evalExpr, enc]
        rcases Bool.or_eq_true_iff.mp hun with hx | hy
        · rw [evalExpr_eq_unknown_of_isUnknownC hx]
          exact (evalOp_or_unknown_b3_left _).symm
        · rw [evalExpr_eq_unknown_of_isUnknownC hy]
          exact (evalOp_or_unknown_b3_right _).symm
      · rw [if_neg hun]
        by_cases hfx : isConstFalse x = true
        · rw [if_pos hfx, evalExpr_eq_false_of_isConstFalse hfx]
          exact (evalOp_or_false_left .b3 _).symm
        · rw [if_neg hfx]
          by_cases hfy : isConstFalse y = true
          · rw [if_pos hfy, evalExpr_eq_false_of_isConstFalse hfy]
            exact (evalOp_or_false_right .b3 _).symm
          · rw [if_neg hfy]
            simp only [evalExpr]
            exact ordered_or .b3 assign x y
    · simp only [hb, if_false]
      by_cases htc : (isConstTrue x || isConstTrue y) = true
      · rw [if_pos htc]
        simp only [evalExpr, enc]
        rcases Bool.or_eq_true_iff.mp htc with hx | hy
        · rw [evalExpr_eq_true_of_isConstTrue hx]
          exact (evalOp_or_true_left alg hb _).symm
        · rw [evalExpr_eq_true_of_isConstTrue hy]
          exact (evalOp_or_true_right alg hb _).symm
      · rw [if_neg htc]
        by_cases hfx : isConstFalse x = true
        · rw [if_pos hfx, evalExpr_eq_false_of_isConstFalse hfx]
          exact (evalOp_or_false_left alg _).symm
        · rw [if_neg hfx]
          by_cases hfy : isConstFalse y = true
          · rw [if_pos hfy, evalExpr_eq_false_of_isConstFalse hfy]
            exact (evalOp_or_false_right alg _).symm
          · rw [if_neg hfy]
            by_cases hxy : x = y
            · rw [if_pos hxy]
              subst hxy
              exact (evalOp_or_idem alg _).symm
            · rw [if_neg hxy]
              cases habs : absorbOr x y with
              | some r =>
                  exact evalExpr_absorbOr hb habs
              | none =>
                  cases habs2 : absorbOr y x with
                  | some r =>
                      have h := evalExpr_absorbOr (assign := assign) hb habs2
                      rw [h]
                      exact (evalOp_or_comm alg (evalExpr alg assign x) (evalExpr alg assign y)).symm
                  | none =>
                      simp only [evalExpr]
                      exact ordered_or alg assign x y


theorem evalOp_xor_unknown_nonl3_left (alg : Alg) (h : alg ≠ .l3) (b : Ternary) :
    evalOp alg .xor .Unknown b = .Unknown := by
  cases alg with
  | k3 => cases b <;> rfl
  | l3 => exact absurd rfl h
  | b3 => cases b <;> rfl

theorem evalOp_xor_unknown_nonl3_right (alg : Alg) (h : alg ≠ .l3) (a : Ternary) :
    evalOp alg .xor a .Unknown = .Unknown := by
  cases alg with
  | k3 => cases a <;> rfl
  | l3 => exact absurd rfl h
  | b3 => cases a <;> rfl

theorem evalOp_xor_l3_unknown :
    evalOp .l3 .xor .Unknown .Unknown = .True := by
  rfl

theorem evalOp_xor_idem_nonl3 (alg : Alg) (h : alg ≠ .l3) (a : Ternary) :
    evalOp alg .xor a a = a := by
  cases alg with
  | k3 => cases a <;> rfl
  | l3 => exact absurd rfl h
  | b3 => cases a <;> rfl

theorem evalExpr_rewriteXor (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalExpr alg assign (rewriteXor alg x y)
      = evalOp alg .xor (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold rewriteXor
  split
  · simp [evalExpr, IrFold.enc_code]
  · rename_i hnotcc
    cases alg with
    | l3 =>
        simp only [if_true]
        by_cases hun : (isUnknownC x && isUnknownC y) = true
        · rw [if_pos hun]
          simp only [evalExpr, enc]
          rcases Bool.and_eq_true_iff.mp hun with ⟨hx, hy⟩
          rw [evalExpr_eq_unknown_of_isUnknownC hx,
              evalExpr_eq_unknown_of_isUnknownC hy]
          exact evalOp_xor_l3_unknown.symm
        · rw [if_neg hun]
          simp only [evalExpr]
          exact ordered_xor .l3 assign x y
    | k3 =>
        simp only [if_false]
        by_cases hun : (isUnknownC x || isUnknownC y) = true
        · rw [if_pos hun]
          simp only [evalExpr, enc]
          rcases Bool.or_eq_true_iff.mp hun with hx | hy
          · rw [evalExpr_eq_unknown_of_isUnknownC hx]
            exact (evalOp_xor_unknown_nonl3_left .k3 (by decide) _).symm
          · rw [evalExpr_eq_unknown_of_isUnknownC hy]
            exact (evalOp_xor_unknown_nonl3_right .k3 (by decide) _).symm
        · rw [if_neg hun]
          by_cases hxy : x = y
          · rw [if_pos hxy]
            subst hxy
            exact (evalOp_xor_idem_nonl3 .k3 (by decide) _).symm
          · rw [if_neg hxy]
            simp only [evalExpr]
            exact ordered_xor .k3 assign x y
    | b3 =>
        simp only [if_false]
        by_cases hun : (isUnknownC x || isUnknownC y) = true
        · rw [if_pos hun]
          simp only [evalExpr, enc]
          rcases Bool.or_eq_true_iff.mp hun with hx | hy
          · rw [evalExpr_eq_unknown_of_isUnknownC hx]
            exact (evalOp_xor_unknown_nonl3_left .b3 (by decide) _).symm
          · rw [evalExpr_eq_unknown_of_isUnknownC hy]
            exact (evalOp_xor_unknown_nonl3_right .b3 (by decide) _).symm
        · rw [if_neg hun]
          by_cases hxy : x = y
          · rw [if_pos hxy]
            subst hxy
            exact (evalOp_xor_idem_nonl3 .b3 (by decide) _).symm
          · rw [if_neg hxy]
            simp only [evalExpr]
            exact ordered_xor .b3 assign x y

theorem evalOp_equiv_l3_self (a : Ternary) :
    evalOp .l3 .equiv a a = .True := by
  cases a <;> rfl


theorem evalOp_implies_false_true (alg : Alg) (h : alg ≠ .b3) (b : Ternary) :
    evalOp alg .implies .False b = .True := by
  cases alg with
  | k3 => cases b <;> rfl
  | l3 => cases b <;> rfl
  | b3 => exact absurd rfl h

theorem evalExpr_rewriteImplies (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalExpr alg assign (rewriteImplies alg x y)
      = evalOp alg .implies (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold rewriteImplies
  split
  · simp [evalExpr, IrFold.enc_code]
  · rename_i hnotcc
    by_cases hb : alg = .b3
    · subst hb
      simp only [if_true, evalExpr]
    · simp only [hb, if_false]
      by_cases hf : isConstFalse x = true
      · rw [if_pos hf]
        simp only [evalExpr, enc]
        rw [evalExpr_eq_false_of_isConstFalse hf]
        exact (evalOp_implies_false_true alg hb _).symm
      · rw [if_neg hf]
        simp only [evalExpr]

theorem evalExpr_rewriteEquiv (alg : Alg) (assign : List Ternary) (x y : Expr) :
    evalExpr alg assign (rewriteEquiv alg x y)
      = evalOp alg .equiv (evalExpr alg assign x) (evalExpr alg assign y) := by
  unfold rewriteEquiv
  split
  · simp [evalExpr, IrFold.enc_code]
  · rename_i hnotcc
    cases alg with
    | k3 =>
        simp only [evalExpr]
    | b3 =>
        simp only [evalExpr]
    | l3 =>
        by_cases hxy : x = y
        · rw [if_pos hxy]
          subst hxy
          simp only [evalExpr, enc]
          exact (evalOp_equiv_l3_self (evalExpr .l3 assign x)).symm
        · rw [if_neg hxy]
          simp only [evalExpr]


theorem evalOp_implies_k3_eq_or_not (a b : Ternary) :
    evalOp .k3 .implies a b = evalOp .k3 .or (Ternary.knot a) b := by
  cases a <;> cases b <;> rfl

theorem evalExpr_rewrite (alg : Alg) (opts : SimplifyOptions) (assign : List Ternary) (e : Expr) :
    evalExpr alg assign (rewrite alg opts e) = evalExpr alg assign e := by
  induction e with
  | const v => rfl
  | var i => rfl
  | not a ih =>
      simp only [rewrite, evalExpr_rewriteNot, ih, evalExpr]
  | bin op a b iha ihb =>
      cases op with
      | and =>
          simp only [rewrite, evalExpr_rewriteAnd, iha, ihb, evalExpr]
      | or =>
          simp only [rewrite, evalExpr_rewriteOr, iha, ihb, evalExpr]
      | xor =>
          simp only [rewrite, evalExpr_rewriteXor, iha, ihb, evalExpr]
      | equiv =>
          simp only [rewrite, evalExpr_rewriteEquiv, iha, ihb, evalExpr]
      | implies =>
          cases h : opts.expand_implies with
          | false =>
              simp only [rewrite, h, evalExpr_rewriteImplies, iha, ihb, evalExpr]
          | true =>
              cases alg with
              | k3 =>
                  simp only [rewrite, h, evalExpr_rewriteOr, iha, ihb, evalExpr]
                  exact (evalOp_implies_k3_eq_or_not _ _).symm
              | l3 =>
                  simp only [rewrite, h, evalExpr_rewriteImplies, iha, ihb, evalExpr]
              | b3 =>
                  simp only [rewrite, h, evalExpr_rewriteImplies, iha, ihb, evalExpr]



/-- 反例锚点：Bočvar 代数下吸收律不成立。 -/
theorem semantics_bochvar_no_absorption :
    ∃ assign : List Ternary,
      evalExpr .b3 assign (.bin .or (.var 0) (.bin .and (.var 0) (.var 1)))
        ≠ evalExpr .b3 assign (.var 0) := by
  refine ⟨[.False, .Unknown], ?_⟩
  decide

-- @proof-triple positive: evalExpr_rewrite
-- @proof-triple negative: semantics_bochvar_no_absorption
-- @proof-triple hardened: evalExpr_rewriteOr

end SimplifyRefines
end TritFormal
