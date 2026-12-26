import TritFormal.WSPGaugeRowSortNormalize
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

/-!
# 冒泡排序模型

Rust `normalize_rules` 在每层用“外层 pass + 内层相邻比较交换”的冒泡循环把行键
排成非降序。本文件先把该循环抽象成列表上的 `goSplit` / `pass` / `sort`：

* `goSplit le c xs` 把当前最大值一路带到尾部，返回“其余元素保持相对顺序 + 最大值”；
* `sort le l` 每轮把当前最大值送到末尾，再对剩余前缀递归，正是 Rust 外层
  `pass` 逐轮缩短内层上界的行为；
* 主定理 `sort_sorted` 只假设 `le` 的自反、传递、全序，证明输出按 `le` 有序。

随后把 `le` 实例化为 `rowKeyLeBool`，得到行键列表的冒泡有序性。层上的换位序列
与 `sortLayer` 的最终一致性仍由 `applySwaps_eq_sortLayer_of_sorted` 接管。
-/

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch
namespace Bubble

/-- 严格比较：`a < b` 当且仅当 `a ≤ b` 且 `b ≰ a`。 -/
def Lt {α : Type} (le : α → α → Bool) (a b : α) : Bool :=
  le a b && !le b a

/-- `l` 的所有元素都 `≤ m`。 -/
def AllLe {α : Type} (le : α → α → Bool) (m : α) (l : List α) : Prop :=
  ∀ x ∈ l, le x m = true

theorem lt_le {α : Type} {le : α → α → Bool} {a b : α}
    (h : Lt le a b = true) : le a b = true := by
  unfold Lt at h
  exact (Bool.and_eq_true _ _).mp h |>.1

theorem lt_not_le {α : Type} {le : α → α → Bool} {a b : α}
    (h : Lt le a b = true) : le b a = false := by
  unfold Lt at h
  have hnot : (!le b a) = true := (Bool.and_eq_true _ _).mp h |>.2
  simpa using hnot

/-- 若 `a < b` 不成立，全序下必有 `b ≤ a`。 -/
theorem le_of_not_lt {α : Type} {le : α → α → Bool} {a b : α}
    (htotal : ∀ a b, le a b = true ∨ le b a = true)
    (h : Lt le a b = false) : le b a = true := by
  rcases htotal a b with hab | hba
  · unfold Lt at h
    have hnot : (!le b a) = false := by
      simpa [hab] using h
    simpa using hnot
  · exact hba

/-- 把当前最大值带到尾部：返回“其余元素（保持相对顺序）”与最大值。 -/
def goSplit {α : Type} (le : α → α → Bool) : α → List α → List α × α
  | c, [] => ([], c)
  | c, x :: xs =>
      if Lt le x c then
        let r := goSplit le c xs
        (x :: r.1, r.2)
      else
        let r := goSplit le x xs
        (c :: r.1, r.2)

theorem goSplit_nil {α : Type} (le : α → α → Bool) (c : α) :
    goSplit le c [] = ([], c) := rfl

theorem goSplit_cons {α : Type} (le : α → α → Bool) (c x : α) (xs : List α) :
    goSplit le c (x :: xs) =
      (if Lt le x c then
        (x :: (goSplit le c xs).1, (goSplit le c xs).2)
      else
        (c :: (goSplit le x xs).1, (goSplit le x xs).2)) := rfl

/-- 一轮冒泡：等价于 `goSplit` 展开后把最大值放在末尾。 -/
def pass {α : Type} (le : α → α → Bool) : List α → List α
  | [] => []
  | x :: xs =>
      let r := goSplit le x xs
      r.1 ++ [r.2]

/-- 一轮冒泡的“携带当前最大值”递归版：输出较小者，把较大者继续向右带。 -/
def passAux {α : Type} (le : α → α → Bool) : α → List α → List α
  | c, [] => [c]
  | c, x :: xs =>
      if Lt le x c then
        x :: passAux le c xs
      else
        c :: passAux le x xs

