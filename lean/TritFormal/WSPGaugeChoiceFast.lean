/-
trit-formal / WSPGaugeChoiceFast.lean

`choicesAtMinLayerKey` 通过 `candidateLayer` 走 `unrank` 的 well-founded 递归，内核
`decide` 不能把它化成具体列表。本文件给同一候选编号路径一份按 fuel 结构递归的
可执行模型（`unrankFuel` / `candidateLayerFast` / `rowAllowedFast` /
`choicesAtMinLayerKeyFast`），并证明在所有界内候选上它与原定义逐位相同：

- `unrankFuel_eq_unrank_of_lt`：`r < n!` 时 fuel = 列表长度足够，fuel 版等于原 `unrank`；
- `permAtFast_eq_permAt`：factoradic 反排名逐位相等；
- `candidateLayerFast_eq_candidateLayer` / `firstRowKeyFast_eq_firstRowKey` /
  `rowAllowedFast_eq_rowAllowed`：单个候选的层与首行预筛相等；
- `choicesAtMinLayerKeyFast_eq`：`kept` 与 `skipped` 等于原 `choicesAtMinLayerKey`。

这样 `WspVectors` 的 `GaugeChoices` 段可以直接用 `decide` 对拍 Rust
`choices_at_min_layer_key` 的逐分支读数，而不引入 `native_decide`。

边界：`layerKey` 仍不含 scale / bias_f32 / resid 尾部；对拍夹具统一取同 scale、
无 bias_f32、非残差层，此时尾部在所有候选上相同，不影响字典序。主定理
`[propext, Quot.sound]`，无 `Classical.choice`。
-/

-- @proof-triple positive: candidateLayerFast_eq_candidateLayer
-- @proof-triple negative: rowAllowedFast_out_of_range_ne_true
-- @proof-triple hardened: choicesAtMinLayerKeyFast_eq


import TritFormal.WSPGaugeInlineScan
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeChoiceFast

open CanonicalKey
open GaugeCandidate
open GaugeChoice
open GaugeIndex
open GaugePrefilter
open GaugeScan
open GaugeScanFilter
open GaugeRowTable
open GaugeInline

/-- 结构递归版 `unrank`：fuel 从列表长度开始，避免 well-founded 递归卡住 `decide`。 -/
def unrankFuel : Nat → List Nat → Nat → List Nat
  | 0, _, _ => []
  | fuel + 1, l, r =>
      if l.length = 0 then []
      else
        let b := fact (l.length - 1)
        let q := r / b
        if hq : q < l.length then
          l[q] :: unrankFuel fuel (removeAt l q) (r % b)
        else []

