/-
trit-formal / WSPGaugeCandidate.lean

`gauge::canonicalize` 的生产展开路径不是“先物化整张候选表”，而是：

1. 过滤阶段只记候选编号 `index`；
2. 展开阶段用 `signed_permutation_at(rows, index)` 复原 `(perm, signs)`；
3. 由 `perm` 把源层第 `perm[r]` 行搬到输出第 `r` 行，再由 `signs[r]` 决定是否整行取反。

`WSPGaugeIndex` 已经把第 2 步的编号双射接到 `signedOrbit (range rows)`；本文件接第 3 步：
把 `(perm, signs)` 抬成真实 `Layer` 变换，并证明：

- `signedLayer` / `candidateLayer`：候选层的行主序物化；
- `candidateLayer_mem_layerCandidates`：界内编号对应的候选层落在
  `signedOrbit` 的像里——编号、枚举表、真实层三者对齐；`mem_layerCandidates`
  给出反向的精确成员刻画：表里每个层都恰好是某个“行置换 × 符号模式”的像；
- `signedLayer_keyShape` / `layerCandidates_keyShape`：任意候选层与本层
  层键等长（`KeyLengthShape`），所以 `WSPCanonicalKey` 的逐层过滤前提
  对真实候选成立，不是外部假设；
- `candidateLayer_zero` / `layerCandidates_length`：编号 0 是恒等变换，
  物化候选表仍恰有 `rows!·2^rows` 个元素；
- `candidateLayer_w_decomp` / `candidate_first_row_filter`：候选层首行分解，
  并把 `WSPCanonicalKey.first_row_filter_excludes_candidate` 实例化到真实候选——
  带符号首行严格更大的候选，整条层键也严格更大（Rust 首行预筛的 Lean 版）。

边界，不夸大：

- 这里只证“候选层形状正确、且编号落在枚举像里”；没有证候选层两两不同，
  而且它在行内容重复时确实不成立：两行都是 `Unknown` 的 `2 × 1` 层，
  `candidateLayer l 0` 与 `candidateLayer l 1`（恒等置换 + 首行取反）得到同一层。
  这是登记在案的负结果，不当作可用的去重前提；Rust `canonicalize` 的端到端
  refinement 仍未证；
- `Layer.scale` 与 Rust `layer_key` 里的 f32 位模式、`bias_f32`、`resid`
  仍不在本模型内；本文件的层键形状只覆盖 `w` / `b` 的长度骨架。
-/

import Init.Data.List.FinRange
import TritFormal.WSPGaugeIndex
import TritFormal.WSPCanonicalKey
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeCandidate

open CanonicalKey
open GaugeIndex

/-- 安全取一行：越界返回空行。 -/
def rowAt (w : List (List Trit)) (i : Nat) : List Trit :=
  match w[i]? with
  | some row => row
  | none => []

/-- 安全取一个偏置：越界返回 `Unknown`。 -/
def biasAt (b : List Trit) (i : Nat) : Trit :=
  match b[i]? with
  | some x => x
  | none => .Unknown

/-- 安全取一个 scale：越界返回 1。 -/
def scaleAt (s : List Rat) (i : Nat) : Rat :=
  match s[i]? with
  | some x => x
  | none => 1

/-- 按符号位取反一行权重。 -/
def signedRow (row : List Trit) (neg : Bool) : List Trit :=
  if neg then row.map Trit.neg else row

/-- 按符号位取反一个偏置。 -/
def signedBias (b : Trit) (neg : Bool) : Trit :=
  if neg then b.neg else b

/-- 候选层：输出第 `r` 行取源层的第 `p r` 行，`signs r` 决定是否取反。 -/
def signedLayer (l : Layer) (p : Nat → Nat) (signs : Nat → Bool) : Layer where
  rows := l.rows
  cols := l.cols
  w := (List.finRange l.rows).map (fun r =>
    signedRow (rowAt l.w (p r.val)) (signs r.val))
  b := (List.finRange l.rows).map (fun r =>
    signedBias (biasAt l.b (p r.val)) (signs r.val))
  s := (List.finRange l.rows).map (fun r => scaleAt l.s (p r.val))

/-- 编号对应的行置换表。 -/
def candidatePerm (n index : Nat) : List Nat :=
  (signedCandidate n index).1

/-- 编号对应的符号表。 -/
def candidateSigns (n index : Nat) : List Bool :=
  (signedCandidate n index).2

/-- 编号对应的真实候选层。 -/
def candidateLayer (l : Layer) (index : Nat) : Layer :=
  signedLayer l
    (fun r => (candidatePerm l.rows index).getD r 0)
    (fun r => (candidateSigns l.rows index).getD r false)

