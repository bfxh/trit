/-
trit-formal / SimplifyRefines.lean

`trit-eval` 化简器（`crates/trit-eval/src/simplify.rs`）的隔离 refinement 契约。

覆盖：
- 递归结构重写：双否定、常量折叠、单位元、幂等、吸收、毒值语义、交换律规范化、
  Kleene 蕴含展开；
- 语义常量检测：若化简结果在全部赋值下同值，折成该常量；
- 主定理 `simplifyWith_refines`：对任意代数、任意选项、任意表达式，语义不变；
  默认选项下表达式树大小不增。

模型说明：Rust 的交换律规范化按 `Expr::to_infix()` 字符串排序；字符串键只决定两个
操作数的先后，而 `∧/∨/⊕` 在三种代数下都交换，这里用一个确定的结构键 `exprKey`
代替，语义保持证明覆盖任意交换顺序。语义常量检测在 Rust 里由有限变量真值表枚举
实现，这里抽象为 `semanticConst?`（仅当存在全赋值同值常量时才返回），因此证明的是
「检测到常量后折叠是可靠的」；枚举预算与真值表完备性由 Rust 单元/差分测试负责。
-/
import TritFormal.Spec.SimplifySpec
import TritFormal.IrFold
import Init.Omega
import TritFormal.SimplifyRefinesSemantics

namespace TritFormal
namespace SimplifyRefines

open Classical
open IrCert
open IrSemantics
open IrFold
open SimplifySpec

theorem exprSize_pos (e : Expr) : 1 ≤ exprSize e := by
  induction e with
  | const v => simp [exprSize]
  | var i => simp [exprSize]
  | not a ih => simp [exprSize] <;> omega
  | bin op a b iha ihb => simp [exprSize] <;> omega

theorem exprSize_ordered (x y : Expr) :
    exprSize (ordered x y).1 + exprSize (ordered x y).2
      = exprSize x + exprSize y := by
  unfold ordered
  split <;> dsimp only <;> omega

theorem exprSize_rewriteNot (inner : Expr) :
    exprSize (rewriteNot inner) ≤ exprSize inner + 1 := by
  cases inner with
  | const v => simp [rewriteNot, exprSize]
  | var i => simp [rewriteNot, exprSize]
  | not a => simp [rewriteNot, exprSize]; omega
  | bin op a b => simp [rewriteNot, exprSize]

theorem exprSize_rewriteImplies (alg : Alg) (x y : Expr) :
    exprSize (rewriteImplies alg x y) ≤ exprSize x + exprSize y + 1 := by
  unfold rewriteImplies
  split
  · simp [exprSize]
  · by_cases hb : alg = .b3
    · subst hb
      simp only [if_true]
      simp only [exprSize]
      omega
    · simp only [hb, if_false]
      by_cases hf : isConstFalse x = true
      · rw [if_pos hf]; simp [exprSize]
      · rw [if_neg hf]
        simp only [exprSize]
        omega

theorem exprSize_rewriteEquiv (alg : Alg) (x y : Expr) :
    exprSize (rewriteEquiv alg x y) ≤ exprSize x + exprSize y + 1 := by
  unfold rewriteEquiv
  split
  · simp [exprSize]
  · cases alg with
    | k3 =>
        simp only [exprSize]
        omega
    | b3 =>
        simp only [exprSize]
        omega
    | l3 =>
        by_cases hxy : x = y
        · rw [if_pos hxy]; simp [exprSize]
        · rw [if_neg hxy]
          simp only [exprSize]
          omega