theorem unrankFuel_eq_unrank_of_lt : ∀ (fuel : Nat) (l : List Nat) (r : Nat),
    l.length ≤ fuel → r < fact l.length → unrankFuel fuel l r = unrank l r := by
  intro fuel
  induction fuel with
  | zero =>
      intro l r hlen _hr
      have hl : l = [] := by cases l <;> simp at hlen ⊢
      subst l
      simp [unrankFuel, unrank]
  | succ n ih =>
      intro l r hlen hr
      cases l with
      | nil => simp [unrankFuel, unrank]
      | cons x xs =>
          have hb : 0 < fact xs.length := fact_pos xs.length
          have hq : r / fact xs.length < (x :: xs).length := by
            have hlt : r < (xs.length + 1) * fact xs.length := by
              simpa [fact_succ] using hr
            exact (Nat.div_lt_iff_lt_mul hb).mpr (by simpa [Nat.mul_comm] using hlt)
          have hlen' : (removeAt (x :: xs) (r / fact xs.length)).length ≤ n := by
            rw [removeAt_length_of_lt hq]
            simpa using hlen
          have hr' : r % fact xs.length < fact (removeAt (x :: xs) (r / fact xs.length)).length := by
            rw [removeAt_length_of_lt hq]
            exact Nat.mod_lt _ hb
          rw [unrank_cons hq]
          simp only [unrankFuel, List.length_cons, Nat.add_sub_cancel, Nat.succ_ne_zero,
            ↓reduceIte]
          have hq' : r / fact xs.length < xs.length + 1 := hq
          rw [dif_pos hq']
          rw [ih (removeAt (x :: xs) (r / fact xs.length)) (r % fact xs.length) hlen' hr']

/-- 可执行的 factoradic 反排名。 -/
def permAtFast (n rank : Nat) : List Nat :=
  unrankFuel n (List.range n) rank

theorem permAtFast_eq_permAt {n rank : Nat} (hr : rank < fact n) :
    permAtFast n rank = permAt n rank := by
  unfold permAtFast permAt
  exact unrankFuel_eq_unrank_of_lt n (List.range n) rank (by simp) (by simpa using hr)

def candidatePermFast (n index : Nat) : List Nat :=
  permAtFast n (index / 2 ^ n)

def candidateSignsFast (n index : Nat) : List Bool :=
  maskBits n (index % 2 ^ n)

theorem candidatePermFast_eq_candidatePerm {n index : Nat}
    (h : index < fact n * 2 ^ n) :
    candidatePermFast n index = candidatePerm n index := by
  have hpow : 0 < 2 ^ n := Nat.two_pow_pos n
  have hr : index / 2 ^ n < fact n :=
    (Nat.div_lt_iff_lt_mul hpow).mpr (by simpa [Nat.mul_comm] using h)
  simp [candidatePermFast, candidatePerm, signedCandidate, permAtFast_eq_permAt hr]

theorem candidateSignsFast_eq_candidateSigns (n index : Nat) :
    candidateSignsFast n index = candidateSigns n index := by
  simp [candidateSignsFast, candidateSigns, signedCandidate]

/-- 结构递归版的候选层。 -/
def candidateLayerFast (l : Layer) (index : Nat) : Layer :=
  signedLayer l
    (fun r => (candidatePermFast l.rows index).getD r 0)
    (fun r => (candidateSignsFast l.rows index).getD r false)

theorem candidateLayerFast_eq_candidateLayer {l : Layer} {i : Nat}
    (hi : i < candidateCount l) :
    candidateLayerFast l i = candidateLayer l i := by
  have hp : candidatePermFast l.rows i = candidatePerm l.rows i := by
    apply candidatePermFast_eq_candidatePerm
    simpa [candidateCount] using hi
  have hs : candidateSignsFast l.rows i = candidateSigns l.rows i :=
    candidateSignsFast_eq_candidateSigns l.rows i
  simp [candidateLayerFast, candidateLayer, hp, hs]

def firstRowKeyFast (l : Layer) (i : Nat) : List Int :=
  (signedRow (rowAt l.w ((candidatePermFast l.rows i).getD 0 0))
    ((candidateSignsFast l.rows i).getD 0 false)).map Trit.toInt

theorem firstRowKeyFast_eq_firstRowKey {l : Layer} {i : Nat}
    (hi : i < candidateCount l) :
    firstRowKeyFast l i = firstRowKey l i := by
  have hp : candidatePermFast l.rows i = candidatePerm l.rows i := by
    apply candidatePermFast_eq_candidatePerm
    simpa [candidateCount] using hi
  have hs : candidateSignsFast l.rows i = candidateSigns l.rows i :=
    candidateSignsFast_eq_candidateSigns l.rows i
  simp [firstRowKeyFast, firstRowKey, candidateFirstRow, hp, hs]

/-- 结构递归版的行表预筛。 -/
def rowAllowedFast (l : Layer) (i : Nat) : Bool :=
  if i < candidateCount l then
    match rowMinKey l with
    | none => false
    | some m => decide (firstRowKeyFast l i = m)
  else false

theorem rowAllowedFast_out_of_range_ne_true (l : Layer) (i : Nat)
    (hi : ¬ i < candidateCount l) : rowAllowedFast l i ≠ true := by
  simp [rowAllowedFast, hi]

theorem rowAllowedFast_eq_rowAllowed {l : Layer} {i : Nat}
    (hi : i < candidateCount l) :
    rowAllowedFast l i = rowAllowed l i := by
  unfold rowAllowedFast rowAllowed
  simp only [hi, ↓reduceIte]
  have hk := firstRowKeyFast_eq_firstRowKey (l := l) (i := i) hi
  cases h : rowMinKey l <;> simp [hk]

/-- 扫描在 `xs` 上逐项一致时结果相同。 -/
theorem scanChoicesAllowed_congr {keys keys' : Nat → List Int}
    {allowed allowed' : Nat → Bool} {xs : List Nat}
    (hkeys : ∀ i ∈ xs, keys i = keys' i)
    (hallow : ∀ i ∈ xs, allowed i = allowed' i) :
    ∀ (best : Option (List Int)) (kept : List Nat),
      scanChoicesAllowed keys allowed xs best kept =
        scanChoicesAllowed keys' allowed' xs best kept := by
  induction xs with
  | nil => intro best kept; rfl
  | cons i rest ih =>
      intro best kept
      have hk : keys i = keys' i := hkeys i (by simp)
      have ha : allowed i = allowed' i := hallow i (by simp)
      have hrestk : ∀ j ∈ rest, keys j = keys' j := fun j hj => hkeys j (by simp [hj])
      have hresta : ∀ j ∈ rest, allowed j = allowed' j := fun j hj => hallow j (by simp [hj])
      have hrec := ih hrestk hresta
      dsimp only [scanChoicesAllowed]
      rw [ha]
      cases allowed' i with
      | false =>
          exact hrec best kept
      | true =>
          cases best with
          | none =>
              dsimp only [scanChoicesAllowed]
              rw [hk]
              exact hrec (some (keys' i)) [i]
          | some b =>
              dsimp only [scanChoicesAllowed]
              rw [hk]
              by_cases hlt : keyLtBool (keys' i) b = true
              · simp only [hlt, ↓reduceIte]
                exact hrec (some (keys' i)) [i]
              · simp only [hlt, ↓reduceIte]
                by_cases heq : keys' i = b
                · simp only [heq, ↓reduceIte]
                  exact hrec (some b) (kept ++ [i])
                · simp only [heq, ↓reduceIte]
                  exact hrec (some b) kept

/-- 结构递归版的 `choicesAtMinLayerKey`。 -/
def choicesAtMinLayerKeyFast (l : Layer) : List Nat × Nat :=
  if l.rows = 0 then
    (List.range (candidateCount l), 0)
  else
    let kept := (scanChoicesAllowed (fun i => layerKey (candidateLayerFast l i))
      (rowAllowedFast l) (List.range (candidateCount l)) none []).2
    (kept, candidateCount l - kept.length)

/-- **可执行版与 Rust 同形的 `choicesAtMinLayerKey` 完全一致**：逐分支 `kept` /
    `skipped` 相等，因而 `GaugeChoices` 向量可以用 `decide` 对拍 Rust。 -/
theorem choicesAtMinLayerKeyFast_eq (l : Layer) :
    choicesAtMinLayerKeyFast l = choicesAtMinLayerKey l := by
  unfold choicesAtMinLayerKeyFast choicesAtMinLayerKey
  by_cases hzero : l.rows = 0
  · simp [hzero]
  · simp only [hzero, ↓reduceIte]
    have hscan :
        scanChoicesAllowed (fun i => layerKey (candidateLayerFast l i))
            (rowAllowedFast l) (List.range (candidateCount l)) none [] =
          scanChoicesAllowed (fun i => layerKey (candidateLayer l i))
            (rowAllowed l) (List.range (candidateCount l)) none [] := by
      apply scanChoicesAllowed_congr
      · intro i hi
        exact congrArg layerKey
          (candidateLayerFast_eq_candidateLayer (List.mem_range.mp hi))
      · intro i hi
        exact rowAllowedFast_eq_rowAllowed (List.mem_range.mp hi)
    rw [hscan]

end GaugeChoiceFast
end WSP
end TritFormal