/-- 候选层的第一行（带符号）。 -/
def candidateFirstRow (l : Layer) (index : Nat) : List Trit :=
  signedRow (rowAt l.w ((candidatePerm l.rows index).getD 0 0))
    ((candidateSigns l.rows index).getD 0 false)

/-- 按 `signedOrbit` 的枚举物化一层全部候选层。 -/
def layerCandidates (l : Layer) : List Layer :=
  (signedOrbit (List.range l.rows)).map (fun c =>
    signedLayer l (fun r => c.1.getD r 0) (fun r => c.2.getD r false))

/-- 物化候选表的长度：仍然是精确的 `rows! · 2^rows`（映射不改变长度）。 -/
theorem layerCandidates_length (l : Layer) :
    (layerCandidates l).length = fact l.rows * 2 ^ l.rows := by
  simp [layerCandidates, signedOrbit_len]

theorem getD_eq_getElem {α : Type} [Inhabited α] {l : List α} {i : Nat}
    (h : i < l.length) (d : α) : l.getD i d = l[i] := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h]
  rfl

theorem map_finRange_getD {α : Type} [Inhabited α] (p : List α) (d : α) :
    (List.finRange p.length).map (fun r => p.getD r.val d) = p := by
  apply List.ext_getElem
  · simp
  · intro i hi1 hi2
    rw [List.getElem_map, List.getElem_finRange]
    rw [getD_eq_getElem (by simpa using hi2)]
    simp

theorem map_finRange_getElem {α : Type} (p : List α) :
    (List.finRange p.length).map (fun r => p[r.val]) = p := by
  apply List.ext_getElem
  · simp
  · intro i hi1 hi2
    rw [List.getElem_map, List.getElem_finRange]
    simp

theorem map_finRange_getElem_of_length {α : Type} {p : List α} {n : Nat}
    (h : p.length = n) : (List.finRange n).map (fun r => p[r.val]) = p := by
  subst n
  exact map_finRange_getElem p

theorem rowAt_eq_getD (w : List (List Trit)) (i : Nat) : rowAt w i = w.getD i [] := by
  unfold rowAt
  rw [List.getD_eq_getElem?_getD]
  cases w[i]? <;> rfl

theorem biasAt_eq_getD (b : List Trit) (i : Nat) : biasAt b i = b.getD i .Unknown := by
  unfold biasAt
  rw [List.getD_eq_getElem?_getD]
  cases b[i]? <;> rfl

theorem scaleAt_eq_getD (s : List Rat) (i : Nat) : scaleAt s i = s.getD i 1 := by
  unfold scaleAt
  rw [List.getD_eq_getElem?_getD]
  cases s[i]? <;> rfl

/-- 编号 0 的候选层就是原层：恒等置换 + 全 `false` 掩码。 -/
theorem candidateLayer_zero (l : Layer)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hs : l.s.length = l.rows) : candidateLayer l 0 = l := by
  cases l with
  | mk rows cols w b s =>
    dsimp at hw hb hs
    simp only [candidateLayer, signedLayer, candidatePerm, candidateSigns,
      signedCandidate, Nat.zero_div, Nat.zero_mod]
    rw [permAt_zero]
    simp [maskBits, signedRow, signedBias, rowAt_eq_getD, biasAt_eq_getD,
      scaleAt_eq_getD, hw, hb, hs]
    refine ⟨?_, ?_, ?_⟩
    · exact map_finRange_getElem_of_length hw
    · exact map_finRange_getElem_of_length hb
    · exact map_finRange_getElem_of_length hs

/-- 候选层非空时的首行分解：第 0 行就是 `candidateFirstRow`。 -/
theorem candidateLayer_w_decomp (l : Layer) (index : Nat) (hrows : 0 < l.rows) :
    (candidateLayer l index).w =
      candidateFirstRow l index ::
        (List.finRange (l.rows - 1)).map (fun r =>
          signedRow (rowAt l.w ((candidatePerm l.rows index).getD (r.val + 1) 0))
            ((candidateSigns l.rows index).getD (r.val + 1) false)) := by
  cases l with
  | mk rows cols w b s =>
    obtain ⟨n, rfl⟩ := Nat.exists_eq_succ_of_ne_zero (Nat.ne_of_gt hrows)
    simp [candidateFirstRow, candidateLayer, signedLayer, List.finRange_succ, List.map_map,
      Function.comp_def]

theorem rowAt_length_of_lt {w : List (List Trit)} {i : Nat} (h : i < w.length) :
    (rowAt w i).length = (w[i]).length := by
  unfold rowAt
  rw [List.getElem?_eq_getElem h]

theorem rowAt_mem_of_lt {w : List (List Trit)} {i : Nat} (h : i < w.length) :
    rowAt w i ∈ w := by
  unfold rowAt
  rw [List.getElem?_eq_getElem h]
  exact List.getElem_mem h

