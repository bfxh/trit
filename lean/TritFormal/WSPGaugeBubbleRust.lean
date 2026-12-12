import TritFormal.WSPGaugeBubble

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

主定理 `rustBubbleKeys_perm` 证明它只是重排；`rustBubbleKeys_eq_sortKeys_small`
用内核 `decide` 在长度 ≤ 4、字母表 `{[], [0], [1], [-1]}` 的所有行键表上给出
“Rust 循环结果 = 抽象冒泡结果”的有限证书。这是 §6.5.25 末尾“逐步对拍”缺口
的有限锚点，不是全域证明。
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

/-- Rust 内层：`j ∈ [0, rows - 1 - pass)`。 -/
def rustPass (keys : List (List Int)) (order : List Nat) (pass : Nat) : List Nat :=
  (List.range (keys.length - 1 - pass)).foldl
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
  decide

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
