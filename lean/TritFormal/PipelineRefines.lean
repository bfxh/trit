/-
trit-formal / PipelineRefines.lean

**IR `Pipeline::run` / `run_verified` 编排层的隔离 refinement 契约**
（对应 `crates/trit-ir/src/passes.rs`）。

证明分两层：
- `pipeline_refines`：对任意对象类型与语义函数，只要 pass 列表里每个 pass
  都局部保语义，`run` 的最终输出就与输入同语义，且报告条数、名字顺序与
  pass 列表一致；`pipeline_reports_bounded` 在额外假设每个 pass 不增节点数时
  给出每条报告的 `nodes_after ≤ nodes_before`；
- 具体 pass 实例化：`foldPass`（常量折叠）与 `simplifyPass`（化简器）满足
  `PassSound` / `PassNoGrow`，因此 `foldSimplifyPipeline_refines` 给出默认
  两段串联的端到端语义保持。

边界：`run_verified` 在每步后插入 `trit-sat` / `trit-bdd` / `3^n` 枚举复核，
复核失败会返回 `IrError`；本文件只形式化成功路径上的节点表编排与报告，
复核器自身的正确性由 `crates/trit-ir/kani/` 与差分测试覆盖。CSE 的节点表
压缩与语义保持由 `IrPassRefines.cse_refines` 单独覆盖；它在编排层可作为任意
满足 `PassSound` / `PassNoGrow` 的 `PassModel` 直接代入泛型定理。
-/
import TritFormal.Spec.PipelineSpec
import TritFormal.IrPassRefines
import TritFormal.SimplifyRefines

namespace TritFormal
namespace PipelineRefines

open IrCert IrSemantics
open PipelineSpec
open SimplifySpec

/-- 把 `evalExpr` 适配为 `PipelineSpec` 使用的语义函数。 -/
def evalExprSem (alg : Alg) (e : Expr) (assign : List Ternary) : Ternary :=
  evalExpr alg assign e

/-- 常量折叠 pass 模型：不动点返回 `none`，否则返回折叠结果。 -/
def foldPass (alg : Alg) : PassModel Expr where
  name := "constant-fold"
  apply := fun e =>
    let e' := IrFold.fold alg e
    if e' = e then none else some e'
  size := exprSize

/-- 化简 pass 模型：不动点返回 `none`，否则返回化简结果。 -/
noncomputable def simplifyPass (alg : Alg) : PassModel Expr where
  name := "simplify"
  apply := fun e =>
    let e' := SimplifyRefines.simplifyWith alg defaultOptions e
    if e' = e then none else some e'
  size := exprSize

/-- 常量折叠 pass 保语义。 -/
theorem foldPass_sound (alg : Alg) : PassSound (evalExprSem alg) (foldPass alg) := by
  intro x y h
  by_cases hfix : IrFold.fold alg x = x
  · simp [foldPass, hfix] at h
  · have hy : IrFold.fold alg x = y := by
      simpa [foldPass, hfix] using h
    intro assign
    unfold evalExprSem
    rw [← hy]
    exact (IrFold.evalExpr_fold alg assign x).symm

/-- 常量折叠 pass 不增加表达式树节点数。 -/
theorem foldPass_noGrow (alg : Alg) : PassNoGrow (foldPass alg) := by
  intro x y h
  by_cases hfix : IrFold.fold alg x = x
  · simp [foldPass, hfix] at h
  · have hy : IrFold.fold alg x = y := by
      simpa [foldPass, hfix] using h
    change exprSize y ≤ exprSize x
    rw [← hy]
    exact IrPassRefines.fold_size_le alg x