theorem signedRow_length (row : List Trit) (neg : Bool) :
    (signedRow row neg).length = row.length := by
  cases neg <;> simp [signedRow]

theorem signedLayer_w_length (l : Layer) (p : Nat → Nat) (signs : Nat → Bool) :
    (signedLayer l p signs).w.length = l.rows := by
  simp [signedLayer]

theorem signedLayer_b_length (l : Layer) (p : Nat → Nat) (signs : Nat → Bool) :
    (signedLayer l p signs).b.length = l.rows := by
  simp [signedLayer]

theorem sum_map_length_eq_mul (w : List (List Trit)) (cols : Nat)
    (h : ∀ row ∈ w, row.length = cols) :
    (w.map List.length).sum = w.length * cols := by
  induction w with
  | nil => simp
  | cons row rest ih =>
      have hrow : row.length = cols := h row (by simp)
      have hrest : ∀ x ∈ rest, x.length = cols := by
        intro x hx
        exact h x (by simp [hx])
      simp only [List.map_cons, List.sum_cons, List.length_cons]
      rw [hrow, ih hrest, Nat.add_mul, Nat.one_mul]
      omega

theorem signedLayer_row_length {l : Layer} {p : Nat → Nat} {signs : Nat → Bool}
    (hp : ∀ r < l.rows, p r < l.w.length)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ row ∈ (signedLayer l p signs).w, row.length = l.cols := by
  intro row hmem
  simp only [signedLayer, List.mem_map] at hmem
  rcases hmem with ⟨r, _hr, rfl⟩
  rw [signedRow_length]
  exact hrow _ (rowAt_mem_of_lt (hp r.val r.isLt))

