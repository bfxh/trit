import TritFormal.WSPGaugeBubble
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

set_option maxRecDepth 100000

/-!
# Rust 冒泡循环的可执行模型与有限证书

`WSPGaugeBubble` 证明了抽象冒泡 `sort` 的有序性，并用 `permSwapsAux` 实现同一个
最终行号排列；Rust `normalize_rules` 的真实循环仍是“外层 pass + 内层相邻比较
交换”的 `order` 数组。本文件把这条循环逐字建模：

* `rustStep`：比较 `keys[order[j]]` 与 `keys[order[j+1]]`，严格逆序时交换
  `order[j] / order[j+1]`；
* `rustPass`：内层 `j` 从 0 到 `rows - 1 - pass`；
* `rustBubbleOrder`：外层 `pass` 从 0 到 `rows`；
* `rustBubbleKeys`：按最终 `order` 取回行键表。

主定理 `rustBubbleKeys_perm` 证明它只是重排，`rustBubbleKeys_eq_sortKeys` 证明它
与抽象冒泡结果在全域相等；`rustBubbleKeys_eq_sortKeysExec_small` 再把长度 ≤ 4、
字母表 `{[], [0], [1], [-1]}` 的所有行键表上的有限证书直接落到这两个定理上，
避免在该有限证书里重新 `decide` 展开整个冒泡循环。
-/

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch
namespace RustBubble

open Bubble

/-- Rust 内层的一步：`keys[order[j]] > keys[order[j+1]]` 时交换两个行号。 -/
def rustStep (keys : List (List Int)) (order : List Nat) (j : Nat) : List Nat :=
  if Bubble.Lt rowKeyLeBool
      (keys.getD (order.getD (j + 1) 0) [])
      (keys.getD (order.getD j 0) []) then
    WSP.swapTwoAt j order
  else order

/-- Rust 内层：`j ∈ [0, rows - 1 - pass)`。

这里用 `order.length` 而不是 `keys.length` 作上界：循环的每一步都保持
`order.length = keys.length`，所以两者等价；写成 `order.length` 后，前缀扫描
的归纳可以直接落到尾部，不必再处理越界空转。 -/
def rustPass (keys : List (List Int)) (order : List Nat) (pass : Nat) : List Nat :=
  (List.range (order.length - 1 - pass)).foldl
    (fun ord j => rustStep keys ord j) order

/-- Rust 外层：`pass ∈ [0, rows)`，初始 `order = [0, ..., rows-1]`。 -/
def rustBubbleOrder (keys : List (List Int)) : List Nat :=
  (List.range keys.length).foldl
    (fun ord pass => rustPass keys ord pass) (List.range keys.length)

/-- 按 Rust 最终 `order` 取回行键表。 -/
def rustBubbleKeys (keys : List (List Int)) : List (List Int) :=
  (rustBubbleOrder keys).map (fun i => keys.getD i [])

theorem rustStep_perm (keys : List (List Int)) (order : List Nat) (j : Nat) :
    (rustStep keys order j).Perm order := by
  unfold rustStep
  split
  · exact swapTwoAt_perm j order
  · exact List.Perm.refl order

/-- 任意“每步都只做排列”的 `foldl` 仍是排列。 -/
theorem foldl_perm {α : Type} (f : List α → Nat → List α)
    (h : ∀ a j, (f a j).Perm a) :
    ∀ (js : List Nat) (a : List α), (js.foldl f a).Perm a
  | [], a => List.Perm.refl a
  | j :: js, a => (foldl_perm f h js (f a j)).trans (h a j)

theorem rustPass_perm (keys : List (List Int)) (order : List Nat) (pass : Nat) :
    (rustPass keys order pass).Perm order := by
  unfold rustPass
  exact foldl_perm (fun ord j => rustStep keys ord j)
    (fun ord j => rustStep_perm keys ord j) _ order

theorem rustBubbleOrder_perm (keys : List (List Int)) :
    (rustBubbleOrder keys).Perm (List.range keys.length) := by
  unfold rustBubbleOrder
  exact foldl_perm (fun ord pass => rustPass keys ord pass)
    (fun ord pass => rustPass_perm keys ord pass) _ _

theorem rustBubbleKeys_perm (keys : List (List Int)) :
    (rustBubbleKeys keys).Perm keys := by
  unfold rustBubbleKeys
  have h := List.Perm.map (fun i => keys.getD i ([] : List Int))
    (rustBubbleOrder_perm keys)
  rwa [map_getD_range_of_length (l := keys) (n := keys.length) rfl ([] : List Int)] at h