/-- 化简 pass 保语义。 -/
theorem simplifyPass_sound (alg : Alg) : PassSound (evalExprSem alg) (simplifyPass alg) := by
  intro x y h
  let e' := SimplifyRefines.simplifyWith alg defaultOptions x
  by_cases hfix : e' = x
  · simp [simplifyPass, e', hfix] at h
  · have hy : e' = y := by
      simpa [simplifyPass, e', hfix] using h
    intro assign
    unfold evalExprSem
    rw [← hy]
    exact (SimplifyRefines.simplifyWith_refines alg defaultOptions x).sem_eq assign

/-- 化简 pass 不增加表达式树节点数（默认选项不展开蕴含）。 -/
theorem simplifyPass_noGrow (alg : Alg) : PassNoGrow (simplifyPass alg) := by
  intro x y h
  let e' := SimplifyRefines.simplifyWith alg defaultOptions x
  by_cases hfix : e' = x
  · simp [simplifyPass, e', hfix] at h
  · have hy : e' = y := by
      simpa [simplifyPass, e', hfix] using h
    change exprSize y ≤ exprSize x
    rw [← hy]
    exact (SimplifyRefines.simplifyWith_refines alg defaultOptions x).size_le rfl

/-- 泛型编排定理：局部 pass 全部保语义，则整条 pipeline 保语义且报告完整。 -/
theorem pipeline_refines {α : Type} (eval : α → List Ternary → Ternary)
    (passes : List (PassModel α))
    (hSound : ∀ p ∈ passes, PassSound eval p) (input : α) :
    PipelineRefines eval passes input (PipelineSpec.run passes input).1 (PipelineSpec.run passes input).2 := by
  induction passes generalizing input with
  | nil =>
      refine ⟨?_, rfl, rfl⟩
      intro assign
      rfl
  | cons p ps ih =>
      have hp : PassSound eval p := hSound p (by simp)
      have hps : ∀ q ∈ ps, PassSound eval q := by
        intro q hq
        exact hSound q (by simp [hq])
      unfold PipelineSpec.run
      cases ha : p.apply input with
      | none =>
          have htail := ih hps input
          refine ⟨?_, ?_, ?_⟩
          · exact htail.sem
          · simp [htail.reports_len]
          · simpa using htail.reports_names
      | some y =>
          have htail := ih hps y
          refine ⟨?_, ?_, ?_⟩
          · intro assign
            exact (hp input y ha assign).trans (htail.sem assign)
          · simp [htail.reports_len]
          · simpa using htail.reports_names

/-- 泛型报告界：局部 pass 全部不增节点数，则每条报告都满足 `nodes_after ≤ nodes_before`。 -/
theorem pipeline_reports_bounded {α : Type} (passes : List (PassModel α)) :
    (∀ p ∈ passes, PassNoGrow p) → ∀ input : α,
      ReportsBounded (PipelineSpec.run passes input).2 := by
  induction passes with
  | nil =>
      intro _ input r hr
      simp [PipelineSpec.run] at hr
  | cons p ps ih =>
      intro hGrow input
      have hp : PassNoGrow p := hGrow p (by simp)
      have hps : ∀ q ∈ ps, PassNoGrow q := by
        intro q hq
        exact hGrow q (by simp [hq])
      have htail := ih hps
      unfold PipelineSpec.run
      cases ha : p.apply input with
      | none =>
          intro r hr
          simp only [List.mem_cons] at hr
          rcases hr with rfl | hmem
          · simp
          · exact htail input r hmem
      | some y =>
          intro r hr
          simp only [List.mem_cons] at hr
          rcases hr with rfl | hmem
          · exact hp input y ha
          · exact htail y r hmem

/-- **两段默认 pipeline（常量折叠 → 化简）总 refinement**。 -/
theorem foldSimplifyPipeline_refines (alg : Alg) (input : Expr) :
    PipelineRefines (evalExprSem alg) [foldPass alg, simplifyPass alg] input
      (PipelineSpec.run [foldPass alg, simplifyPass alg] input).1
      (PipelineSpec.run [foldPass alg, simplifyPass alg] input).2 :=
  pipeline_refines (evalExprSem alg) [foldPass alg, simplifyPass alg]
    (by
      intro p hp
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hp
      rcases hp with rfl | rfl
      · exact foldPass_sound alg
      · exact simplifyPass_sound alg)
    input

/-- 正例锚点：两段默认 pipeline 的输出与输入同语义。 -/
theorem pipeline_positive (alg : Alg) (e : Expr) :
    SemEq (evalExprSem alg) e (PipelineSpec.run [foldPass alg, simplifyPass alg] e).1 :=
  (foldSimplifyPipeline_refines alg e).sem

/-- 反例锚点：把 `False` 改成 `True` 的坏 pass 不满足局部语义保持。 -/
theorem pipeline_negative : ¬ PassSound (evalExprSem .k3)
    { name := "flip", apply := fun _ => some (Expr.const 2), size := fun _ => 1 } := by
  intro h
  have hs := h (Expr.const 0) (Expr.const 2) rfl []
  have hbad : enc 0 ≠ enc 2 := by decide
  exact hbad (by simpa [evalExprSem, evalExpr] using hs)

end PipelineRefines
end TritFormal

-- @proof-triple positive: pipeline_positive
-- @proof-triple negative: pipeline_negative
-- @proof-triple hardened: foldSimplifyPipeline_refines