/-
trit-formal / WSPDiffExactRow.lean

`WSPDiffExact` 把 `swapRows` / `negateRow` 投影成“不动”，因为 `Patch::diff` 不产出
这两条。但它们在 Rust 里确实动 `bias_f32`：`swap_rows` 换两行、`negate_row` 翻一行的
符号位。本模块补上这一面的模型，回答两个问题：

1. **行级编辑不会清空幅度**。`stepMag` 给 `setBias` / `swapRows` / `negateRow` 各自
   的真实动作（清空 / 换位 / 取反），于是"非空幅度在没有任何 `setBias` 的补丁下保持
   非空"可以证：`[]` 这个目标只能由 `setBias` 造出来。这条正是 `reconcile` 里
   "目标为空、源不为空 ⇒ 需要一条清空编辑"的模型依据。
2. **投影会漏掉真实可达的状态**。`[3]` 经一条 `negateRow` 在 `stepMag` 下变成 `[-3]`，
   而 `WSPDiffExact.stepF32` 说它还是 `[3]`。两个定理并排放，用来钉住"可达性结论只对
   逐点补丁成立"这句话不是口头约定。

索引越界不在本模块的讨论范围：Lean 的 `List.set` 越界时原样返回（不会变长），Rust 侧由
`validate_one` 先挡住，`apply` 只会在合法索引上调用。
-/
import TritFormal.WSPDiffExact
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace DiffExactRow

open Trit
open DiffExact (Edit)

/-- 幅度（每行一个值）在单条编辑下的真实动作：只有 `setBias` 清空，行级编辑换位 / 取反，
其余逐点编辑不动。越界语义用 `List.set` / `getD` 的默认值，调用方保证索引合法。 -/
def stepMag : List Int → Edit → List Int
  | _, .setBias _ _ => []
  | f, .negateRow i => f.set i (-(f.getD i 0))
  | f, .swapRows a b => (f.set a (f.getD b 0)).set b (f.getD a 0)
  | f, _ => f

/-- 整串编辑对幅度的作用。 -/
def runMag (f : List Int) : List Edit → List Int
  | [] => f
  | e :: es => runMag (stepMag f e) es

/-- 非空表的 `List.set` 仍非空（Lean 的 `set` 不会把表变长，也不会清空）。 -/
theorem set_ne_nil (l : List Int) (i : Nat) (x : Int) (h : l ≠ []) : l.set i x ≠ [] := by
  cases l with
  | nil => exact absurd rfl h
  | cons a t => cases i <;> simp

/-- 没有 `setBias` 的编辑不会清空非空幅度。 -/
theorem stepMag_ne_nil (f : List Int) (hf : f ≠ []) (e : Edit)
    (h : ∀ i t, e ≠ .setBias i t) : stepMag f e ≠ [] := by
  cases e with
  | setBias i t => exact absurd rfl (h i t)
  | negateRow i => exact set_ne_nil f i _ hf
  | swapRows a b => exact set_ne_nil _ b _ (set_ne_nil f a _ hf)
  | setTrit i t => exact hf
  | setScale i s => exact hf
  | setTile i t => exact hf

/-- **`[]` 只能由 `setBias` 造出来**：补丁里没有 `setBias`、起始幅度非空，则跑完仍非空。 -/
theorem runMag_ne_nil (f : List Int) (hf : f ≠ []) (p : List Edit)
    (h : ∀ e ∈ p, ∀ i t, e ≠ .setBias i t) : runMag f p ≠ [] := by
  induction p generalizing f with
  | nil => simpa [runMag] using hf
  | cons e es ih =>
      have hstep : stepMag f e ≠ [] :=
        stepMag_ne_nil f hf e (h e (by simp))
      have hrest : ∀ e' ∈ es, ∀ i t, e' ≠ .setBias i t :=
        fun e' he' => h e' (by simp [he'])
      simpa [runMag] using ih (stepMag f e) hstep hrest

/-- 一条 `setBias` 确实把幅度打成空。 -/
theorem stepMag_setBias (f : List Int) (i : Nat) (t : Trit) :
    stepMag f (.setBias i t) = [] := rfl

/-- **清空一定来自 `setBias`**：非空幅度跑成空，补丁里必然有一条 `setBias`。 -/
theorem runMag_nil_imp_mem_setBias (f : List Int) (hf : f ≠ []) (p : List Edit)
    (h : runMag f p = []) : ∃ e ∈ p, ∃ i t, e = .setBias i t := by
  apply Classical.byContradiction
  intro hc
  have hnone : ∀ e ∈ p, ∀ i t, e ≠ .setBias i t := by
    intro e he i t hEq
    exact hc ⟨e, he, i, t, hEq⟩
  exact runMag_ne_nil f hf p hnone h

/-- 行级编辑的可达性：`[3]` 经一条 `negateRow` 到 `[-3]`。 -/
theorem negateRow_reaches_sign_flip : stepMag [3] (.negateRow 0) = [-3] := by
  decide

/-- 同一对输入在投影模型里仍是 `[3]`——这就是 `Pointwise` 前提要排掉的那一类。 -/
theorem projection_misses_sign_flip :
    DiffExact.runF32 [3] [.negateRow 0] = [3] := by
  decide

/-- 换位同理：`[1, 2]` 交换两行后是 `[2, 1]`，投影模型说不动。 -/
theorem swapRows_reaches_permutation :
    stepMag [1, 2] (.swapRows 0 1) = [2, 1] := by
  decide

/-- 同一对输入在投影模型里仍是 `[1, 2]`。 -/
theorem projection_misses_permutation :
    DiffExact.runF32 [1, 2] [.swapRows 0 1] = [1, 2] := by
  decide

end DiffExactRow
end WSP
end TritFormal

-- @proof-triple positive: stepMag_setBias
-- @proof-triple negative: runMag_ne_nil
-- @proof-triple hardened: negateRow_reaches_sign_flip