theorem exprSize_rewriteAnd (alg : Alg) (x y : Expr) :
    exprSize (rewriteAnd alg x y) ≤ exprSize x + exprSize y + 1 := by
  unfold rewriteAnd
  split
  · simp [exprSize]
  · by_cases hb : alg = .b3
    · subst hb
      simp only [if_true]
      by_cases hun : (isUnknownC x || isUnknownC y) = true
      · rw [if_pos hun]; simp only [exprSize]; omega
      · rw [if_neg hun]
        by_cases htx : isConstTrue x = true
        · rw [if_pos htx]; omega
        · rw [if_neg htx]
          by_cases hty : isConstTrue y = true
          · rw [if_pos hty]; omega
          · rw [if_neg hty]
            simp only [exprSize, exprSize_ordered]
            omega
    · simp only [hb, if_false]
      by_cases hfc : (isConstFalse x || isConstFalse y) = true
      · rw [if_pos hfc]; simp only [exprSize]; omega
      · rw [if_neg hfc]
        by_cases htx : isConstTrue x = true
        · rw [if_pos htx]; omega
        · rw [if_neg htx]
          by_cases hty : isConstTrue y = true
          · rw [if_pos hty]; omega
          · rw [if_neg hty]
            by_cases hxy : x = y
            · rw [if_pos hxy]; omega
            · rw [if_neg hxy]
              cases habs : absorbAnd x y with
              | some r =>
                  have hr := absorbAnd_some_eq habs
                  subst hr
                  simp only [habs]
                  omega
              | none =>
                  cases habs2 : absorbAnd y x with
                  | some r =>
                      have hr := absorbAnd_some_eq habs2
                      subst hr
                      simp only [habs, habs2]
                      omega
                  | none =>
                      simp only [exprSize, exprSize_ordered]
                      omega

theorem exprSize_rewriteOr (alg : Alg) (x y : Expr) :
    exprSize (rewriteOr alg x y) ≤ exprSize x + exprSize y + 1 := by
  unfold rewriteOr
  split
  · simp [exprSize]
  · by_cases hb : alg = .b3
    · subst hb
      simp only [if_true]
      by_cases hun : (isUnknownC x || isUnknownC y) = true
      · rw [if_pos hun]; simp only [exprSize]; omega
      · rw [if_neg hun]
        by_cases hfx : isConstFalse x = true
        · rw [if_pos hfx]; omega
        · rw [if_neg hfx]
          by_cases hfy : isConstFalse y = true
          · rw [if_pos hfy]; omega
          · rw [if_neg hfy]
            simp only [exprSize, exprSize_ordered]
            omega
    · simp only [hb, if_false]
      by_cases htc : (isConstTrue x || isConstTrue y) = true
      · rw [if_pos htc]; simp only [exprSize]; omega
      · rw [if_neg htc]
        by_cases hfx : isConstFalse x = true
        · rw [if_pos hfx]; omega
        · rw [if_neg hfx]
          by_cases hfy : isConstFalse y = true
          · rw [if_pos hfy]; omega
          · rw [if_neg hfy]
            by_cases hxy : x = y
            · rw [if_pos hxy]; omega
            · rw [if_neg hxy]
              cases habs : absorbOr x y with
              | some r =>
                  have hr := absorbOr_some_eq habs
                  subst hr
                  simp only [habs]
                  omega
              | none =>
                  cases habs2 : absorbOr y x with
                  | some r =>
                      have hr := absorbOr_some_eq habs2
                      subst hr
                      simp only [habs, habs2]
                      omega
                  | none =>
                      simp only [exprSize, exprSize_ordered]
                      omega

theorem exprSize_rewriteXor (alg : Alg) (x y : Expr) :
    exprSize (rewriteXor alg x y) ≤ exprSize x + exprSize y + 1 := by
  unfold rewriteXor
  split
  · simp [exprSize]
  · cases alg with
    | l3 =>
        simp only [if_true]
        by_cases hun : (isUnknownC x && isUnknownC y) = true
        · rw [if_pos hun]; simp only [exprSize]; omega
        · rw [if_neg hun]
          simp only [exprSize, exprSize_ordered]
          omega
    | k3 =>
        simp only [if_false]
        by_cases hun : (isUnknownC x || isUnknownC y) = true
        · rw [if_pos hun]; simp only [exprSize]; omega
        · rw [if_neg hun]
          by_cases hxy : x = y
          · rw [if_pos hxy]; omega
          · rw [if_neg hxy]
            simp only [exprSize, exprSize_ordered]
            omega
    | b3 =>
        simp only [if_false]
        by_cases hun : (isUnknownC x || isUnknownC y) = true
        · rw [if_pos hun]; simp only [exprSize]; omega
        · rw [if_neg hun]
          by_cases hxy : x = y
          · rw [if_pos hxy]; omega
          · rw [if_neg hxy]
            simp only [exprSize, exprSize_ordered]
            omega


