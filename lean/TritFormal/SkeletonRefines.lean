/-
trit-formal / SkeletonRefines.lean

**`trit-ir::skeleton` 的隔离 refinement 证明**
（对应 `crates/trit-ir/src/skeleton.rs`）。

证明口径：
- 行预处理（`lines()` / `trim()` / 过滤空行 / `split_whitespace`）和
  `str::parse::<usize>()` 的词法细节由
  `crates/trit-ir/tests/skeleton_anchor.rs` 的真实 Rust 断言承接；
  本证明从已规范化的 `List Line` 开始；
- `renderRow` 的行为与 `RenderRowShape` 一一对应：`var` / `const` /
  `not` 只要三个 token，其余算子必须四个 token；任一缺失返回 `none`；
- `takeExact` 成功时取到的行数恰为请求的 `count`；
- `renderRowsGo` 成功时输出行数与输入行数相同，顺序保持；
- `skeletonLines` 的最外层结果与“找到首个 `nodes ...` 头行 → 解析计数 →
  取足 `count` 行 → 全部渲染成功 → 用 `;` 连接”的声明式分解等价。
-/

import TritFormal.Spec.SkeletonSpec

namespace TritFormal
namespace SkeletonRefines

open SkeletonSpec

theorem sVar_ne_sConst : sVar ≠ sConst := by decide
theorem sVar_ne_sNot : sVar ≠ sNot := by decide
theorem sConst_ne_sVar : sConst ≠ sVar := fun h => sVar_ne_sConst h.symm
theorem sConst_ne_sNot : sConst ≠ sNot := by decide
theorem sNot_ne_sVar : sNot ≠ sVar := fun h => sVar_ne_sNot h.symm

theorem renderRow_shape_iff (row : Line) (out : Word) :
    renderRow row = some out ↔ RenderRowShape row out := by
  unfold renderRow RenderRowShape
  cases row with
  | nil => simp
  | cons x xs =>
      cases xs with
      | nil => simp
      | cons kind rest1 =>
          cases rest1 with
          | nil => simp
          | cons a rest =>
              by_cases hv : kind = sVar
              · simp [hv, sVar_ne_sConst, sVar_ne_sNot, eq_comm]
              · by_cases hc : kind = sConst
                · have hcs : kind ≠ sVar := hv
                  simp [hc, sConst_ne_sVar, sConst_ne_sNot, eq_comm]
                · by_cases hn : kind = sNot
                  · simp [hn, sNot_ne_sVar, sConst_ne_sNot, eq_comm]
                  · cases rest with
                    | nil => simp [hv, hc, hn]
                    | cons b bs => simp [hv, hc, hn, eq_comm]

theorem takeExact_length (n : Nat) (xs ys : List Line)
    (h : takeExact n xs = some ys) : ys.length = n := by
  induction n generalizing xs ys with
  | zero =>
      simp [takeExact] at h
      subst h
      rfl
  | succ n ih =>
      cases xs with
      | nil => simp [takeExact] at h
      | cons x xs =>
          cases ht : takeExact n xs with
          | none =>
              rw [takeExact, ht] at h
              simp at h
          | some zs =>
              rw [takeExact, ht] at h
              simp at h
              subst h
              simp [ih xs zs ht]

theorem renderRowsGo_length (rows : List Line) (outs : List Word)
    (h : renderRowsGo rows = some outs) : outs.length = rows.length := by
  induction rows generalizing outs with
  | nil =>
      simp [renderRowsGo] at h
      subst h
      rfl
  | cons r rs ih =>
      unfold renderRowsGo at h
      cases hr : renderRow r with
      | none =>
          rw [hr] at h
          simp at h
      | some x =>
          cases hs : renderRowsGo rs with
          | none =>
              rw [hr, hs] at h
              simp at h
          | some xs =>
              rw [hr, hs] at h
              simp at h
              subst h
              simp [ih xs hs]