theorem signedLayer_keyShape (l : Layer) (p : Nat → Nat) (signs : Nat → Bool)
    (hw_len : l.w.length = l.rows) (hb_len : l.b.length = l.rows)
    (hp : ∀ r < l.rows, p r < l.w.length)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    KeyLengthShape l (signedLayer l p signs) := by
  constructor
  · have hw' : ((signedLayer l p signs).w.map List.length).sum = l.rows * l.cols := by
      rw [sum_map_length_eq_mul _ _ (signedLayer_row_length hp hrow)]
      rw [signedLayer_w_length]
    have hw : (l.w.map List.length).sum = l.rows * l.cols := by
      rw [sum_map_length_eq_mul _ _ hrow, hw_len]
    rw [hw, hw']
  · rw [signedLayer_b_length, hb_len]

theorem candidatePerm_length {n index : Nat} (h : index < fact n * 2 ^ n) :
    (candidatePerm n index).length = n := by
  unfold candidatePerm signedCandidate
  have h' : index < 2 ^ n * fact n := by simpa [Nat.mul_comm] using h
  rw [(permAt_perm (div_lt_of_lt_mul h')).length_eq, List.length_range]

theorem candidatePerm_perm {n index : Nat} (h : index < fact n * 2 ^ n) :
    (candidatePerm n index).Perm (List.range n) := by
  unfold candidatePerm signedCandidate
  have h' : index < 2 ^ n * fact n := by simpa [Nat.mul_comm] using h
  exact permAt_perm (div_lt_of_lt_mul h')

theorem perm_getD_lt {p : List Nat} {n r : Nat} (hp : p.Perm (List.range n))
    (hr : r < n) : p.getD r 0 < n := by
  have hlen : p.length = n := by rw [hp.length_eq, List.length_range]
  rw [getD_eq_getElem (by rw [hlen]; exact hr)]
  have hmem : p[r]'(by rw [hlen]; exact hr) ∈ p :=
    List.getElem_mem (by rw [hlen]; exact hr)
  have hrange := (List.Perm.mem_iff hp).mp hmem
  simpa using List.mem_range.mp hrange

theorem candidatePerm_lt {n index r : Nat} (h : index < fact n * 2 ^ n) (hr : r < n) :
    (candidatePerm n index).getD r 0 < n :=
  perm_getD_lt (candidatePerm_perm h) hr

/-- 候选首行的行长就是本层列数。 -/
theorem candidateFirstRow_length (l : Layer) (index : Nat)
    (hrows : 0 < l.rows) (hindex : index < fact l.rows * 2 ^ l.rows)
    (hw_len : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    (candidateFirstRow l index).length = l.cols := by
  unfold candidateFirstRow
  rw [signedRow_length]
  exact hrow _ (rowAt_mem_of_lt (by rw [hw_len]; exact candidatePerm_lt hindex hrows))

/-- **候选层首行预筛**：同层两候选的带符号首行严格更大时，整条层键也严格更大。 -/
theorem candidate_first_row_filter
    {l : Layer} {i j : Nat} (hrows : 0 < l.rows)
    (hi : i < fact l.rows * 2 ^ l.rows)
    (hj : j < fact l.rows * 2 ^ l.rows)
    (hw_len : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (hlt : KeyLt ((candidateFirstRow l i).map Trit.toInt)
      ((candidateFirstRow l j).map Trit.toInt)) :
    KeyLt (layerKey (candidateLayer l i)) (layerKey (candidateLayer l j)) := by
  apply first_row_filter_excludes_candidate
    (hmin := candidateLayer_w_decomp l i hrows)
    (hcand := candidateLayer_w_decomp l j hrows)
  · rfl
  · rfl
  · exact candidateFirstRow_length l i hrows hi hw_len hrow
  · exact candidateFirstRow_length l j hrows hj hw_len hrow
  · exact hlt

theorem candidateSigns_length (n index : Nat) :
    (candidateSigns n index).length = n := by
  simp [candidateSigns, signedCandidate, maskBits_length]

theorem candidateLayer_keyShape (l : Layer) (index : Nat)
    (hindex : index < fact l.rows * 2 ^ l.rows)
    (hw_len : l.w.length = l.rows) (hb_len : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    KeyLengthShape l (candidateLayer l index) := by
  apply signedLayer_keyShape l
    (fun r => (candidatePerm l.rows index).getD r 0)
    (fun r => (candidateSigns l.rows index).getD r false)
  · exact hw_len
  · exact hb_len
  · intro r hr
    rw [hw_len]
    exact candidatePerm_lt hindex hr
  · exact hrow

theorem weightKey_perm {w1 w2 : List (List Trit)} (h : w1.Perm w2) :
    (weightKey w1).Perm (weightKey w2) := by
  induction h with
  | nil => exact List.Perm.refl _
  | cons x _ ih =>
      simp only [weightKey]
      exact List.Perm.append (List.Perm.refl _) ih
  | swap x y _ =>
      simp only [weightKey]
      refine (List.perm_append_comm (l₁ := y.map Trit.toInt)
        (l₂ := x.map Trit.toInt ++ weightKey _)).trans ?_
      rw [List.append_assoc]
      exact List.Perm.append (List.Perm.refl _) List.perm_append_comm
  | trans _ _ ih1 ih2 => exact ih1.trans ih2

theorem candidateLayer_mem_layerCandidates (l : Layer) (index : Nat)
    (hindex : index < fact l.rows * 2 ^ l.rows) :
    candidateLayer l index ∈ layerCandidates l := by
  unfold layerCandidates candidateLayer candidatePerm candidateSigns
  apply List.mem_map.mpr
  exact ⟨signedCandidate l.rows index,
    signedCandidate_mem_signedOrbit hindex, rfl⟩

/-- **候选表的成员刻画**：`layerCandidates l` 恰好是所有“行置换 × 符号模式”作用
到 `l` 上的像，不重不漏。 -/
theorem mem_layerCandidates {l c : Layer} :
    c ∈ layerCandidates l ↔
      ∃ (p : List Nat) (s : List Bool),
        List.Perm p (List.range l.rows) ∧ s.length = l.rows ∧
          c = signedLayer l (fun r => p.getD r 0) (fun r => s.getD r false) := by
  constructor
  · intro hc
    unfold layerCandidates at hc
    rcases List.mem_map.mp hc with ⟨⟨p, s⟩, hmem, rfl⟩
    have hs' : s.length = l.rows := by
      simpa using (mem_signedOrbit.mp hmem).2
    exact ⟨p, s, (mem_signedOrbit.mp hmem).1, hs', rfl⟩
  · rintro ⟨p, s, hp, hs, rfl⟩
    unfold layerCandidates
    exact List.mem_map.mpr
      ⟨(p, s), mem_signedOrbit.mpr ⟨hp, by simpa using hs⟩, rfl⟩

theorem layerCandidates_keyShape (l : Layer)
    (hw_len : l.w.length = l.rows) (hb_len : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ c ∈ layerCandidates l, KeyLengthShape l c := by
  intro c hc
  unfold layerCandidates at hc
  rcases List.mem_map.mp hc with ⟨pair, hpair, rfl⟩
  rcases pair with ⟨p, s⟩
  rcases signedOrbit_sound hpair with ⟨hpperm, hslen⟩
  apply signedLayer_keyShape l (fun r => p.getD r 0) (fun r => s.getD r false)
  · exact hw_len
  · exact hb_len
  · intro r hr
    rw [hw_len]
    exact perm_getD_lt hpperm (by simpa using hr)
  · exact hrow

end GaugeCandidate
end WSP
end TritFormal

-- @proof-triple positive: sum_map_length_eq_mul
-- @proof-triple negative: mem_layerCandidates
-- @proof-triple hardened: getD_eq_getElem