/-! ## 逐 pass 全域对拍

前面的有限证书只覆盖长度 ≤ 4 的小字母表。这一节把 Rust 内层循环逐字展开成
`rustScan`，证明单个 pass 正好等于抽象冒泡的 `Bubble.pass`，再用“前缀 + 已排好
后缀”的分解做外层归纳，得到对任意行键表的全域等式 `rustBubbleKeys = sortKeys`。
-/

/-- 从 `carry` 开始扫描 `is`：等价于 Rust 内层从左到右的相邻比较交换。 -/
def rustScan (keys : List (List Int)) : Nat → List Nat → List Nat
  | carry, [] => [carry]
  | carry, i :: is =>
      if Bubble.Lt rowKeyLeBool
          (keys.getD i []) (keys.getD carry []) then
        i :: rustScan keys carry is
      else
        carry :: rustScan keys i is

theorem rustStep_length (keys : List (List Int)) (order : List Nat) (j : Nat) :
    (rustStep keys order j).length = order.length :=
  (rustStep_perm keys order j).length_eq

theorem rustStep_succ_cons (keys : List (List Int)) (a : Nat) (tail : List Nat) (j : Nat) :
    rustStep keys (a :: tail) (j + 1) = a :: rustStep keys tail j := by
  unfold rustStep
  simp only [List.getD_cons_succ, TritFormal.WSP.swapTwoAt_succ_cons]
  split <;> rfl

theorem foldl_succ_shift (keys : List (List Int)) (a : Nat) :
    ∀ (js : List Nat) (tail : List Nat),
      js.foldl (fun ord j => rustStep keys ord (j + 1)) (a :: tail) =
        a :: js.foldl (fun ord j => rustStep keys ord j) tail
  | [], _ => rfl
  | j :: js, tail => by
      rw [List.foldl_cons, List.foldl_cons, rustStep_succ_cons,
        foldl_succ_shift keys a js (rustStep keys tail j)]

theorem rustPass_zero_cons (keys : List (List Int)) (a b : Nat) (rest : List Nat) :
    rustPass keys (a :: b :: rest) 0 =
      let ord := rustStep keys (a :: b :: rest) 0
      ord.headD 0 :: rustPass keys ord.tail 0 := by
  unfold rustPass
  simp only [List.length_cons, Nat.sub_zero]
  have hlen : rest.length + 1 + 1 - 1 = rest.length + 1 := by omega
  rw [hlen, List.range_succ_eq_map]
  simp only [List.foldl_cons]
  cases hstep : rustStep keys (a :: b :: rest) 0 with
  | nil =>
      have h := rustStep_length keys (a :: b :: rest) 0
      rw [hstep] at h
      simp only [List.length_nil, List.length_cons] at h
      omega
  | cons head tail =>
      simp only [List.headD_cons, List.tail_cons]
      rw [List.foldl_map]
      rw [foldl_succ_shift keys head (List.range rest.length) tail]
      congr 1
      have htail : tail.length = rest.length + 1 := by
        have h := rustStep_length keys (a :: b :: rest) 0
        rw [hstep] at h
        simp only [List.length_cons] at h
        omega
      rw [htail]
      simp

theorem rustStep_zero_cons_cons (keys : List (List Int)) (a b : Nat) (rest : List Nat) :
    rustStep keys (a :: b :: rest) 0 =
      if Bubble.Lt rowKeyLeBool
          (keys.getD b []) (keys.getD a []) then
        b :: a :: rest
      else
        a :: b :: rest := by
  unfold rustStep
  simp only [List.getD_cons_zero, List.getD_cons_succ, TritFormal.WSP.swapTwoAt_zero,
    TritFormal.WSP.swapTwo]

theorem rustPass_zero_eq_rustScan (keys : List (List Int)) :
    ∀ (carry : Nat) (is : List Nat),
      rustPass keys (carry :: is) 0 = rustScan keys carry is
  | carry, [] => by simp [rustPass, rustScan]
  | carry, i :: is => by
      rw [rustPass_zero_cons, rustStep_zero_cons_cons]
      by_cases h : Bubble.Lt rowKeyLeBool
          (keys[i]?.getD []) (keys[carry]?.getD []) = true
      · simp [h, rustScan, rustPass_zero_eq_rustScan keys carry is]
      · have hf : Bubble.Lt rowKeyLeBool
            (keys[i]?.getD []) (keys[carry]?.getD []) = false := by simpa using h
        simp [hf, rustScan, rustPass_zero_eq_rustScan keys i is]

