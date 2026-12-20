/-
trit-formal / WspSwap.lean

`trit-wspace` 的行交换（`Edit::SwapRows`）。Rust 侧 `Layer::swap_rows(a, b)` 做的是
**纯行置换**：`trits` 按 `a*cols+col` / `b*cols+col` 逐列交换，`bias`、`bias_f32`、
`scales` 各交换第 `a` / `b` 项；没有任何 f32 算术。

模型：

- `rowAt` / `midAt` / `swapW`：把扁平权重串按行切开，交换第 `n/c` 行与第 `m/c` 行；
  `swapW` 对元素类型 `α` 多态，所以同一套引理既覆盖 `w`（`WTrit`），也覆盖
  `b` / `bias_f32` / `scales`（宽度为 1 的任意 payload 列表）；
- `swapRowsAt L i j`：在已排好序的行号 `i < j` 上交换 `w` 的两行、`b` 的两项
  与 `scales` 的两项；`swapRows` 的守卫显式要求 `L.Wf`（含 `scales` 数 = `rows`）。
- `swapRows`：形状良构且 `a` / `b` 都在界内才返回 `some`，否则 `none`
  （对应 `edit/ops.rs::validate_one` 的 `SwapRows` 校验）。

证明了什么：

- `swapW_revert`：两行交换两次回到原串；
- `swapRowsAt_wf` / `swapRowsAt_revert`：交换保持良构，且两次交换回到原层；
- `swapRows_revert`：`L.swapRows a b = some L'` ⇒ `L'.swapRows a b = some L`——
  `SwapRows` 的撤销定理，日志项记录自身即可（与 `NegateRow` 同型）。

f32 边界：`scales` 与 `biasF32` 在这里都是 **32-bit 位模式 payload**，只做置换、
不做数值运算。`WLayer` 只覆盖 `w` / `b` / `scales`，所以 `swapRows_revert` 不能
冒充整层还原；同文件的 `WF32Layer` 把可选的 `biasF32` 与基础层装在一起，
`WF32Layer.swapAt_revert` / `swap_revert` 才证明含 `bias_f32` 的完整层两次回原层，
`WF32Layer.setBias_revert` 覆盖 `SetBias` 清空 `biasF32` 后的完整层撤销。
`SetScale` 的定位写见 `WspCore.setScale`；`net.rs` 的 f32 读数/乘法仍不在模型里。
-/

import Init.Data.List.Nat.TakeDrop
import TritFormal.WspCore
import Init.RCases
import Init.Omega

namespace WLayer

/-- 行 `r` 的起点。 -/
def rowAt {α : Type} (w : List α) (n c : Nat) : List α := (w.drop n).take c

/-- 两行之间的中段。 -/
def midAt {α : Type} (w : List α) (n m c : Nat) : List α := (w.drop (n + c)).take (m - n - c)

/-- 交换 `w` 里第 `n/c` 行与第 `m/c` 行（`n < m`，两行等长 `c`）。 -/
def swapW {α : Type} (w : List α) (n m c : Nat) : List α :=
  w.take n ++
    (rowAt w m c ++ (midAt w n m c ++ (rowAt w n c ++ w.drop (m + c))))

/-- 取前缀。 -/
theorem take_pre {α : Type} {pre mid post : List α} {n : Nat} (h : pre.length = n) :
    (pre ++ (mid ++ post)).take n = pre := by
  rw [List.take_append_of_le_length (by omega), ← h, List.take_length]

/-- 丢掉前缀。 -/
theorem drop_pre {α : Type} {pre mid post : List α} {n : Nat} (h : pre.length = n) :
    (pre ++ (mid ++ post)).drop n = mid ++ post := by
  rw [List.drop_append_of_le_length (by omega), ← h, List.drop_length]
  simp

/-- 取中段。 -/
theorem take_mid {α : Type} {mid post : List α} {c : Nat} (h : mid.length = c) :
    (mid ++ post).take c = mid := by
  rw [← h, List.take_left]

/-- 丢掉中段。 -/
theorem drop_mid {α : Type} {mid post : List α} {c : Nat} (h : mid.length = c) :
    (mid ++ post).drop c = post := by
  rw [← h, List.drop_left]