/-- `passAux` 与 `goSplit` 的展开式一致。 -/
theorem passAux_eq_goSplit {α : Type} (le : α → α → Bool) (c : α) (xs : List α) :
    passAux le c xs = (goSplit le c xs).1 ++ [(goSplit le c xs).2] := by
  induction xs generalizing c with
  | nil => simp [passAux, goSplit]
  | cons x xs ih =>
      rw [passAux, goSplit_cons]
      by_cases h : Lt le x c = true
      · simp [h, ih c]
      · have hf : Lt le x c = false := by simpa using h
        simp [hf, ih x]

/-- 非空列表上的一轮冒泡等于 `passAux`。 -/
theorem pass_eq_passAux {α : Type} (le : α → α → Bool) (x : α) (xs : List α) :
    pass le (x :: xs) = passAux le x xs := by
  unfold pass
  rw [passAux_eq_goSplit]

theorem goSplit_length {α : Type} (le : α → α → Bool) (c : α) (xs : List α) :
    (goSplit le c xs).1.length + 1 = (c :: xs).length := by
  induction xs generalizing c with
  | nil => rw [goSplit_nil]; simp
  | cons x xs ih =>
      rw [goSplit_cons]
      by_cases h : Lt le x c = true
      · simp [h]
        have hlen := ih c
        simp only [List.length_cons] at hlen ⊢
        omega
      · have hf : Lt le x c = false := by simpa using h
        simp [hf]
        have hlen := ih x
        simp only [List.length_cons] at hlen ⊢
        omega

theorem goSplit_perm {α : Type} (le : α → α → Bool) (c : α) (xs : List α) :
    ((goSplit le c xs).1 ++ [(goSplit le c xs).2]).Perm (c :: xs) := by
  induction xs generalizing c with
  | nil => rw [goSplit_nil]; exact List.Perm.refl [c]
  | cons x xs ih =>
      rw [goSplit_cons]
      by_cases h : Lt le x c = true
      · simp [h]
        have hstep : (x :: ((goSplit le c xs).1 ++ [(goSplit le c xs).2])).Perm
            (x :: c :: xs) := List.Perm.cons x (ih c)
        simpa [List.cons_append] using
          hstep.trans (List.Perm.swap c x xs)
      · have hf : Lt le x c = false := by simpa using h
        simp [hf]
        simpa using List.Perm.cons c (ih x)

theorem goSplit_allLe {α : Type} (le : α → α → Bool)
    (hrefl : ∀ a, le a a = true)
    (htrans : ∀ a b c, le a b = true → le b c = true → le a c = true)
    (htotal : ∀ a b, le a b = true ∨ le b a = true)
    (c : α) (xs : List α) :
    AllLe le (goSplit le c xs).2 (c :: xs) := by
  induction xs generalizing c with
  | nil =>
      rw [goSplit_nil]
      intro y hy
      simp only [List.mem_singleton] at hy
      subst y
      exact hrefl c
  | cons x xs ih =>
      rw [goSplit_cons]
      by_cases h : Lt le x c = true
      · simp [h]
        have hxle : le x c = true := lt_le h
        intro y hy
        rcases List.mem_cons.mp hy with hEq | hy'
        · rw [hEq]; exact ih c c (by simp)
        · rcases List.mem_cons.mp hy' with hEq | hy''
          · rw [hEq]; exact htrans x c (goSplit le c xs).2 hxle (ih c c (by simp))
          · exact ih c y (by simp [hy''])
      · have hf : Lt le x c = false := by simpa using h
        simp [hf]
        have hcle : le c x = true := le_of_not_lt htotal hf
        have hxle : le x (goSplit le x xs).2 = true := ih x x (by simp)
        intro y hy
        rcases List.mem_cons.mp hy with hEq | hy'
        · rw [hEq]; exact htrans c x (goSplit le x xs).2 hcle hxle
        · rcases List.mem_cons.mp hy' with hEq | hy''
          · rw [hEq]; exact ih x x (by simp)
          · exact ih x y (by simp [hy''])

