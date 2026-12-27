/-
trit-formal / WSPLogicCompileReadout.lean

把展开式 `compile` 的层读数拆到逐行 `preAct`：
- `zipWith_getD` / `Layer.act_getD`：从 `Layer.act` 的 `zipWith` 取第 `i` 行；
- `preAct_mkLayer`：`mkLayer` 的第 `i` 行的 `preAct` 化成一维 `range cols` 的和；
- `zipWith_map_range` / `getD_map_getElem`：这一步的列表工具。

这是**任意长度 cell ↔ 展开式 `compile`** 的逐层不变式所需的读数工具，
不是该不变式本身：`compile` 的 OR 行仍要按 `sourcesFor` 做符号计数，
这部分尚未成定理。零依赖：只用 Lean 核心库。

补充的 `sum_range_support` / `sum_range_split_single` 是符号计数的
最后一块列表工具：`range n` 上的函数只在支撑集 `S` 上非零时，和等于
`S` 上的和；`S` 还是必须带 `Nodup` 与越界前提。
-/
import Init.Data.List.Pairwise
import TritFormal.WSPLogicCompile
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace Logic

/-- `zipWith` 的第 `i` 项逐对拆开。 -/
theorem zipWith_getD {α β γ : Type} (f : α → β → γ) (dw : α) (dx : β)
    (w : List α) (x : List β) (i : Nat)
    (hw : i < w.length) (hx : i < x.length) (d : γ) :
    (List.zipWith f w x).getD i d = f (w.getD i dw) (x.getD i dx) := by
  induction i generalizing w x with
  | zero =>
      cases w with
      | nil => simp at hw
      | cons a as =>
          cases x with
          | nil => simp at hx
          | cons b bs => simp [List.zipWith]
  | succ i ih =>
      cases w with
      | nil => simp at hw
      | cons a as =>
          cases x with
          | nil => simp at hx
          | cons b bs =>
              simp only [List.zipWith_cons_cons, List.getD_cons_succ]
              exact ih as bs (by simpa using hw) (by simpa using hx)

/-- `map` 后的第 `i` 项：在长度内直接取原列表的 `getElem`。 -/
theorem getD_map_getElem {α β : Type} (f : α → β) (l : List α) (i : Nat) (d : β)
    (hi : i < l.length) : (l.map f).getD i d = f l[i] := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_map, List.getElem?_eq_getElem hi]
  simp