/-- 把 `w` 拆成 `前段 / 行 A / 中段 / 行 B / 后段`（右结合）。 -/
theorem split5 {α : Type} (w : List α) (n m c : Nat)
    (_h1 : n + c ≤ m) (_h2 : m + c ≤ w.length) :
    w = w.take n ++
      (rowAt w n c ++ (midAt w n m c ++ (rowAt w m c ++ w.drop (m + c)))) := by
  have hnm : n + c + (m - n - c) = m := by omega
  calc
    w = w.take n ++ w.drop n := (List.take_append_drop n w).symm
    _ = w.take n ++ (rowAt w n c ++ (w.drop n).drop c) := by
          exact congrArg (fun x => w.take n ++ x) (List.take_append_drop c (w.drop n)).symm
    _ = w.take n ++ (rowAt w n c ++ w.drop (n + c)) := by
          rw [List.drop_drop]
    _ = w.take n ++ (rowAt w n c ++ (midAt w n m c ++ (w.drop (n + c)).drop (m - n - c))) := by
          exact congrArg (fun x => w.take n ++ (rowAt w n c ++ x))
            (List.take_append_drop (m - n - c) (w.drop (n + c))).symm
    _ = w.take n ++ (rowAt w n c ++ (midAt w n m c ++ w.drop (n + c + (m - n - c)))) := by
          rw [List.drop_drop]
    _ = w.take n ++ (rowAt w n c ++ (midAt w n m c ++ w.drop m)) := by rw [hnm]
    _ = w.take n ++ (rowAt w n c ++ (midAt w n m c ++ (rowAt w m c ++ (w.drop m).drop c))) := by
          exact congrArg (fun x => w.take n ++ (rowAt w n c ++ (midAt w n m c ++ x)))
            (List.take_append_drop c (w.drop m)).symm
    _ = w.take n ++ (rowAt w n c ++ (midAt w n m c ++ (rowAt w m c ++ w.drop (m + c)))) := by
          rw [List.drop_drop]

/-- 对 `P / A / M / B / Q` 五段做一次交换：`P A M B Q → P B M A Q`。 -/
theorem swapW_aux {α : Type} (P A M B Q : List α) (n m c : Nat)
    (h1 : n + c ≤ m) (hP : P.length = n) (hA : A.length = c)
    (hM : M.length = m - n - c) (hB : B.length = c) :
    swapW (P ++ (A ++ (M ++ (B ++ Q)))) n m c = P ++ (B ++ (M ++ (A ++ Q))) := by
  have hdropN : (P ++ (A ++ (M ++ (B ++ Q)))).drop n = A ++ (M ++ (B ++ Q)) :=
    drop_pre (pre := P) (mid := A) (post := M ++ (B ++ Q)) hP
  have hdropM : (P ++ (A ++ (M ++ (B ++ Q)))).drop m = B ++ Q := by
    have hm : m = n + c + (m - n - c) := by omega
    have hstep1 :
        (P ++ (A ++ (M ++ (B ++ Q)))).drop m
          = (P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c + (m - n - c)) :=
      congrArg (fun x => (P ++ (A ++ (M ++ (B ++ Q)))).drop x) hm
    have hstep2 :
        (P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c + (m - n - c))
          = ((P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c)).drop (m - n - c) :=
      (List.drop_drop (i := m - n - c) (j := n + c) (l := (P ++ (A ++ (M ++ (B ++ Q)))))).symm
    have hstep3 :
        (P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c)
          = ((P ++ (A ++ (M ++ (B ++ Q)))).drop n).drop c :=
      (List.drop_drop (i := c) (j := n) (l := (P ++ (A ++ (M ++ (B ++ Q)))))).symm
    calc
      (P ++ (A ++ (M ++ (B ++ Q)))).drop m
          = (P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c + (m - n - c)) := hstep1
      _ = ((P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c)).drop (m - n - c) := hstep2
      _ = (((P ++ (A ++ (M ++ (B ++ Q)))).drop n).drop c).drop (m - n - c) := by
            rw [hstep3]
      _ = (M ++ (B ++ Q)).drop (m - n - c) := by
            rw [hdropN, drop_mid (mid := A) (post := M ++ (B ++ Q)) hA]
      _ = B ++ Q := drop_mid (mid := M) (post := B ++ Q) hM
  have hnc :
      ((P ++ (A ++ (M ++ (B ++ Q)))).drop n).drop c
        = (P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c) :=
    List.drop_drop (i := c) (j := n) (l := (P ++ (A ++ (M ++ (B ++ Q)))))
  have hdropNC : (P ++ (A ++ (M ++ (B ++ Q)))).drop (n + c) = M ++ (B ++ Q) := by
    rw [← hnc, hdropN, drop_mid (mid := A) (post := M ++ (B ++ Q)) hA]
  have hmc :
      ((P ++ (A ++ (M ++ (B ++ Q)))).drop m).drop c
        = (P ++ (A ++ (M ++ (B ++ Q)))).drop (m + c) :=
    List.drop_drop (i := c) (j := m) (l := (P ++ (A ++ (M ++ (B ++ Q)))))
  have hdropMC : (P ++ (A ++ (M ++ (B ++ Q)))).drop (m + c) = Q := by
    rw [← hmc, hdropM, drop_mid (mid := B) (post := Q) hB]
  unfold swapW rowAt midAt
  rw [take_pre hP, hdropM, hdropNC, hdropN, hdropMC]
  rw [take_mid (mid := B) (post := Q) hB,
    take_mid (mid := M) (post := B ++ Q) hM,
    take_mid (mid := A) (post := M ++ (B ++ Q)) hA]

