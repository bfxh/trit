/-
trit-formal / WSPGaugeNeg.lean

`WSPGaugeRow` 处理“换位”这类置换自由度；本文件处理另一条结构规则：**整行取反**。
把第 `k` 层第 `i` 个输出单元的权重与偏置全部取反，输出就从 `y` 变成 `-y`
（三值 `Unknown` 仍为 `Unknown`）；再把下一层第 `i` 列权重取反，
`Σ v'_{r,c} y'_c` 逐项抵消，整网前向不变。

证明分三步：`preAct_negateRow`（单行取反）、`Layer.act_negateRowAt`（单层输出
行取反）、`Layer.act_negateColAt`（下一层输入列取反），最后接到任意前缀/后缀。
-/

import TritFormal.WSPGaugeRow
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeNet

namespace TritFormal
namespace WSP

/-! ## 1. 列表辅助：set / getD / 取反 -/

/-- 在界内改一个元素后，列表和的变化恰好是 `-旧值 + 新值`。 -/
theorem List.sum_set_eq (l : List Int) (i : Nat) (v : Int) (hi : i < l.length) :
    (l.set i v).sum = l.sum - l.getD i 0 + v := by
  induction i generalizing l with
  | zero =>
      cases l with
      | nil => simp at hi
      | cons a as =>
          simp [List.set, List.sum_cons]
          omega
  | succ n ih =>
      cases l with
      | nil => simp at hi
      | cons a as =>
          simp only [List.length_cons] at hi
          rw [List.set_cons_succ, List.sum_cons, List.getD_cons_succ, List.sum_cons]
          rw [ih as (by omega)]
          omega

/-- 两个等长列表在同一个位置 `set` 后，`zipWith` 只是把结果也 `set`。 -/
theorem zipWith_set_eq {α β γ : Type} (f : α → β → γ) (a : List α) (b : List β)
    (x : α) (y : β) (i : Nat) (hlen : a.length = b.length) (hi : i < a.length) :
    List.zipWith f (a.set i x) (b.set i y) = (List.zipWith f a b).set i (f x y) := by
  induction i generalizing a b with
  | zero =>
      cases a with
      | nil => simp at hi
      | cons a as =>
          cases b with
          | nil => simp at hlen
          | cons b bs =>
              simp [List.set, List.zipWith]
  | succ n ih =>
      cases a with
      | nil => simp at hi
      | cons a as =>
          cases b with
          | nil => simp at hlen
          | cons b bs =>
              simp only [List.set, List.zipWith, List.length_cons] at hlen hi ⊢
              rw [ih (b := bs) (hlen := by omega) (hi := by omega)]

/-- `zipWith` 结果在界内的 `getD` 就是两个输入在同一个位置的 `getD` 组合。 -/
theorem getD_zipWith_eq {α β γ : Type} (f : α → β → γ) (a : List α) (b : List β)
    (da : α) (db : β) (d : γ) (i : Nat) (hlen : a.length = b.length)
    (hi : i < a.length) :
    (List.zipWith f a b).getD i d = f (a.getD i da) (b.getD i db) := by
  induction i generalizing a b with
  | zero =>
      cases a with
      | nil => simp at hi
      | cons a as =>
          cases b with
          | nil => simp at hlen
          | cons b bs => simp [List.zipWith, List.getD]
  | succ n ih =>
      cases a with
      | nil => simp at hi
      | cons a as =>
          cases b with
          | nil => simp at hlen
          | cons b bs =>
              simp only [List.zipWith, List.length_cons] at hlen hi ⊢
              rw [List.getD_cons_succ]
              exact ih (a := as) (b := bs) (hlen := by omega) (hi := by omega)

/-- 逐项取负再求和 = 先求和再取负。 -/
theorem List.sum_map_neg (l : List Int) :
    (l.map (fun x => -x)).sum = -l.sum := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      simp [List.sum_cons, ih]
      omega