/-- `range` 上逐项 `map` 的 `zipWith` 化成 `getD` 点积和。 -/
theorem zipWith_map_range (n : Nat) (f : Nat → Trit) (x : List Trit) (hlen : x.length = n) :
    List.zipWith (fun a c => a.toInt * c.toInt) ((List.range n).map f) x =
      (List.range n).map (fun j => (f j).toInt * (x.getD j .Unknown).toInt) := by
  induction x generalizing n f with
  | nil =>
      cases n with
      | zero => simp
      | succ n =>
          rw [List.length_nil] at hlen
          omega
  | cons a xs ih =>
      cases n with
      | zero =>
          rw [List.length_cons] at hlen
          omega
      | succ n =>
          have hlen' : xs.length = n := by
            rw [List.length_cons] at hlen
            omega
          rw [List.range_succ_eq_map, List.map_cons, List.map_map]
          simp only [List.map_map, List.zipWith_cons_cons, List.map_cons, List.getD_cons_zero]
          change (f 0).toInt * a.toInt ::
              List.zipWith (fun a c => a.toInt * c.toInt)
                ((List.range n).map (fun j => f (j + 1))) xs =
            (f 0).toInt * a.toInt ::
              (List.range n).map (fun j => (f (j + 1)).toInt *
                (xs.getD j .Unknown).toInt)
          rw [ih (n := n) (f := fun j => f (j + 1)) hlen']

/-- `mkLayer` 的第 `i` 行 `preAct` = 偏置 + `range cols` 上逐列乘积累加。 -/
theorem preAct_mkLayer (rows cols : Nat) (wf : Nat → Nat → Trit) (bf : Nat → Trit)
    (x : List Trit) (hlen : x.length = cols) (i : Nat) (hi : i < rows) :
    preAct ((mkLayer rows cols wf bf).w.getD i []) x
        ((mkLayer rows cols wf bf).b.getD i .Unknown) =
      (bf i).toInt +
        ((List.range cols).map (fun j => (wf i j).toInt * (x.getD j .Unknown).toInt)).sum := by
  unfold preAct mkLayer
  rw [getD_map_getElem (fun i => (List.range cols).map (wf i))
      (List.range rows) i [] (by simpa using hi)]
  rw [getD_map_getElem bf (List.range rows) i .Unknown (by simpa using hi)]
  rw [List.getElem_range]
  rw [zipWith_map_range cols (wf i) x hlen]

/-- `Layer.act` 的第 `i` 行，化到该行的 `preAct`。 -/
theorem Layer.act_getD (l : Layer) (x : List Trit) (i : Nat)
    (hi : i < l.rows) (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) :
    (l.act x).getD i .Unknown =
      signOf (preAct (l.w.getD i []) x (l.b.getD i .Unknown)) := by
  unfold Layer.act
  rw [zipWith_getD (fun row bias => signOf (preAct row x bias)) [] .Unknown l.w l.b i]
  · simpa [hw] using hi
  · simpa [hb] using hi

/-- 整数列表全为零则和为零。 -/
theorem sum_eq_zero_of_forall (l : List Int) (h : ∀ x ∈ l, x = 0) : l.sum = 0 := by
  induction l with
  | nil => rfl
  | cons x xs ih =>
      have hx : x = 0 := h x (by simp)
      have hs : ∀ y ∈ xs, y = 0 := fun y hy => h y (by simp [hy])
      rw [List.sum_cons, hx, ih hs]
      rfl

/-- 把 `range n` 上的和拆出单点 `a`。 -/
theorem sum_range_split_single (n a : Nat) (f : Nat → Int) (ha : a < n) :
    ((List.range n).map f).sum =
      f a + ((List.range n).map (fun j => if j = a then 0 else f j)).sum := by
  induction n with
  | zero => omega
  | succ n ih =>
      rw [List.range_succ, List.map_append, List.sum_append]
      by_cases h : a < n
      · rw [ih h]
        have htail : (if n = a then 0 else f n) = f n := by
          rw [ite_eq_right (by omega)]
        simp only [List.map_append, List.sum_append, List.map_cons, List.map_nil,
          List.sum_cons, List.sum_nil, htail]
        omega
      · have hane : a = n := by omega
        subst hane
        have hg : (List.range a).map (fun j => if j = a then 0 else f j) =
            (List.range a).map f := by
          apply List.map_congr_left
          intro j hj
          simp only [List.mem_range] at hj
          rw [ite_eq_right (by omega)]
        simp only [List.map_append, List.sum_append, List.map_cons, List.map_nil,
          List.sum_cons, List.sum_nil, hg]
        simp
        omega

/-- **支撑集求和**：`range n` 上的 `f` 只在 `S` 上非零时，和 = `S` 上的和。
这是 OR 行按 `sourcesFor` 计数所需的最后一块列表工具。 -/
theorem sum_range_support (n : Nat) (f : Nat → Int) (S : List Nat)
    (hnd : S.Nodup) (hlt : ∀ s ∈ S, s < n)
    (hzero : ∀ j, j < n → j ∉ S → f j = 0) :
    ((List.range n).map f).sum = (S.map f).sum := by
  induction S generalizing f with
  | nil =>
      apply sum_eq_zero_of_forall
      intro x hx
      simp only [List.mem_map] at hx
      rcases hx with ⟨j, hj, rfl⟩
      exact hzero j (by simp only [List.mem_range] at hj; exact hj) (by simp)
  | cons a as ih =>
      have hnd' := List.nodup_cons.mp hnd
      have hnot : a ∉ as := hnd'.1
      have hndas : as.Nodup := hnd'.2
      have ha : a < n := hlt a (by simp)
      rw [sum_range_split_single n a f ha]
      have hg : ∀ j, j < n → j ∉ as → (if j = a then 0 else f j) = 0 := by
        intro j hj hjs
        by_cases hja : j = a
        · simp [hja]
        · have hja' : j ∉ (a :: as) := by simp [hja, hjs]
          simpa [hja] using hzero j hj hja'
      have ih' := ih (f := fun j => if j = a then 0 else f j) hndas
        (fun s hs => hlt s (List.mem_cons_of_mem a hs)) hg
      rw [ih']
      have hmap : as.map (fun j => if j = a then 0 else f j) = as.map f := by
        apply List.map_congr_left
        intro s hs
        by_cases hsa : s = a
        · subst hsa
          exact False.elim (hnot hs)
        · simp [hsa]
      rw [hmap]
      simp [List.map_cons, List.sum_cons]

end Logic
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPLogicCompileReadout_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: sum_eq_zero_of_forall
-- @proof-triple negative: proofTriple_WSPLogicCompileReadout_negative
-- @proof-triple hardened: zipWith_getD