theorem exprSize_rewrite (alg : Alg) (opts : SimplifyOptions) (e : Expr)
    (hnoexpand : opts.expand_implies = false) :
    exprSize (rewrite alg opts e) ≤ exprSize e := by
  induction e with
  | const v => simp [rewrite, exprSize]
  | var i => simp [rewrite, exprSize]
  | not a ih =>
      simp only [rewrite, exprSize]
      have hle := exprSize_rewriteNot (rewrite alg opts a)
      have hi := ih
      omega
  | bin op a b iha ihb =>
      cases op with
      | and =>
          simp only [rewrite, exprSize]
          have hle := exprSize_rewriteAnd alg (rewrite alg opts a) (rewrite alg opts b)
          have hia := iha
          have hib := ihb
          omega
      | or =>
          simp only [rewrite, exprSize]
          have hle := exprSize_rewriteOr alg (rewrite alg opts a) (rewrite alg opts b)
          have hia := iha
          have hib := ihb
          omega
      | xor =>
          simp only [rewrite, exprSize]
          have hle := exprSize_rewriteXor alg (rewrite alg opts a) (rewrite alg opts b)
          have hia := iha
          have hib := ihb
          omega
      | equiv =>
          simp only [rewrite, exprSize]
          have hle := exprSize_rewriteEquiv alg (rewrite alg opts a) (rewrite alg opts b)
          have hia := iha
          have hib := ihb
          omega
      | implies =>
          simp only [rewrite, hnoexpand, exprSize]
          have hle := exprSize_rewriteImplies alg (rewrite alg opts a) (rewrite alg opts b)
          have hia := iha
          have hib := ihb
          omega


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

theorem semanticConst?_sound {alg : Alg} {e : Expr} {v : Ternary}
    (h : semanticConst? alg e = some v) :
    ∀ assign : List Ternary, evalExpr alg assign e = v := by
  unfold semanticConst? at h
  split at h
  · rename_i hc
    injection h with hv
    subst hv
    exact Classical.choose_spec hc
  · cases h

theorem evalExpr_simplifyWith (alg : Alg) (opts : SimplifyOptions) (assign : List Ternary)
    (e : Expr) :
    evalExpr alg assign (simplifyWith alg opts e) = evalExpr alg assign e := by
  unfold simplifyWith
  dsimp only
  by_cases hf : opts.fold_constants = true
  · rw [if_pos hf]
    by_cases hv : varCount (rewrite alg opts e) > opts.max_vars_for_constant_fold
    · rw [if_pos hv]
      exact evalExpr_rewrite alg opts assign e
    · rw [if_neg hv]
      cases hc : semanticConst? alg (rewrite alg opts e) with
      | none => exact evalExpr_rewrite alg opts assign e
      | some v =>
          simp only [evalExpr, IrFold.enc_code]
          rw [← evalExpr_rewrite (opts := opts) (assign := assign) (e := e)]
          exact (semanticConst?_sound hc assign).symm
  · rw [if_neg hf]
    exact evalExpr_rewrite alg opts assign e

theorem simplifyWith_refines (alg : Alg) (opts : SimplifyOptions) (e : Expr) :
    SimplifyRefines alg opts e (simplifyWith alg opts e) := by
  constructor
  · intro assign
    exact (evalExpr_simplifyWith alg opts assign e).symm
  · intro hnoexpand
    unfold simplifyWith
    dsimp only
    by_cases hf : opts.fold_constants = true
    · rw [if_pos hf]
      by_cases hv : varCount (rewrite alg opts e) > opts.max_vars_for_constant_fold
      · rw [if_pos hv]
        exact exprSize_rewrite alg opts e hnoexpand
      · rw [if_neg hv]
        cases hc : semanticConst? alg (rewrite alg opts e) with
        | none =>
            simp only [hc]
            exact exprSize_rewrite alg opts e hnoexpand
        | some v =>
            simp only [hc, exprSize]
            exact exprSize_pos e
    · rw [if_neg hf]
      exact exprSize_rewrite alg opts e hnoexpand

theorem irSimplify_refines (alg : Alg) (e : Expr) :
    SimplifyRefines alg defaultOptions e (simplifyWith alg defaultOptions e) :=
  simplifyWith_refines alg defaultOptions e

theorem bochvar_no_absorption :
    ∃ assign : List Ternary,
      evalExpr .b3 assign (.bin .or (.var 0) (.bin .and (.var 0) (.var 1)))
        ≠ evalExpr .b3 assign (.var 0) := by
  refine ⟨[.False, .Unknown], ?_⟩
  decide

-- @proof-triple positive: evalExpr_rewrite
-- @proof-triple negative: bochvar_no_absorption
-- @proof-triple hardened: simplifyWith_refines

end SimplifyRefines
end TritFormal