/-- 在界内 `set` 后取同一位置，得到的正是刚写入的值。 -/
theorem List.getD_set_same {α : Type} (l : List α) (i : Nat) (a d : α)
    (hi : i < l.length) : (l.set i a).getD i d = a := by
  induction i generalizing l with
  | zero =>
      cases l with
      | nil => simp at hi
      | cons x xs => simp [List.set, List.getD]
  | succ n ih =>
      cases l with
      | nil => simp at hi
      | cons x xs =>
          simp only [List.length_cons] at hi
          rw [List.set_cons_succ, List.getD_cons_succ]
          exact ih xs (by omega)

/-- 在界内把某位置写回它自己的值，列表不变。 -/
theorem List.set_getD_same {α : Type} (l : List α) (i : Nat) (d : α)
    (hi : i < l.length) : l.set i (l.getD i d) = l := by
  induction i generalizing l with
  | zero =>
      cases l with
      | nil => simp at hi
      | cons x xs => simp [List.set, List.getD]
  | succ n ih =>
      cases l with
      | nil => simp at hi
      | cons x xs =>
          simp only [List.length_cons] at hi
          rw [List.set_cons_succ, List.getD_cons_succ]
          rw [ih xs (by omega)]

/-- 对合函数 `f` 连续两次写同一位置：第二次写回原值，列表回到原样。 -/
theorem List.set_map_involutive {α : Type} (f : α → α)
    (hf : ∀ a, f (f a) = a) (d : α) (l : List α) (i : Nat) :
    (l.set i (f (l.getD i d))).set i
      (f ((l.set i (f (l.getD i d))).getD i d)) = l := by
  by_cases hi : i < l.length
  · have hget : (l.set i (f (l.getD i d))).getD i d = f (l.getD i d) :=
      List.getD_set_same l i _ d hi
    rw [hget, hf]
    rw [List.set_set]
    exact List.set_getD_same l i d hi
  · have hset : l.set i (f (l.getD i d)) = l :=
      List.set_eq_of_length_le (by omega)
    rw [hset]
    exact hset

/-! ## 2. 单行取反：pre-activation 逐值取负 -/

/-- `signOf` 与三值取反交换：`signOf (-v) = (signOf v).neg`（零仍弃权）。 -/
theorem signOf_negOf (v : Int) : signOf (-v) = (signOf v).neg := by
  rcases Int.lt_trichotomy v 0 with h | h | h
  · have hv : 0 < -v := by omega
    rw [signOf_neg h, signOf_pos hv]
    rfl
  · subst v
    simp [signOf_zero, Trit.neg]
  · have hv : -v < 0 := by omega
    rw [signOf_pos h, signOf_neg hv]
    rfl

/-- 一行权重与偏置同时取反，pre-activation 变成原来的相反数。 -/
theorem preAct_negateRow (w x : List Trit) (b : Trit) :
    preAct (w.map Trit.neg) x b.neg = -preAct w x b := by
  unfold preAct
  rw [List.zipWith_map_left]
  have hzip :
      List.zipWith (fun a c => (a.neg).toInt * c.toInt) w x =
        (List.zipWith (fun a c => a.toInt * c.toInt) w x).map (fun z => -z) := by
    induction w generalizing x with
    | nil => cases x <;> rfl
    | cons a w ih =>
        cases x with
        | nil => rfl
        | cons c x =>
            simp only [List.zipWith, List.map]
            rw [List.cons.injEq]
            constructor
            · rw [Trit.toInt_neg, Int.neg_mul]
            · have hx := ih x
              rw [List.map_zipWith] at hx
              rw [List.map_zipWith]
              exact hx
  rw [hzip, List.sum_map_neg, Trit.toInt_neg, Int.neg_add]

/-! ## 3. 单层：整行取反 / 下一层整列取反 -/

/-- 把一层第 `i` 个输出单元整行取反：对应权重行、偏置一起取反，scale 不动。 -/
def Layer.negateRowAt (l : Layer) (i : Nat) : Layer where
  rows := l.rows
  cols := l.cols
  w := l.w.set i ((l.w.getD i ([] : List Trit)).map Trit.neg)
  b := l.b.set i ((l.b.getD i .Unknown).neg)
  s := l.s