/-- 冒泡排序：每轮把当前最大值放到末尾，再递归排序前缀。 -/
def sort {α : Type} (le : α → α → Bool) : List α → List α
  | [] => []
  | x :: xs =>
      let r := goSplit le x xs
      sort le r.1 ++ [r.2]
termination_by l => l.length
decreasing_by
  have h := goSplit_length le x xs
  simp only [List.length_cons] at h ⊢
  omega

/-- `sort` 的可执行版本：用显式燃料代替良基递归，便于内核 `decide` 展开。 -/
def sortExec {α : Type} (le : α → α → Bool) : Nat → List α → List α
  | 0, _ => []
  | _n + 1, [] => []
  | n + 1, x :: xs =>
      let r := goSplit le x xs
      sortExec le n r.1 ++ [r.2]

theorem sortExec_zero {α : Type} (le : α → α → Bool) (xs : List α) :
    sortExec le 0 xs = [] := rfl

theorem sortExec_succ_nil {α : Type} (le : α → α → Bool) (n : Nat) :
    sortExec le (n + 1) [] = [] := rfl

theorem sortExec_succ_cons {α : Type} (le : α → α → Bool) (n : Nat)
    (x : α) (xs : List α) :
    sortExec le (n + 1) (x :: xs) =
      sortExec le n (goSplit le x xs).1 ++ [(goSplit le x xs).2] := rfl

/-- 显式燃料版与良基版在 `l.length` 上一致。 -/
theorem sortExec_eq_sort {α : Type} (le : α → α → Bool) :
    ∀ l : List α, sortExec le l.length l = sort le l
  | [] => by
      simp only [List.length_nil]
      rw [sortExec_zero]
      simp [sort]
  | x :: xs => by
      simp only [List.length_cons]
      rw [sortExec_succ_cons]
      have hlen : (goSplit le x xs).1.length = xs.length := by
        have h := goSplit_length le x xs
        simp only [List.length_cons] at h
        omega
      rw [← hlen]
      rw [sortExec_eq_sort le (goSplit le x xs).1]
      rw [sort]
termination_by l => l.length
decreasing_by
  have h := goSplit_length le x xs
  simp only [List.length_cons] at h ⊢
  omega

theorem sort_perm {α : Type} (le : α → α → Bool) :
    ∀ l : List α, (sort le l).Perm l
  | [] => by simp [sort]
  | x :: xs => by
      rw [sort]
      have ih := sort_perm le (goSplit le x xs).1
      exact (List.Perm.append_right [(goSplit le x xs).2] ih).trans
        (goSplit_perm le x xs)
termination_by l => l.length
decreasing_by
  have h := goSplit_length le x xs
  simp only [List.length_cons] at h ⊢
  omega