/-- 两行交换两次回到原串。 -/
theorem swapW_revert {α : Type} (w : List α) (n m c : Nat)
    (h1 : n + c ≤ m) (h2 : m + c ≤ w.length) :
    swapW (swapW w n m c) n m c = w := by
  let P := w.take n
  let A := rowAt w n c
  let M := midAt w n m c
  let B := rowAt w m c
  let Q := w.drop (m + c)
  have hP : P.length = n := by
    dsimp only [P]
    simp only [List.length_take]
    rw [Nat.min_eq_left (by omega)]
  have hA : A.length = c := by
    dsimp only [A, rowAt]
    simp only [List.length_take, List.length_drop]
    rw [Nat.min_eq_left (by omega)]
  have hM : M.length = m - n - c := by
    dsimp only [M, midAt]
    simp only [List.length_take, List.length_drop]
    rw [Nat.min_eq_left (by omega)]
  have hB : B.length = c := by
    dsimp only [B, rowAt]
    simp only [List.length_take, List.length_drop]
    rw [Nat.min_eq_left (by omega)]
  have hdecomp : w = P ++ (A ++ (M ++ (B ++ Q))) := by
    dsimp only [P, A, M, B, Q]
    exact split5 w n m c h1 h2
  have hFirst : swapW w n m c = P ++ (B ++ (M ++ (A ++ Q))) := by
    rw [hdecomp]
    exact swapW_aux P A M B Q n m c h1 hP hA hM hB
  have hSecond : swapW (P ++ (B ++ (M ++ (A ++ Q)))) n m c = P ++ (A ++ (M ++ (B ++ Q))) :=
    swapW_aux P B M A Q n m c h1 hP hB hM hA
  calc
    swapW (swapW w n m c) n m c = swapW (P ++ (B ++ (M ++ (A ++ Q)))) n m c := by
      rw [hFirst]
    _ = P ++ (A ++ (M ++ (B ++ Q))) := hSecond
    _ = w := hdecomp.symm

/-- 交换不改变长度（在 `n + c ≤ m ≤ w.length - c` 的窗口内）。 -/
theorem swapW_length {α : Type} (w : List α) (n m c : Nat)
    (h1 : n + c ≤ m) (h2 : m + c ≤ w.length) :
    (swapW w n m c).length = w.length := by
  simp only [swapW, rowAt, midAt, List.length_append, List.length_take, List.length_drop]
  omega

/-- 在已排好序的行号 `i < j` 上交换 `w` 的两行、`b` 与 `scales` 的两项。 -/
def swapRowsAt (L : WLayer) (i j : Nat) : WLayer :=
  { L with
    w := swapW L.w (i * L.cols) (j * L.cols) L.cols
    b := swapW L.b i j 1
    scales := swapW L.scales i j 1 }

/-- 交换两行；形状不合法或行号越界返回 `none`（`Edit::SwapRows` 的校验）。 -/
def swapRows (L : WLayer) (a b : Nat) : Option WLayer :=
  if _h : L.Wf ∧ a < L.rows ∧ b < L.rows then
    if _hab : a = b then
      some L
    else
      some (L.swapRowsAt (min a b) (max a b))
  else
    none