theorem rustScan_map (keys : List (List Int)) (carry : Nat) (is : List Nat) :
    (rustScan keys carry is).map (fun i => keys.getD i []) =
      Bubble.passAux rowKeyLeBool
        (keys.getD carry []) (is.map (fun i => keys.getD i [])) := by
  induction is generalizing carry with
  | nil => simp [rustScan, Bubble.passAux]
  | cons i is ih =>
      by_cases h : Bubble.Lt rowKeyLeBool
          (keys[i]?.getD []) (keys[carry]?.getD []) = true
      · simp [rustScan, Bubble.passAux, h]
        simpa only [List.getD_eq_getElem?_getD] using ih carry
      · have hf : Bubble.Lt rowKeyLeBool
            (keys[i]?.getD []) (keys[carry]?.getD []) = false := by simpa using h
        simp [rustScan, Bubble.passAux, hf]
        simpa only [List.getD_eq_getElem?_getD] using ih i

theorem rustPass_length (keys : List (List Int)) (order : List Nat) (p : Nat) :
    (rustPass keys order p).length = order.length :=
  (rustPass_perm keys order p).length_eq

theorem swapTwo_append_of_two_le {α : Type} {l : List α} (h : 2 ≤ l.length)
    (suf : List α) : swapTwo (l ++ suf) = swapTwo l ++ suf := by
  cases l with
  | nil => simp at h
  | cons a t =>
      cases t with
      | nil => simp at h
      | cons b u => simp [swapTwo]

theorem swapTwoAt_append_of_le {α : Type} (i : Nat) {pre suf : List α}
    (h : i + 2 ≤ pre.length) :
    swapTwoAt i (pre ++ suf) = swapTwoAt i pre ++ suf := by
  rw [swapTwoAt, swapTwoAt, List.take_append_of_le_length (by omega),
    List.drop_append_of_le_length (by omega)]
  rw [swapTwo_append_of_two_le]
  · simp
  · rw [List.length_drop]
    omega

theorem rustStep_append_of_le (keys : List (List Int)) (pre suf : List Nat) (j : Nat)
    (h : j + 2 ≤ pre.length) :
    rustStep keys (pre ++ suf) j = rustStep keys pre j ++ suf := by
  have h1 : j < pre.length := by omega
  have h2 : j + 1 < pre.length := by omega
  unfold rustStep
  simp only [List.getD_eq_getElem?_getD, List.getElem?_append]
  simp [h1, h2]
  split <;> simp [swapTwoAt_append_of_le j h]