theorem skeletonLines_some_iff (lines : List Line) (out : Word) :
    skeletonLines lines = some out ↔ SkeletonDecomp lines out := by
  unfold skeletonLines SkeletonDecomp
  cases hf : findHeaderLine lines with
  | none =>
      simp only [hf]
      constructor
      · intro h
        cases h
      · intro d
        cases d with
        | intro w =>
            have hdr := w.header
            rw [hf] at hdr
            cases hdr
  | some p =>
      cases p with
      | mk line rest =>
          simp only [hf]
          cases hp : parseHeaderTokens line with
          | none =>
              simp only [hp]
              constructor
              · intro h
                cases h
              · intro d
                cases d with
                | intro w =>
                    have hdr := w.header
                    rw [hf] at hdr
                    cases hdr
                    have hpa := w.parse
                    rw [hp] at hpa
                    cases hpa
          | some count =>
              simp only [hp]
              cases ht : takeExact count rest with
              | none =>
                  simp only [ht]
                  constructor
                  · intro h
                    cases h
                  · intro d
                    cases d with
                    | intro w =>
                        have hdr := w.header
                        rw [hf] at hdr
                        cases hdr
                        have hpa := w.parse
                        rw [hp] at hpa
                        cases hpa
                        have htk := w.take
                        rw [ht] at htk
                        cases htk
              | some rows =>
                  simp only [ht]
                  cases hr : renderRowsGo rows with
                  | none =>
                      simp only [hr]
                      constructor
                      · intro h
                        cases h
                      · intro d
                        cases d with
                        | intro w =>
                            have hdr := w.header
                            rw [hf] at hdr
                            cases hdr
                            have hpa := w.parse
                            rw [hp] at hpa
                            cases hpa
                            have htk := w.take
                            rw [ht] at htk
                            cases htk
                            have hrd := w.render
                            rw [hr] at hrd
                            cases hrd
                  | some outs =>
                      simp only [hr]
                      constructor
                      · intro h
                        simp only [Option.some.injEq] at h
                        exact ⟨⟨line, rest, count, rows, outs, hf, hp, ht, hr, h.symm⟩⟩
                      · intro d
                        cases d with
                        | intro w =>
                            cases w with
                            | mk line2 rest2 count2 rows2 outs2 hdr hpa htk hrd hout =>
                                rw [hf] at hdr
                                cases hdr
                                rw [hp] at hpa
                                cases hpa
                                rw [ht] at htk
                                cases htk
                                rw [hr] at hrd
                                cases hrd
                                exact congrArg some hout.symm

theorem skeleton_refines (lines : List Line) : SkeletonRefines lines := by
  refine ⟨skeletonLines_some_iff lines, renderRow_shape_iff,
    takeExact_length, renderRowsGo_length⟩

/-! ### 证明三件套锚点 -/

private def wNodes : Word := [110, 111, 100, 101, 115]
private def wVar : Word := [118, 97, 114]
private def wConst : Word := [99, 111, 110, 115, 116]
private def wAnd : Word := [97, 110, 100]
private def wA : Word := [97]
private def wZero : Word := [48]
private def wOne : Word := [49]
private def wThree : Word := [51]

/-- 正例锚点：`nodes 3` 与三行 var/const/and。 -/
theorem skeleton_positive :
    skeletonLines
      [ [wNodes, wThree],
        [wZero, wVar, wA],
        [wOne, wConst, wOne],
        [wZero, wAnd, wZero, wOne] ] =
    some [118, 97, 114, 58, 97, 59, 99, 111, 110, 115, 116, 58, 49, 59,
          97, 110, 100, 58, 48, 44, 49] := by
  decide

/-- 反例锚点：行数不足、坏算子缺参数都返回 `none`。 -/
theorem skeleton_negative :
    skeletonLines
      [ [wNodes, wThree],
        [wZero, wVar, wA] ] = none ∧
    skeletonLines
      [ [wNodes, wOne],
        [wZero, wAnd, wZero] ] = none ∧
    skeletonLines
      [ [wNodes, wOne],
        [wZero, wVar, wA] ] ≠ none := by
  decide

-- @proof-triple positive: skeleton_positive
-- @proof-triple negative: skeleton_negative
-- @proof-triple hardened: skeleton_refines

end SkeletonRefines
end TritFormal