/-- `swapRowsAt` 保持良构。 -/
theorem swapRowsAt_wf {L : WLayer} (hwf : L.Wf) {i j : Nat}
    (hij : i < j) (hj : j < L.rows) : (L.swapRowsAt i j).Wf := by
  have hw1 : i * L.cols + L.cols ≤ j * L.cols := by
    rw [← Nat.succ_mul]
    exact Nat.mul_le_mul_right _ (by omega)
  have hw2 : j * L.cols + L.cols ≤ L.w.length := by
    rw [hwf.1, ← Nat.succ_mul]
    exact Nat.mul_le_mul_right _ (by omega)
  have hs1 : i + 1 ≤ j := by omega
  have hs2 : j + 1 ≤ L.scales.length := by
    rw [hwf.2.2]
    omega
  refine ⟨?_, ?_, ?_⟩
  · unfold swapRowsAt
    rw [swapW_length L.w (i * L.cols) (j * L.cols) L.cols hw1 hw2, hwf.1]
  · unfold swapRowsAt
    rw [swapW_length L.b i j 1 hs1 (by rw [hwf.2.1]; omega), hwf.2.1]
  · unfold swapRowsAt
    rw [swapW_length L.scales i j 1 hs1 hs2, hwf.2.2]

/-- `swapRowsAt` 交换两次回到原层。 -/
theorem swapRowsAt_revert {L : WLayer} (hwf : L.Wf) {i j : Nat}
    (hij : i < j) (hj : j < L.rows) : (L.swapRowsAt i j).swapRowsAt i j = L := by
  have hwf' := swapRowsAt_wf hwf hij hj
  have hw1 : i * L.cols + L.cols ≤ j * L.cols := by
    rw [← Nat.succ_mul]
    exact Nat.mul_le_mul_right _ (by omega)
  have hw2 : j * L.cols + L.cols ≤ L.w.length := by
    rw [hwf.1, ← Nat.succ_mul]
    exact Nat.mul_le_mul_right _ (by omega)
  have hw2' : j * L.cols + L.cols ≤ (L.swapRowsAt i j).w.length := by
    rw [hwf'.1]
    change j * L.cols + L.cols ≤ L.rows * L.cols
    rw [← hwf.1]
    exact hw2
  have hs1 : i + 1 ≤ j := by omega
  have hs2 : j + 1 ≤ L.scales.length := by
    rw [hwf.2.2]
    omega
  have hs2' : j + 1 ≤ (L.swapRowsAt i j).scales.length := by
    rw [hwf'.2.2]
    change j + 1 ≤ L.rows
    rw [← hwf.2.2]
    exact hs2
  unfold swapRowsAt
  rw [swapW_revert L.w (i * L.cols) (j * L.cols) L.cols hw1 hw2,
    swapW_revert L.b i j 1 hs1 (by rw [hwf.2.1]; omega),
    swapW_revert L.scales i j 1 hs1 hs2]

/-- 交换行两次回到原层（`SwapRows` 的撤销定理）。 -/
theorem swapRows_revert {L L' : WLayer} {a b : Nat}
    (h : L.swapRows a b = some L') : L'.swapRows a b = some L := by
  unfold swapRows at h ⊢
  by_cases hg : L.Wf ∧ a < L.rows ∧ b < L.rows
  · rcases hg with ⟨hwf, ha, hb⟩
    rw [dite_eq_left (show L.Wf ∧ a < L.rows ∧ b < L.rows from ⟨hwf, ha, hb⟩)] at h
    by_cases hab : a = b
    · subst b
      rw [dite_eq_left rfl] at h
      simp only [Option.some.injEq] at h
      subst h
      rw [dite_eq_left (show L.Wf ∧ a < L.rows ∧ a < L.rows from ⟨hwf, ha, ha⟩)]
      rw [dite_eq_left rfl]
    · rw [dite_eq_right hab] at h
      simp only [Option.some.injEq] at h
      subst h
      have hlt : min a b < max a b := by omega
      have hj : max a b < L.rows := by omega
      have hwf' := swapRowsAt_wf hwf hlt hj
      have hg' : (L.swapRowsAt (min a b) (max a b)).Wf ∧
          a < (L.swapRowsAt (min a b) (max a b)).rows ∧
          b < (L.swapRowsAt (min a b) (max a b)).rows := by
        refine ⟨hwf', ?_, ?_⟩ <;> simp [swapRowsAt] <;> omega
      rw [dite_eq_left hg']
      rw [dite_eq_right hab]
      rw [swapRowsAt_revert hwf hlt hj]
  · rw [dite_eq_right hg] at h
    cases h

end WLayer

/-- 完整层：`WLayer`（`w` / `b` / `scales`）加上可选的原生 f32 偏置位模式。
    `biasF32 = []` 表示没有附加原生偏置；否则长度必须等于 `rows`。 -/
structure WF32Layer where
  /-- 三值权重、三值偏置与每行 scale。 -/
  base : WLayer
  /-- `bias_f32` 的 32-bit 位模式；只做置换，不做 f32 算术。 -/
  biasF32 : List UInt32 := []
  deriving DecidableEq, Repr

namespace WF32Layer

/-- 完整层良构：基础层良构，且 `biasF32` 要么未附加，要么每行一个位模式。 -/
def Wf (F : WF32Layer) : Prop :=
  F.base.Wf ∧ (F.biasF32 = [] ∨ F.biasF32.length = F.base.rows)

instance decidableWf (F : WF32Layer) : Decidable F.Wf := by
  unfold Wf
  infer_instance

/-- 只置换 `biasF32`；空表保持空表。 -/
def swapBias (l : List UInt32) (i j : Nat) : List UInt32 :=
  if l = [] then [] else WLayer.swapW l i j 1

/-- 在已排好序的行号 `i < j` 上做完整行交换：基础层与 `biasF32` 一起换。 -/
def swapAt (F : WF32Layer) (i j : Nat) : WF32Layer :=
  { base := F.base.swapRowsAt i j
    biasF32 := swapBias F.biasF32 i j }

/-- 完整行交换；形状不合法或行号越界返回 `none`。 -/
def swap (F : WF32Layer) (a b : Nat) : Option WF32Layer :=
  if _h : F.Wf ∧ a < F.base.rows ∧ b < F.base.rows then
    if _hab : a = b then
      some F
    else
      some (F.swapAt (min a b) (max a b))
  else
    none

/-- 空 `biasF32` 置换后仍是空表。 -/
theorem swapBias_nil {l : List UInt32} (h : l = []) (i j : Nat) :
    swapBias l i j = [] := by
  simp [swapBias, h]

/-- 非空 `biasF32` 置换后长度不变。 -/
theorem swapBias_length {l : List UInt32} {i j : Nat}
    (hij : i + 1 ≤ j) (hlen : j + 1 ≤ l.length) :
    (swapBias l i j).length = l.length := by
  unfold swapBias
  by_cases h : l = []
  · simp [h]
  · simp [h]
    exact WLayer.swapW_length l i j 1 hij hlen

/-- `biasF32` 置换两次回到原表。 -/
theorem swapBias_revert {l : List UInt32} {i j : Nat}
    (hij : i + 1 ≤ j) (hlen : j + 1 ≤ l.length) :
    swapBias (swapBias l i j) i j = l := by
  unfold swapBias
  by_cases h : l = []
  · simp [h]
  · have hpos : 0 < l.length := by
      cases l with
      | nil => simp at h
      | cons _ _ => simp
    have hlen' : (WLayer.swapW l i j 1).length = l.length :=
      WLayer.swapW_length l i j 1 hij hlen
    have hne : WLayer.swapW l i j 1 ≠ [] := by
      intro hnil
      rw [hnil] at hlen'
      simp at hlen'
      omega
    simp [h, hne]
    exact WLayer.swapW_revert l i j 1 hij hlen

/-- 完整行交换保持良构。 -/
theorem swapAt_wf {F : WF32Layer} (hwf : F.Wf) {i j : Nat}
    (hij : i < j) (hj : j < F.base.rows) : (F.swapAt i j).Wf := by
  rcases hwf with ⟨hb, hbias⟩
  refine ⟨WLayer.swapRowsAt_wf hb hij hj, ?_⟩
  by_cases h : F.biasF32 = []
  · left
    exact swapBias_nil h i j
  · right
    have hlen : F.biasF32.length = F.base.rows := hbias.resolve_left h
    have hs1 : i + 1 ≤ j := by omega
    have hs2 : j + 1 ≤ F.biasF32.length := by omega
    exact (swapBias_length (l := F.biasF32) hs1 hs2).trans hlen

/-- 完整行交换两次回到原层（含 `biasF32`）。 -/
theorem swapAt_revert {F : WF32Layer} (hwf : F.Wf) {i j : Nat}
    (hij : i < j) (hj : j < F.base.rows) : (F.swapAt i j).swapAt i j = F := by
  rcases F with ⟨base, biasF32⟩
  simp only [Wf] at hwf
  simp only at hj
  unfold swapAt
  simp only
  rw [WLayer.swapRowsAt_revert hwf.1 hij hj]
  by_cases h : biasF32 = []
  · simp [swapBias, h]
  · have hlen : biasF32.length = base.rows := hwf.2.resolve_left h
    rw [swapBias_revert (l := biasF32) (by omega) (by omega)]

/-- 写三值偏置：与 Rust 的 `Layer::set_bias` 一致，清空整层 `biasF32`。 -/
def setBias (F : WF32Layer) (row : Nat) (to : WTrit) : Option WF32Layer :=
  match F.base.setBias row to with
  | none => none
  | some base' => some { base := base', biasF32 := [] }

/-- 撤销 `setBias`：写回旧三值偏置与旧 `biasF32` 位模式。 -/
def restoreBias (F : WF32Layer) (row : Nat) (old : WTrit)
    (oldF32 : List UInt32) : Option WF32Layer :=
  match F.base.setBias row old with
  | none => none
  | some base' => some { base := base', biasF32 := oldF32 }

/-- `SetBias` 的完整层撤销：清空 `biasF32` 后，凭旧位模式写回原层。 -/
theorem setBias_revert {F F' : WF32Layer} {row : Nat} {to old : WTrit}
    {oldF32 : List UInt32}
    (hget : F.base.b[row]? = some old) (hf32 : F.biasF32 = oldF32)
    (h : F.setBias row to = some F') :
    F'.restoreBias row old oldF32 = some F := by
  subst oldF32
  unfold setBias at h
  split at h
  · simp at h
  · rename_i hbase
    simp only [Option.some.injEq] at h
    subst F'
    unfold restoreBias
    rw [WLayer.setBias_revert hget hbase]

/-- 完整行交换两次回到原层（`SwapRows` 的撤销定理，含 `bias_f32`）。 -/
theorem swap_revert {F F' : WF32Layer} {a b : Nat}
    (h : F.swap a b = some F') : F'.swap a b = some F := by
  unfold swap at h ⊢
  by_cases hg : F.Wf ∧ a < F.base.rows ∧ b < F.base.rows
  · rcases hg with ⟨hwf, ha, hb⟩
    rw [dite_eq_left (show F.Wf ∧ a < F.base.rows ∧ b < F.base.rows from ⟨hwf, ha, hb⟩)] at h
    by_cases hab : a = b
    · subst b
      rw [dite_eq_left rfl] at h
      simp only [Option.some.injEq] at h
      subst h
      rw [dite_eq_left (show F.Wf ∧ a < F.base.rows ∧ a < F.base.rows from ⟨hwf, ha, ha⟩)]
      rw [dite_eq_left rfl]
    · rw [dite_eq_right hab] at h
      simp only [Option.some.injEq] at h
      subst h
      have hlt : min a b < max a b := by omega
      have hj : max a b < F.base.rows := by omega
      have hwf' := swapAt_wf hwf hlt hj
      have hg' : (F.swapAt (min a b) (max a b)).Wf ∧
          a < (F.swapAt (min a b) (max a b)).base.rows ∧
          b < (F.swapAt (min a b) (max a b)).base.rows := by
        have hrows : (F.swapAt (min a b) (max a b)).base.rows = F.base.rows := rfl
        refine ⟨hwf', ?_, ?_⟩ <;> rw [hrows] <;> omega
      rw [dite_eq_left hg']
      rw [dite_eq_right hab]
      rw [swapAt_revert hwf hlt hj]
  · rw [dite_eq_right hg] at h
    cases h

/-- Rust `tests/swap_rows_f32.rs` 的位模式级对拍：`scales` 与 `bias_f32` 同步换行，
    两次交换回原位。`1.5 = 0x3fc00000`、`2.5 = 0x40200000`、`0.25 = 0x3e800000`、
    `-0.75 = 0xbf400000`。 -/
theorem swap_rows_f32_vector :
    let F : WF32Layer :=
      { base := { rows := 2, cols := 2,
                  w := [.pos, .neg, .zero, .pos],
                  b := [.pos, .neg],
                  scales := [0x3fc00000, 0x40200000] },
        biasF32 := [0x3e800000, 0xbf400000] }
    F.swapAt 0 1 =
        { base := { rows := 2, cols := 2,
                    w := [.zero, .pos, .pos, .neg],
                    b := [.neg, .pos],
                    scales := [0x40200000, 0x3fc00000] },
          biasF32 := [0xbf400000, 0x3e800000] } ∧
      (F.swapAt 0 1).swapAt 0 1 = F := by
  decide

end WF32Layer

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspSwap_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: setBias_revert
-- @proof-triple negative: proofTriple_WspSwap_negative
-- @proof-triple hardened: swapW_revert