theorem foldl_rustStep_append (keys : List (List Int)) :
    ∀ (pre suf : List Nat) (js : List Nat),
      (∀ j ∈ js, j + 2 ≤ pre.length) →
      js.foldl (fun ord j => rustStep keys ord j) (pre ++ suf) =
        (js.foldl (fun ord j => rustStep keys ord j) pre) ++ suf
  | pre, suf, [], _ => rfl
  | pre, suf, j :: js, h => by
      simp only [List.foldl_cons]
      have hj : j + 2 ≤ pre.length := h j (by simp)
      have hstep : (rustStep keys pre j).length = pre.length := by
        unfold rustStep
        split <;> simp [TritFormal.WSP.CanonicalKey.swapTwoAt_length]
      have h' : ∀ k ∈ js, k + 2 ≤ (rustStep keys pre j).length := by
        intro k hk
        rw [hstep]
        exact h k (by simp [hk])
      rw [rustStep_append_of_le keys pre suf j hj]
      rw [foldl_rustStep_append keys (rustStep keys pre j) suf js h']

theorem rustPass_append_suffix_pass (keys : List (List Int)) (pre suf : List Nat)
    (_h : 0 < pre.length) (p : Nat) :
    rustPass keys (pre ++ suf) (p + suf.length) =
      rustPass keys pre p ++ suf := by
  unfold rustPass
  have hlen : (pre ++ suf).length - 1 - (p + suf.length) = pre.length - 1 - p := by
    rw [List.length_append]
    omega
  rw [hlen]
  rw [foldl_rustStep_append]
  intro j hj
  rw [List.mem_range] at hj
  omega

theorem foldl_rustPass_length (keys : List (List Int)) (f : Nat → Nat) :
    ∀ (js : List Nat) (order : List Nat),
      (js.foldl (fun ord p => rustPass keys ord (f p)) order).length = order.length
  | [], order => rfl
  | p :: ps, order => by
      simp only [List.foldl_cons]
      rw [foldl_rustPass_length keys f ps, rustPass_length]

theorem foldl_rustPass_append_shift (keys : List (List Int)) (pre suf : List Nat)
    (h : 0 < pre.length) :
    ∀ n : Nat,
      (List.range n).foldl
          (fun ord p => rustPass keys ord (p + suf.length)) (pre ++ suf) =
        ((List.range n).foldl (fun ord p => rustPass keys ord p) pre) ++ suf
  | 0 => by simp
  | n + 1 => by
      rw [List.range_succ, List.foldl_append,
        foldl_rustPass_append_shift keys pre suf h n]
      rw [List.foldl_append]
      simp only [List.foldl_cons, List.foldl_nil]
      have hpreN : 0 <
          ((List.range n).foldl (fun ord p => rustPass keys ord p) pre).length := by
        have hlen : ((List.range n).foldl
            (fun ord p => rustPass keys ord p) pre).length = pre.length := by
          simpa using foldl_rustPass_length keys id (List.range n) pre
        omega
      rw [rustPass_append_suffix_pass keys _ suf hpreN n]

theorem rustPass_zero_eq_pass_of_nonempty (keys : List (List Int)) (order : List Nat)
    (h : 0 < order.length) :
    (rustPass keys order 0).map (fun i => keys.getD i []) =
      Bubble.pass rowKeyLeBool (order.map (fun i => keys.getD i [])) := by
  cases order with
  | nil => simp at h
  | cons carry is =>
      rw [rustPass_zero_eq_rustScan, rustScan_map]
      simp [Bubble.pass_eq_passAux]

theorem sort_eq_sort_of_pass_eq_append {α : Type} (le : α → α → Bool)
    (x : α) (xs pre suf : List α)
    (h : Bubble.pass le (x :: xs) = pre ++ suf) (hs : suf.length = 1) :
    Bubble.sort le (x :: xs) = Bubble.sort le pre ++ suf := by
  cases hg : Bubble.goSplit le x xs with
  | mk rest mx =>
      have hp : Bubble.pass le (x :: xs) = rest ++ [mx] := by
        simp [Bubble.pass, hg]
      rw [hp] at h
      have hlen : rest.length = pre.length := by
        have hcongr := congrArg List.length h
        simp [hs] at hcongr
        omega
      obtain ⟨hpre, hsuf⟩ := List.append_inj h hlen
      rw [← hpre, ← hsuf]
      simp [Bubble.sort, hg]

def rustBubbleFrom (keys : List (List Int)) (order : List Nat) : List Nat :=
  (List.range order.length).foldl (fun ord p => rustPass keys ord p) order

theorem sort_singleton {α : Type} (le : α → α → Bool) (x : α) :
    Bubble.sort le [x] = [x] := by
  simp [Bubble.sort, Bubble.goSplit]

theorem rustBubbleFrom_map (keys : List (List Int)) (order : List Nat) :
    (rustBubbleFrom keys order).map (fun i => keys.getD i []) =
      Bubble.sort rowKeyLeBool (order.map (fun i => keys.getD i [])) := by
  have hmain : ∀ n, ∀ order : List Nat, order.length = n →
      (rustBubbleFrom keys order).map (fun i => keys.getD i []) =
        Bubble.sort rowKeyLeBool (order.map (fun i => keys.getD i [])) := by
    intro n
    induction n using Nat.strongRecOn with
    | _ n ih =>
        intro order hlen
        cases order with
        | nil => simp [rustBubbleFrom, Bubble.sort]
        | cons i is =>
            cases is with
            | nil =>
                simp [rustBubbleFrom, rustPass, sort_singleton]
            | cons j js =>
                let ord1 := rustPass keys (i :: j :: js) 0
                let pre := ord1.take (n - 1)
                let suf := ord1.drop (n - 1)
                have hord1len : ord1.length = n := by
                  have := rustPass_length keys (i :: j :: js) 0
                  simpa [ord1, hlen] using this
                have hdecomp : ord1 = pre ++ suf := by
                  simp [pre, suf]
                have hn2 : 2 ≤ n := by
                  have hlen' := hlen
                  simp only [List.length_cons] at hlen'
                  omega
                have hprelen : pre.length = n - 1 := by
                  simp [pre, List.length_take, hord1len]
                have hsuf_len : suf.length = 1 := by
                  simp [suf, List.length_drop, hord1len]
                  omega
                have hpre : 0 < pre.length := by
                  rw [hprelen]
                  omega
                have hpass : ord1.map (fun i => keys.getD i []) =
                    Bubble.pass rowKeyLeBool
                      ((i :: j :: js).map (fun i => keys.getD i [])) := by
                  simpa [ord1] using
                    rustPass_zero_eq_pass_of_nonempty keys (i :: j :: js) (by simp)
                have hpass_split : Bubble.pass rowKeyLeBool
                      ((i :: j :: js).map (fun i => keys.getD i [])) =
                    pre.map (fun i => keys.getD i []) ++
                      suf.map (fun i => keys.getD i []) := by
                  rw [← hpass, hdecomp, List.map_append]
                have hsuf_map_len :
                    (suf.map (fun i => keys.getD i [])).length = 1 := by
                  rw [List.length_map, hsuf_len]
                have hfold : (List.range (n - 1)).foldl
                    (fun ord p => rustPass keys ord (p + 1)) ord1 =
                    (rustBubbleFrom keys pre) ++ suf := by
                  simpa [hdecomp, rustBubbleFrom, hprelen, hsuf_len] using
                    foldl_rustPass_append_shift keys pre suf hpre (n - 1)
                have hfirst : rustBubbleFrom keys (i :: j :: js) =
                    (List.range (n - 1)).foldl
                      (fun ord p => rustPass keys ord (p + 1)) ord1 := by
                  unfold rustBubbleFrom
                  rw [hlen]
                  conv =>
                    lhs
                    rw [show n = (n - 1) + 1 by omega]
                  rw [List.range_succ_eq_map, List.foldl_cons, List.foldl_map]
                have hstep : rustBubbleFrom keys (i :: j :: js) =
                    rustBubbleFrom keys pre ++ suf := by
                  rw [hfirst, hfold]
                have ihpre := ih (n - 1) (by omega) pre hprelen
                rw [hstep, List.map_append, ihpre]
                have hsort := sort_eq_sort_of_pass_eq_append rowKeyLeBool
                  (keys.getD i []) ((j :: js).map (fun i => keys.getD i []))
                  (pre.map (fun i => keys.getD i []))
                  (suf.map (fun i => keys.getD i []))
                  (by simpa [List.map_cons] using hpass_split) hsuf_map_len
                simpa [List.map_cons] using hsort.symm
  exact hmain order.length order rfl

theorem rustBubbleKeys_eq_sortKeys (keys : List (List Int)) :
    rustBubbleKeys keys = sortKeys keys := by
  unfold rustBubbleKeys rustBubbleOrder sortKeys
  have hfrom : (List.foldl (fun ord pass => rustPass keys ord pass)
        (List.range keys.length) (List.range keys.length)) =
      rustBubbleFrom keys (List.range keys.length) := by
    simp [rustBubbleFrom]
  rw [hfrom, rustBubbleFrom_map]
  rw [map_getD_range_of_length (l := keys) (n := keys.length) rfl ([] : List Int)]

/-- 把行号与行键配对后，Rust 内层扫描的键序列 = `passAux` 在配对表上的结果。 -/
theorem rustScan_map_keyed (keys : List (List Int)) (carry : Nat) (is : List Nat) :
    (rustScan keys carry is).map (fun i => (keys.getD i [], i)) =
      Bubble.passAux (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
        (keys.getD carry [], carry)
        (is.map (fun i => (keys.getD i [], i))) := by
  induction is generalizing carry with
  | nil => simp [rustScan, Bubble.passAux]
  | cons i is ih =>
      by_cases h : Bubble.Lt rowKeyLeBool
          (keys[i]?.getD []) (keys[carry]?.getD []) = true
      · have hpair : Bubble.Lt (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
            (keys[i]?.getD [], i) (keys[carry]?.getD [], carry) = true := by
          simpa [Bubble.Lt] using h
        simp [rustScan, Bubble.passAux, h, hpair]
        simpa only [List.getD_eq_getElem?_getD] using ih carry
      · have hf : Bubble.Lt rowKeyLeBool
            (keys[i]?.getD []) (keys[carry]?.getD []) = false := by simpa using h
        have hpair : Bubble.Lt (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
            (keys[i]?.getD [], i) (keys[carry]?.getD [], carry) = false := by
          simpa [Bubble.Lt] using hf
        simp [rustScan, Bubble.passAux, hf, hpair]
        simpa only [List.getD_eq_getElem?_getD] using ih i

theorem rustPass_zero_eq_pass_of_nonempty_keyed (keys : List (List Int)) (order : List Nat)
    (h : 0 < order.length) :
    (rustPass keys order 0).map (fun i => (keys.getD i [], i)) =
      Bubble.pass (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
        (order.map (fun i => (keys.getD i [], i))) := by
  cases order with
  | nil => simp at h
  | cons carry is =>
      rw [rustPass_zero_eq_rustScan, rustScan_map_keyed]
      simp [List.map_cons, Bubble.pass_eq_passAux]

theorem rustBubbleFrom_keyed (keys : List (List Int)) (order : List Nat) :
    (rustBubbleFrom keys order).map (fun i => (keys.getD i [], i)) =
      Bubble.sort (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
        (order.map (fun i => (keys.getD i [], i))) := by
  have hmain : ∀ n, ∀ order : List Nat, order.length = n →
      (rustBubbleFrom keys order).map (fun i => (keys.getD i [], i)) =
        Bubble.sort (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
          (order.map (fun i => (keys.getD i [], i))) := by
    intro n
    induction n using Nat.strongRecOn with
    | _ n ih =>
        intro order hlen
        cases order with
        | nil => simp [rustBubbleFrom, Bubble.sort]
        | cons i is =>
            cases is with
            | nil =>
                simp [rustBubbleFrom, rustPass, sort_singleton]
            | cons j js =>
                let ord1 := rustPass keys (i :: j :: js) 0
                let pre := ord1.take (n - 1)
                let suf := ord1.drop (n - 1)
                have hord1len : ord1.length = n := by
                  have := rustPass_length keys (i :: j :: js) 0
                  simpa [ord1, hlen] using this
                have hdecomp : ord1 = pre ++ suf := by
                  simp [pre, suf]
                have hn2 : 2 ≤ n := by
                  have hlen' := hlen
                  simp only [List.length_cons] at hlen'
                  omega
                have hprelen : pre.length = n - 1 := by
                  simp [pre, List.length_take, hord1len]
                have hsuf_len : suf.length = 1 := by
                  simp [suf, List.length_drop, hord1len]
                  omega
                have hpre : 0 < pre.length := by
                  rw [hprelen]
                  omega
                have hpass : ord1.map (fun i => (keys.getD i [], i)) =
                    Bubble.pass (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
                      ((i :: j :: js).map (fun i => (keys.getD i [], i))) := by
                  simpa [ord1] using
                    rustPass_zero_eq_pass_of_nonempty_keyed keys (i :: j :: js) (by simp)
                have hpass_split : Bubble.pass
                      (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
                      ((i :: j :: js).map (fun i => (keys.getD i [], i))) =
                    pre.map (fun i => (keys.getD i [], i)) ++
                      suf.map (fun i => (keys.getD i [], i)) := by
                  rw [← hpass, hdecomp, List.map_append]
                have hsuf_map_len :
                    (suf.map (fun i => (keys.getD i [], i))).length = 1 := by
                  rw [List.length_map, hsuf_len]
                have hfold : (List.range (n - 1)).foldl
                    (fun ord p => rustPass keys ord (p + 1)) ord1 =
                    (rustBubbleFrom keys pre) ++ suf := by
                  simpa [hdecomp, rustBubbleFrom, hprelen, hsuf_len] using
                    foldl_rustPass_append_shift keys pre suf hpre (n - 1)
                have hfirst : rustBubbleFrom keys (i :: j :: js) =
                    (List.range (n - 1)).foldl
                      (fun ord p => rustPass keys ord (p + 1)) ord1 := by
                  unfold rustBubbleFrom
                  rw [hlen]
                  conv =>
                    lhs
                    rw [show n = (n - 1) + 1 by omega]
                  rw [List.range_succ_eq_map, List.foldl_cons, List.foldl_map]
                have hstep : rustBubbleFrom keys (i :: j :: js) =
                    rustBubbleFrom keys pre ++ suf := by
                  rw [hfirst, hfold]
                have ihpre := ih (n - 1) (by omega) pre hprelen
                rw [hstep, List.map_append, ihpre]
                have hsort := sort_eq_sort_of_pass_eq_append
                  (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
                  (keys.getD i [], i)
                  ((j :: js).map (fun i => (keys.getD i [], i)))
                  (pre.map (fun i => (keys.getD i [], i)))
                  (suf.map (fun i => (keys.getD i [], i)))
                  (by simpa [List.map_cons] using hpass_split) hsuf_map_len
                simpa [List.map_cons] using hsort.symm
  exact hmain order.length order rfl

theorem rustBubbleOrder_keyed (keys : List (List Int)) :
    (rustBubbleOrder keys).map (fun i => (keys.getD i [], i)) =
      Bubble.sort (fun p q : List Int × Nat => rowKeyLeBool p.1 q.1)
        ((List.range keys.length).map (fun i => (keys.getD i [], i))) := by
  unfold rustBubbleOrder
  have hfrom : (List.foldl (fun ord pass => rustPass keys ord pass)
        (List.range keys.length) (List.range keys.length)) =
      rustBubbleFrom keys (List.range keys.length) := by
    simp [rustBubbleFrom]
  rw [hfrom, rustBubbleFrom_keyed]

theorem rustBubbleOrder_eq_bubbleOrder (l : Layer) :
    rustBubbleOrder (rowKeys l) = bubbleOrder l := by
  have h := rustBubbleOrder_keyed (rowKeys l)
  have hlen : (rowKeys l).length = l.rows := by
    simp [rowKeys]
  have hleft : (rustBubbleOrder (rowKeys l)).map
        (fun i => ((rowKeys l).getD i [], i)) =
      (rustBubbleOrder (rowKeys l)).map (fun i => (rowKey l i, i)) := by
    apply List.map_congr_left
    intro i hi
    have hmem : i ∈ List.range l.rows := by
      have hp := (rustBubbleOrder_perm (rowKeys l)).mem_iff.mp hi
      simpa [hlen] using hp
    have hi' : i < l.rows := by simpa using hmem
    simp [rowKeys, List.getD_eq_getElem?_getD, hi']
  have hright : (List.range (rowKeys l).length).map
        (fun i => ((rowKeys l).getD i [], i)) = keyedRows l := by
    rw [hlen]
    unfold keyedRows
    apply List.map_congr_left
    intro i hi
    have hi' : i < l.rows := by simpa using hi
    simp [rowKeys, List.getD_eq_getElem?_getD, hi']
  rw [hleft, hright] at h
  have hcongr := congrArg (List.map Prod.snd) h
  simpa [bubbleOrder, sortKeyedRows, List.map_map, Function.comp_def] using hcongr

theorem applySwaps_rustBubbleOrder (l : Layer) :
    applySwaps (GaugeRuleAlg.permSwapsAux (rustBubbleOrder (rowKeys l))
      (List.range l.rows)) (List.range l.rows) = rustBubbleOrder (rowKeys l) := by
  rw [rustBubbleOrder_eq_bubbleOrder]
  exact GaugeRuleAlg.permSwapsAux_eq _ _ (bubbleOrder_perm l)

/-! ## 换位序列级对拍：负结果

最终 `order` 数组已与 `bubbleOrder` 对齐，但两套实现的**相邻换位下标序列**并不
相同：Rust 每个 pass 从左到右扫，`permSwapsAux` 则把目标行从当前位置一路冒泡
到表头。下面把 Rust 的换位轨迹逐字记录下来，并在一个三行降序键表上给出
`decide` 反例。 -/

/-- Rust 单步的 `(新 order, 本次换位下标)`；不交换时换位表为空。 -/
def rustStepTrace (keys : List (List Int)) (order : List Nat) (j : Nat) :
    List Nat × List Nat :=
  (rustStep keys order j,
    if Bubble.Lt rowKeyLeBool
        (keys.getD (order.getD (j + 1) 0) [])
        (keys.getD (order.getD j 0) []) then [j] else [])

/-- Rust 单个 pass 的 `(新 order, 换位序列)`。 -/
def rustPassTrace (keys : List (List Int)) (order : List Nat) (pass : Nat) :
    List Nat × List Nat :=
  (List.range (order.length - 1 - pass)).foldl
    (fun (st : List Nat × List Nat) j =>
      let next := rustStepTrace keys st.1 j
      (next.1, st.2 ++ next.2))
    (order, [])

/-- Rust 整个外层循环的 `(最终 order, 换位序列)`。 -/
def rustBubbleTrace (keys : List (List Int)) : List Nat × List Nat :=
  (List.range keys.length).foldl
    (fun (st : List Nat × List Nat) pass =>
      let next := rustPassTrace keys st.1 pass
      (next.1, st.2 ++ next.2))
    (List.range keys.length, [])

/-- Rust 冒泡实际执行的相邻换位序列。 -/
def rustBubbleSwaps (keys : List (List Int)) : List Nat :=
  (rustBubbleTrace keys).2

/-- 折叠的前投影只由每步的新 `order` 决定，与已累积的换位表无关。 -/
theorem foldl_trace_fst_eq (f : List Nat → Nat → List Nat)
    (g : List Nat → Nat → List Nat × List Nat)
    (h : ∀ a j, (g a j).1 = f a j) :
    ∀ (js : List Nat) (a s : List Nat),
      (js.foldl
        (fun (st : List Nat × List Nat) j =>
          let next := g st.1 j
          (next.1, st.2 ++ next.2))
        (a, s)).1 =
      js.foldl f a
  | [], _, _ => rfl
  | j :: js, a, s => by
      simp only [List.foldl_cons]
      rw [h a j]
      exact foldl_trace_fst_eq f g h js (f a j) (s ++ (g a j).2)

theorem rustPassTrace_fst (keys : List (List Int)) (order : List Nat) (pass : Nat) :
    (rustPassTrace keys order pass).1 = rustPass keys order pass := by
  unfold rustPassTrace rustPass
  exact foldl_trace_fst_eq (fun a j => rustStep keys a j)
    (fun a j => rustStepTrace keys a j) (fun _ _ => rfl) _ order []

theorem rustBubbleTrace_fst (keys : List (List Int)) :
    (rustBubbleTrace keys).1 = rustBubbleOrder keys := by
  unfold rustBubbleTrace rustBubbleOrder
  exact foldl_trace_fst_eq (fun a p => rustPass keys a p)
    (fun a p => rustPassTrace keys a p)
    (fun a p => rustPassTrace_fst keys a p) _ _ _

/-- **负结果**：换位序列级相等不成立。三行降序键表 `[[1], [0], [-1]]` 上，
Rust 冒泡的换位序列是 `[0, 1, 0]`，`permSwapsAux` 的是 `[1, 0, 1]`；两者最终
都得到 `order = [2, 1, 0]`，所以可对拍的是最终排列，不是中间换位串。 -/
theorem rustBubbleSwaps_ne_permSwapsAux :
    rustBubbleSwaps [[1], [0], [-1]] ≠
      GaugeRuleAlg.permSwapsAux (rustBubbleOrder [[1], [0], [-1]]) (List.range 3) := by
  decide

/-! ## 有限证书 -/

/-- 长度 `n`、字母表 `alphabet` 上的所有列表。 -/
def allListsOf {α : Type} (n : Nat) (alphabet : List α) : List (List α) :=
  match n with
  | 0 => [[]]
  | n + 1 =>
      (allListsOf n alphabet).flatMap
        (fun xs => alphabet.map (fun a => a :: xs))

/-- 行键的小字母表：空键、`[-1]`、`[0]`、`[1]`。 -/
def keyAlphabet : List (List Int) := [[], [-1], [0], [1]]

/-- 长度不超过 `n` 的所有小行键表。 -/
def keyListsUpTo (n : Nat) : List (List (List Int)) :=
  (List.range (n + 1)).flatMap (fun k => allListsOf k keyAlphabet)

/-- 显式燃料版行键排序，供内核 `decide` 展开。 -/
def sortKeysExec (ks : List (List Int)) : List (List Int) :=
  Bubble.sortExec rowKeyLeBool ks.length ks

theorem sortKeysExec_eq_sortKeys (ks : List (List Int)) :
    sortKeysExec ks = Bubble.sortKeys ks :=
  Bubble.sortExec_eq_sort rowKeyLeBool ks

/-- **有限证书**：长度 ≤ 4 的小行键表上，Rust 循环结果等于抽象冒泡结果。 -/
theorem rustBubbleKeys_eq_sortKeysExec_small :
    (keyListsUpTo 4).all
      (fun ks => decide (rustBubbleKeys ks = sortKeysExec ks)) = true := by
  rw [List.all_eq_true]
  intro ks _
  simp [rustBubbleKeys_eq_sortKeys, sortKeysExec_eq_sortKeys]

/-- 从有限证书取出逐表结论。 -/
theorem rustBubbleKeys_eq_sortKeys_of_mem_small {ks : List (List Int)}
    (h : ks ∈ keyListsUpTo 4) :
    rustBubbleKeys ks = Bubble.sortKeys ks := by
  rw [← sortKeysExec_eq_sortKeys ks]
  exact of_decide_eq_true
    ((List.all_eq_true.mp rustBubbleKeys_eq_sortKeysExec_small) ks h)

end RustBubble
end StateSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: rustBubbleKeys_eq_sortKeys_of_mem_small
-- @proof-triple negative: rustBubbleSwaps_ne_permSwapsAux
-- @proof-triple hardened: rustPass_zero_eq_rustScan
