/-
trit-formal / WspPatch.lean

`trit-wspace` 的补丁事务：`Patch` 先**整批校验**，再按顺序应用；任一条越界就整批拒绝，
不留半改状态（`edit.rs` 文档：“补丁是事务，失败不改工件”）。

模型范围（如实）：

- 只覆盖 `SetTrit` 一种原子编辑组成的补丁；`SetBias` / `SetScale` / `SwapRows` /
  `NegateRow` / `SetTile` / `FillTile` 还没进这个文件；
- 因此 `crates/trit-wspace/src/edit.rs` 仍留在 `.github/lean-pending.txt`，不认领。

证明了什么：

- `applyAll_none_of_invalid`：补丁里只要有一条在原层上越界，整批应用就是 `none`——
  不存在“前面几条已经写进去”的中间态；
- `applyAll_some_of_valid`：每条都在界内，则整批一定能应用成功（返回某个层）。
- 两条合起来就是“事务”：`none` ⇔ 至少一条越界，`some` ⇔ 全部在界内。

用 `WspCore.setTrit` 的越界语义与“写不改形状”两条事实：`setTrit` 只改 `w`，`rows` /
`cols` 原样，所以对原层成立的在界判断，对应用过程中的每一层也一样成立。
-/

import TritFormal.WspCore
import Init.RCases
import Init.NotationExtra

/-- 一条只写权重的原子编辑。 -/
structure TritEdit where
  /-- 行号。 -/
  row : Nat
  /-- 列号。 -/
  col : Nat
  /-- 目标值。 -/
  to : WTrit
  deriving DecidableEq, Repr

namespace TritEdit

/-- 在原层上是否越界；`Patch` 的整批校验用的就是这个判断。 -/
def InBounds (L : WLayer) (e : TritEdit) : Prop :=
  e.row < L.rows ∧ e.col < L.cols

end TritEdit

/-- 单条编辑：就是 `WLayer.setTrit`。 -/
def applyOne (L : WLayer) (e : TritEdit) : Option WLayer :=
  L.setTrit e.row e.col e.to

/-- 按顺序应用一组编辑；任一步返回 `none` 就整批 `none`。 -/
def applyAll : WLayer → List TritEdit → Option WLayer
  | L, [] => some L
  | L, e :: es =>
      match applyOne L e with
      | none => none
      | some L' => applyAll L' es

/-- 写权重不动行数。 -/
theorem setTrit_rows {L L' : WLayer} {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') : L'.rows = L.rows := by
  unfold WLayer.setTrit at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    rfl
  · simp at h

/-- 写权重不动列数。 -/
theorem setTrit_cols {L L' : WLayer} {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') : L'.cols = L.cols := by
  unfold WLayer.setTrit at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    rfl
  · simp at h

/-- 单条编辑成功 ⇔ 在界内。 -/
theorem setTrit_isSome_iff {L : WLayer} {row col : Nat} {to : WTrit} :
    (L.setTrit row col to).isSome ↔ row < L.rows ∧ col < L.cols := by
  unfold WLayer.setTrit
  by_cases h : row < L.rows ∧ col < L.cols
  · simp [h]
  · simp [h]

/-- 补丁里有一条越界 ⇒ 整批 `none`：没有半改状态。 -/
theorem applyAll_none_of_invalid {L : WLayer} {es : List TritEdit} {e : TritEdit}
    (hmem : e ∈ es) (hinv : ¬ TritEdit.InBounds L e) :
    applyAll L es = none := by
  induction es generalizing L with
  | nil => simp at hmem
  | cons x xs ih =>
      rw [List.mem_cons] at hmem
      rcases hmem with hhead | htail
      · subst hhead
        have hone : applyOne L e = none := by
          unfold applyOne WLayer.setTrit
          split
          · rename_i hb
            exact absurd hb (by simpa [TritEdit.InBounds] using hinv)
          · rfl
        unfold applyAll
        rw [hone]
      · unfold applyAll applyOne
        cases hset : L.setTrit x.row x.col x.to with
        | none => rfl
        | some L' =>
            have hrows : L'.rows = L.rows := setTrit_rows hset
            have hcols : L'.cols = L.cols := setTrit_cols hset
            have hinv' : ¬ TritEdit.InBounds L' e := by
              unfold TritEdit.InBounds at hinv ⊢
              simpa [hrows, hcols] using hinv
            exact ih htail hinv'

/-- 每条都在界内 ⇒ 整批一定能应用成功。 -/
theorem applyAll_some_of_valid (L : WLayer) (es : List TritEdit)
    (h : ∀ e ∈ es, TritEdit.InBounds L e) :
    ∃ L', applyAll L es = some L' := by
  induction es generalizing L with
  | nil => exact ⟨L, rfl⟩
  | cons x xs ih =>
      have hx : TritEdit.InBounds L x := h x (by simp)
      have hsome : (L.setTrit x.row x.col x.to).isSome := by
        rw [setTrit_isSome_iff]
        exact hx
      obtain ⟨L', hL'⟩ := Option.isSome_iff_exists.mp hsome
      have hrows : L'.rows = L.rows := setTrit_rows hL'
      have hcols : L'.cols = L.cols := setTrit_cols hL'
      have htail : ∀ e ∈ xs, TritEdit.InBounds L' e := by
        intro e he
        unfold TritEdit.InBounds at h ⊢
        have hle := h e (by simp [he])
        simpa [hrows, hcols] using hle
      obtain ⟨L'', hL''⟩ := ih L' htail
      refine ⟨L'', ?_⟩
      unfold applyAll applyOne
      rw [hL']
      exact hL''

-- @proof-triple positive: setTrit_isSome_iff
-- @proof-triple negative: applyAll_none_of_invalid
-- @proof-triple hardened: setTrit_rows