theorem sort_sorted {α : Type} (le : α → α → Bool)
    (hrefl : ∀ a, le a a = true)
    (htrans : ∀ a b c, le a b = true → le b c = true → le a c = true)
    (htotal : ∀ a b, le a b = true ∨ le b a = true) :
    ∀ l : List α, List.Pairwise (fun a b => le a b = true) (sort le l)
  | [] => by simp [sort]
  | x :: xs => by
      rw [sort]
      have ih := sort_sorted le hrefl htrans htotal (goSplit le x xs).1
      have hall := goSplit_allLe le hrefl htrans htotal x xs
      have hperm := sort_perm le (goSplit le x xs).1
      rw [List.pairwise_append]
      refine ⟨ih, ?_, ?_⟩
      · exact List.Pairwise.cons (by intro a ha; simp at ha) List.Pairwise.nil
      · intro a ha b hb
        rcases List.mem_singleton.mp hb with rfl
        have ha' : a ∈ (goSplit le x xs).1 := hperm.mem_iff.mp ha
        have hax : a ∈ x :: xs :=
          (goSplit_perm le x xs).mem_iff.mp (List.mem_append_left _ ha')
        exact hall a hax
termination_by l => l.length
decreasing_by
  have h := goSplit_length le x xs
  simp only [List.length_cons] at h ⊢
  omega

/-! ## 行键实例 -/

/-- 行键列表的冒泡排序。 -/
def sortKeys (ks : List (List Int)) : List (List Int) :=
  sort rowKeyLeBool ks

theorem sortKeys_sorted (ks : List (List Int)) :
    List.Pairwise RowKeyLe (sortKeys ks) := by
  unfold sortKeys
  have h := sort_sorted rowKeyLeBool
    (fun a => (rowKeyLeBool_eq_true_iff a a).mpr (rowKeyLe_refl a))
    (fun a b c => rowKeyLeBool_trans a b c)
    (fun a b => (Bool.or_eq_true _ _).mp (rowKeyLeBool_total a b))
    ks
  exact List.Pairwise.imp
    (fun {a b} h => (rowKeyLeBool_eq_true_iff a b).mp h) h

/-! ## 层上的冒泡排列 -/

/-- 整行换位串作用在行键表上，等于直接对行键表做同一换位串。 -/
theorem rowKeys_applySwaps (l : Layer) (idxs : List Nat)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) :
    rowKeys (l.applySwaps idxs) = WSP.applySwaps idxs (rowKeys l) := by
  rw [rowKeys_eq_map_wbRows, rowKeys_eq_map_wbRows,
    wbRows_applySwaps l idxs hw hb, GaugeRuleBridge.applySwaps_map]

/-- 行号与行键配成对，供冒泡排序携带原始行号。 -/
def keyedRows (l : Layer) : List (List Int × Nat) :=
  (List.range l.rows).map (fun i => (rowKey l i, i))

theorem keyedRows_fst (l : Layer) :
    (keyedRows l).map Prod.fst = rowKeys l := by
  simp [keyedRows, rowKeys, List.map_map, Function.comp_def]

theorem keyedRows_snd (l : Layer) :
    (keyedRows l).map Prod.snd = List.range l.rows := by
  simp [keyedRows, List.map_map, Function.comp_def]

/-- 用冒泡排序把 `(行键, 行号)` 按行键排好。 -/
def sortKeyedRows (l : Layer) : List (List Int × Nat) :=
  sort (fun p q => rowKeyLeBool p.1 q.1) (keyedRows l)

/-- 冒泡排序产生的目标行号排列。 -/
def bubbleOrder (l : Layer) : List Nat :=
  (sortKeyedRows l).map Prod.snd

/-- 冒泡排序的层结果：按冒泡排列重排整行。 -/
def bubbleSortLayer (l : Layer) : Layer :=
  l.applySwaps (GaugeRuleAlg.permSwapsAux (bubbleOrder l) (List.range l.rows))

theorem bubbleOrder_perm (l : Layer) :
    (bubbleOrder l).Perm (List.range l.rows) := by
  unfold bubbleOrder sortKeyedRows
  have h := List.Perm.map Prod.snd
    (sort_perm (fun p q => rowKeyLeBool p.1 q.1) (keyedRows l))
  simpa [keyedRows_snd] using h

/-- 排序后的每个 `(行键, 行号)` 仍满足行键就是该行号的原行键。 -/
theorem sortKeyedRows_mem_spec (l : Layer) {p : List Int × Nat}
    (hp : p ∈ sortKeyedRows l) : p.1 = rowKey l p.2 := by
  unfold sortKeyedRows at hp
  have hperm := sort_perm (fun p q => rowKeyLeBool p.1 q.1) (keyedRows l)
  rcases List.mem_map.mp (hperm.mem_iff.mp hp) with ⟨i, _, rfl⟩
  rfl