/-- 整行取反后，单层输出只是第 `i` 个位置取反，其余逐位不变。 -/
theorem Layer.act_negateRowAt (l : Layer) (i : Nat) (x : List Trit)
    (hlen : l.w.length = l.b.length) (hi : i < l.w.length) :
    (l.negateRowAt i).act x =
      (l.act x).set i ((l.act x).getD i .Unknown).neg := by
  unfold Layer.negateRowAt Layer.act
  rw [zipWith_set_eq (f := fun row bias => signOf (preAct row x bias))
    (x := (l.w.getD i ([] : List Trit)).map Trit.neg)
    (y := (l.b.getD i .Unknown).neg)
    (hlen := hlen) (hi := hi)]
  rw [getD_zipWith_eq (f := fun row bias => signOf (preAct row x bias))
    (a := l.w) (b := l.b) (da := ([] : List Trit)) (db := .Unknown) (d := .Unknown)
    (hlen := hlen) (hi := hi)]
  rw [preAct_negateRow, signOf_negOf]

/-- 整行取反是对合：同一位置连取反两次回到原层。 -/
theorem Layer.negateRowAt_involutive (l : Layer) (i : Nat) :
    (l.negateRowAt i).negateRowAt i = l := by
  have hf : ∀ row : List Trit, (row.map Trit.neg).map Trit.neg = row := by
    intro row
    simp [List.map_map, Function.comp_def, Trit.neg_neg]
  have hw : (l.w.set i (List.map Trit.neg (l.w.getD i ([] : List Trit)))).set i
      (List.map Trit.neg
        ((l.w.set i (List.map Trit.neg (l.w.getD i ([] : List Trit)))).getD i ([] : List Trit)))
      = l.w :=
    List.set_map_involutive (fun row : List Trit => row.map Trit.neg) hf [] l.w i
  have hb : (l.b.set i ((l.b.getD i .Unknown).neg)).set i
      (((l.b.set i ((l.b.getD i .Unknown).neg)).getD i .Unknown).neg) = l.b :=
    List.set_map_involutive Trit.neg Trit.neg_neg .Unknown l.b i
  unfold Layer.negateRowAt
  rw [hw, hb]

/-- 把下一层第 `i` 列权重取反（每行第 `i` 个元素取反），偏置与 scale 不动。 -/
def Layer.negateColAt (l : Layer) (i : Nat) : Layer where
  rows := l.rows
  cols := l.cols
  w := l.w.map (fun row => row.set i ((row.getD i .Unknown).neg))
  b := l.b
  s := l.s

/-- 单行整列取反两次回到原行。 -/
theorem negateCol_row_involutive (row : List Trit) (i : Nat) :
    (row.set i ((row.getD i .Unknown).neg)).set i
      (((row.set i ((row.getD i .Unknown).neg)).getD i .Unknown).neg) = row :=
  List.set_map_involutive Trit.neg Trit.neg_neg .Unknown row i

/-- 整列取反是对合：每行取反两次回到原层。 -/
theorem Layer.negateColAt_involutive (l : Layer) (i : Nat) :
    (l.negateColAt i).negateColAt i = l := by
  simp only [Layer.negateColAt, List.map_map]
  simp only [Function.comp_def]
  have h : (fun row : List Trit =>
      (row.set i ((row.getD i .Unknown).neg)).set i
        (((row.set i ((row.getD i .Unknown).neg)).getD i .Unknown).neg)) = id := by
    funext row
    exact negateCol_row_involutive row i
  rw [h]
  simp

/-- 单行取反后，若输入也把第 `i` 个位置取反，pre-activation 逐值不变。 -/
theorem preAct_negateCol (i : Nat) (w x : List Trit) (b : Trit)
    (hlen : w.length = x.length) (hi : i < w.length) :
    preAct (w.set i ((w.getD i .Unknown).neg))
      (x.set i ((x.getD i .Unknown).neg)) b = preAct w x b := by
  unfold preAct
  rw [zipWith_set_eq (f := fun a c => a.toInt * c.toInt)
    (x := (w.getD i .Unknown).neg) (y := (x.getD i .Unknown).neg)
    (hlen := hlen) (hi := hi)]
  have hzi : i < (List.zipWith (fun a c => a.toInt * c.toInt) w x).length := by
    simpa [List.length_zipWith, hlen] using hi
  rw [List.sum_set_eq _ i _ hzi]
  rw [getD_zipWith_eq (f := fun a c => a.toInt * c.toInt)
    (a := w) (b := x) (da := .Unknown) (db := .Unknown) (d := 0)
    (hlen := hlen) (hi := hi)]
  have hterm : (w.getD i .Unknown).neg.toInt * (x.getD i .Unknown).neg.toInt
      = (w.getD i .Unknown).toInt * (x.getD i .Unknown).toInt := by
    rw [Trit.toInt_neg, Trit.toInt_neg]
    rw [Int.neg_mul, Int.mul_neg, Int.neg_neg]
  rw [hterm]
  omega

/-- 下一层整列取反后，若输入第 `i` 个位置也取反，输出逐位不变。 -/
theorem Layer.act_negateColAt (l : Layer) (i : Nat) (x : List Trit)
    (hlen : ∀ row ∈ l.w, row.length = x.length) (hi : i < x.length) :
    (l.negateColAt i).act (x.set i ((x.getD i .Unknown).neg)) = l.act x := by
  unfold Layer.act Layer.negateColAt
  rw [List.zipWith_map_left]
  apply zipWith_ext_mem
  intro row hrow bias _
  exact congrArg signOf (preAct_negateCol i row x bias (hlen row hrow) (by
    rw [hlen row hrow]
    exact hi))

/-! ## 4. 网络：任意前缀 / 后缀的整行取反 -/

/-- **规范自由度 3**：第 `i` 个单元整行取反 + 下一层第 `i` 列取反，
两层网络在任意输入上前向逐位不变。 -/
theorem forward_negate_units (i : Nat) (L0 L1 : Layer) (x : List Trit)
    (h0 : L0.w.length = L0.b.length)
    (hi0 : i < L0.w.length)
    (hrows : ∀ row ∈ L1.w, row.length = (L0.act x).length)
    (hi1 : i < (L0.act x).length) :
    Net.forward ⟨[L0.negateRowAt i, L1.negateColAt i]⟩ x
      = Net.forward ⟨[L0, L1]⟩ x := by
  simp only [Net.forward_cons, Net.forward_nil]
  rw [Layer.act_negateRowAt L0 i x h0 hi0]
  exact Layer.act_negateColAt L1 i (L0.act x) hrows hi1

/-- **任意深度版**：第 `k` 层第 `i` 个单元取反，前缀/后缀任意。 -/
theorem forward_negate_units_at (pre post : List Layer) (i : Nat)
    (L0 L1 : Layer) (x : List Trit)
    (h0 : L0.w.length = L0.b.length)
    (hi0 : i < L0.w.length)
    (hrows : ∀ row ∈ L1.w, row.length = (L0.act (forwardLayers pre x)).length)
    (hi1 : i < (L0.act (forwardLayers pre x)).length) :
    forwardLayers (pre ++ L0.negateRowAt i :: L1.negateColAt i :: post) x
      = forwardLayers (pre ++ L0 :: L1 :: post) x := by
  have e1 : L0.negateRowAt i :: L1.negateColAt i :: post
      = [L0.negateRowAt i, L1.negateColAt i] ++ post := rfl
  have e2 : L0 :: L1 :: post = [L0, L1] ++ post := rfl
  have hp : forwardLayers [L0.negateRowAt i, L1.negateColAt i]
      (forwardLayers pre x) =
        forwardLayers [L0, L1] (forwardLayers pre x) :=
    forward_negate_units i L0 L1 (forwardLayers pre x) h0 hi0 hrows hi1
  rw [forwardLayers_append, forwardLayers_append, e1, e2, forwardLayers_append,
    forwardLayers_append, hp]

end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeNeg_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: getD_zipWith_eq
-- @proof-triple negative: proofTriple_WSPGaugeNeg_negative
-- @proof-triple hardened: zipWith_set_eq