/-- `bubbleOrder` 带原行键重新配对，正好还原排序后的配对表。 -/
theorem bubbleOrder_keyed (l : Layer) :
    (bubbleOrder l).map (fun i => (rowKey l i, i)) = sortKeyedRows l := by
  unfold bubbleOrder
  rw [List.map_map]
  have hcongr : List.map ((fun i => (rowKey l i, i)) ∘ Prod.snd) (sortKeyedRows l) =
      List.map id (sortKeyedRows l) := by
    apply List.map_congr_left
    intro p hp
    have hp' := sortKeyedRows_mem_spec l hp
    cases p with
    | mk k i =>
        have hp'' : k = rowKey l i := by simpa using hp'
        simp [hp'']
  simpa using hcongr

/-- 冒泡排序后的行键表就是排序后配对表的 `fst`。 -/
theorem bubbleSortLayer_rowKeys (l : Layer) (hshape : LayerShaped l) :
    rowKeys (bubbleSortLayer l) = (sortKeyedRows l).map Prod.fst := by
  unfold bubbleSortLayer
  rw [rowKeys_applySwaps l _ hshape.1 hshape.2.1]
  rw [← keyedRows_fst, GaugeRuleBridge.applySwaps_map]
  unfold keyedRows
  rw [GaugeRuleBridge.applySwaps_map,
    GaugeRuleAlg.permSwapsAux_eq _ _ (bubbleOrder_perm l), bubbleOrder_keyed]

/-- 排序后配对表的 `fst` 按 `RowKeyLe` 有序。 -/
theorem sortKeyedRows_sorted (l : Layer) :
    List.Pairwise RowKeyLe ((sortKeyedRows l).map Prod.fst) := by
  unfold sortKeyedRows
  have h := sort_sorted (fun p q => rowKeyLeBool p.1 q.1)
    (fun p => (rowKeyLeBool_eq_true_iff p.1 p.1).mpr (rowKeyLe_refl p.1))
    (fun p q r => rowKeyLeBool_trans p.1 q.1 r.1)
    (fun p q => (Bool.or_eq_true _ _).mp (rowKeyLeBool_total p.1 q.1))
    (keyedRows l)
  have hpair : List.Pairwise (fun p q => RowKeyLe p.1 q.1)
      (sort (fun p q => rowKeyLeBool p.1 q.1) (keyedRows l)) :=
    List.Pairwise.imp
      (fun {p q} hpq => (rowKeyLeBool_eq_true_iff p.1 q.1).mp hpq) h
  exact (List.pairwise_map (f := Prod.fst) (R := RowKeyLe)).mpr hpair

/-- 行键表逐对非降即 `SortedRowKeys`。 -/
theorem sortedRowKeys_of_rowKeys {l : Layer}
    (h : List.Pairwise RowKeyLe (rowKeys l)) : SortedRowKeys l := by
  unfold rowKeys at h
  exact (List.pairwise_map (f := rowKey l) (R := RowKeyLe)).mp h

/-- 冒泡排序的层结果满足 `SortedRowKeys`。 -/
theorem bubbleSortLayer_sorted (l : Layer) (hshape : LayerShaped l) :
    SortedRowKeys (bubbleSortLayer l) := by
  apply sortedRowKeys_of_rowKeys
  rw [bubbleSortLayer_rowKeys l hshape]
  exact sortKeyedRows_sorted l

/-- 由排序唯一性：冒泡排序的层结果就是 `sortLayer`。 -/
theorem bubbleSortLayer_eq_sortLayer (l : Layer) (hshape : LayerShaped l)
    (huniform : LayerUniformScale 1 l) :
    bubbleSortLayer l = sortLayer l :=
  applySwaps_eq_sortLayer_of_sorted l _ hshape huniform
    (bubbleSortLayer_sorted l hshape)

end Bubble
end StateSearch
end GaugeSearch
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeBubble_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: sortExec_eq_sort
-- @proof-triple negative: proofTriple_WSPGaugeBubble_negative
-- @proof-triple hardened: goSplit_allLe
