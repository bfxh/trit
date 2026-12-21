/-
trit-formal / WspTile.lean

`trit-wspace` 的矩形块编辑（`SetTile` / `FillTile`）模型：按行主序取矩形内的
扁平索引，逐点 `List.set` 写入；撤销记录按同一索引表写回旧值。

证明：

- `setTile_revert` / `fillTile_revert`：应用成功后再按旧值写回同一矩形，整层逐位还原；
- `tileIndices_nodup`：矩形索引表无重复，`writePairs_restore` 的充分条件；
- `tileIndices_bound`：良构层上矩形索引都在 `w` 的范围内。

边界：块内写入是 `List.set` 的折叠，不涉及 f32；形状检查（非零行列、越界、`values`
长度）显式放进 `setTile` / `fillTile` 的守卫。
-/

import Init.Data.List.Nat.Range
import Init.Data.List.Pairwise
import TritFormal.WspCore
import Init.RCases
import Init.Omega
namespace TritFormal

open WTrit
open Classical

namespace WTile

noncomputable section

def writePairs {α : Type} (w : List α) (ps : List (Nat × α)) : List α :=
  ps.foldl (fun acc p => acc.set p.1 p.2) w

theorem writePairs_length {α : Type} (w : List α) (ps : List (Nat × α)) :
    (writePairs w ps).length = w.length := by
  induction ps generalizing w with
  | nil => rfl
  | cons p ps ih =>
      obtain ⟨i, v⟩ := p
      change (writePairs (w.set i v) ps).length = w.length
      rw [ih (w.set i v), List.length_set]

theorem writePairs_append {α : Type} (w : List α) (xs ys : List (Nat × α)) :
    writePairs w (xs ++ ys) = writePairs (writePairs w xs) ys := by
  induction xs generalizing w with
  | nil => rfl
  | cons p ps ih =>
      obtain ⟨i, v⟩ := p
      simp [writePairs]

theorem getD_set_of_ne {α : Type} {i j : Nat} (h : i ≠ j)
    (w : List α) (v : α) (d : α) :
    (w.set i v).getD j d = w.getD j d := by
  simp [List.getD_eq_getElem?_getD, h]

theorem writePairs_getD_of_not_mem {α : Type}
    (w : List α) (ps : List (Nat × α)) (i : Nat) (d : α)
    (h : i ∉ ps.map Prod.fst) :
    (writePairs w ps).getD i d = w.getD i d := by
  induction ps generalizing w with
  | nil => rfl
  | cons p ps ih =>
      obtain ⟨j, v⟩ := p
      simp only [List.map_cons, List.mem_cons, not_or] at h
      change (writePairs (w.set j v) ps).getD i d = w.getD i d
      rw [ih]
      · exact getD_set_of_ne (Ne.symm h.1) w v d
      · exact h.2

theorem set_getD_self {α : Type} {i : Nat} (w : List α) (d : α)
    (h : i < w.length) :
    w.set i (w.getD i d) = w := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h]
  simp [List.set_getElem_self h]

theorem writePairs_cons_comm {α : Type} (w : List α) (p : Nat × α)
    (ps : List (Nat × α)) (h : p.1 ∉ ps.map Prod.fst) :
    writePairs (writePairs w ps) [p] = writePairs (writePairs w [p]) ps := by
  obtain ⟨i, v⟩ := p
  induction ps generalizing w with
  | nil => rfl
  | cons q qs ih =>
      obtain ⟨j, b⟩ := q
      simp only [List.map_cons, List.mem_cons, not_or] at h
      change writePairs (writePairs (w.set j b) qs) [(i, v)] =
        writePairs (writePairs w [(i, v)]) ((j, b) :: qs)
      rw [ih (w.set j b) h.2]
      simp only [writePairs, List.foldl_cons, List.foldl_nil]
      rw [List.set_comm b v (Ne.symm h.1)]

theorem writePairs_restore {α : Type} (w : List α)
    (ps : List (Nat × α)) (d : α)
    (hnd : (ps.map Prod.fst).Nodup)
    (hb : ∀ i ∈ ps.map Prod.fst, i < w.length) :
    writePairs (writePairs w ps)
      (ps.map (fun p => (p.1, w.getD p.1 d))) = w := by
  induction ps generalizing w with
  | nil => rfl
  | cons p ps ih =>
      obtain ⟨i, v⟩ := p
      simp only [List.map_cons, List.nodup_cons] at hnd
      have hi : i < w.length := hb i (by simp)
      have hb' : ∀ j ∈ ps.map Prod.fst, j < w.length := by
        intro j hj
        exact hb j (by simp [hj])
      let old := w.getD i d
      change writePairs (writePairs (writePairs (w.set i v) ps) [(i, old)])
        (ps.map (fun p => (p.1, w.getD p.1 d))) = w
      rw [writePairs_cons_comm (w := w.set i v) (p := (i, old)) (ps := ps) hnd.1]
      simp only [writePairs, List.foldl_cons, List.foldl_nil]
      rw [List.set_set]
      rw [set_getD_self w d hi]
      exact ih w hnd.2 hb'

def rowIndices (base start cols : Nat) : List Nat :=
  (List.range cols).map (fun c => base + start + c)

def tileIndices (L : WLayer) (row : Nat) : Nat → Nat → Nat → List Nat
  | 0, _, _ => []
  | rows + 1, cs, cols =>
      rowIndices (row * L.cols) cs cols ++
        tileIndices L (row + 1) rows cs cols

@[simp] theorem tileIndices_record (L : WLayer) (w : List WTrit) (row : Nat) :
    ∀ rows cs cols,
      tileIndices ({ L with w := w } : WLayer) row rows cs cols =
        tileIndices L row rows cs cols
  | 0, _, _ => rfl
  | rows + 1, cs, cols => by
      simp [tileIndices, tileIndices_record L w (row + 1) rows cs cols]

theorem rowIndices_length (base start cols : Nat) :
    (rowIndices base start cols).length = cols := by
  simp [rowIndices]

theorem tileIndices_length (L : WLayer) (row : Nat) :
    ∀ rows cs cols, (tileIndices L row rows cs cols).length = rows * cols
  | 0, _, _ => by simp [tileIndices]
  | rows + 1, cs, cols => by
      simp [tileIndices, rowIndices_length, tileIndices_length L (row + 1) rows cs cols,
        Nat.succ_mul]
      omega

theorem nodup_map_of_injective (f : Nat → Nat)
    (hf : ∀ a b, f a = f b → a = b) :
    ∀ n, ((List.range n).map f).Nodup
  | 0 => by simp
  | n + 1 => by
      rw [List.range_succ, List.map_append, List.nodup_append]
      have hnot : f n ∉ (List.range n).map f := by
        intro hmem
        rw [List.mem_map] at hmem
        obtain ⟨c, hc, hfc⟩ := hmem
        have hnc : c = n := hf c n hfc
        have hlt : c < n := List.mem_range.mp hc
        omega
      refine ⟨nodup_map_of_injective f hf n, ?_, ?_⟩
      · simp
      · intro a ha b hb
        simp at hb
        subst b
        intro hab
        exact hnot (hab ▸ ha)

theorem rowIndices_nodup (base start cols : Nat) :
    (rowIndices base start cols).Nodup := by
  unfold rowIndices
  exact nodup_map_of_injective (fun c => base + start + c) (by omega) cols

theorem rowIndices_lt (base start cols bound : Nat) (h : start + cols ≤ bound) :
    ∀ a ∈ rowIndices base start cols, a < base + bound := by
  intro a ha
  simp [rowIndices] at ha
  obtain ⟨c, hc, rfl⟩ := ha
  omega

theorem tileIndices_ge (L : WLayer) (row : Nat) :
    ∀ rows cs cols, ∀ b ∈ tileIndices L row rows cs cols, row * L.cols ≤ b
  | 0, _, _, b, hb => by simp [tileIndices] at hb
  | rows + 1, cs, cols, b, hb => by
      simp only [tileIndices, List.mem_append] at hb
      rcases hb with hb | hb
      · simp [rowIndices] at hb
        obtain ⟨c, hc, rfl⟩ := hb
        omega
      · have ih := tileIndices_ge L (row + 1) rows cs cols b hb
        have hle : row * L.cols ≤ (row + 1) * L.cols :=
          Nat.mul_le_mul_right _ (Nat.le_succ row)
        omega

theorem tileIndices_lt (L : WLayer) (row : Nat) :
    ∀ rows cs cols, cs + cols ≤ L.cols →
      ∀ a ∈ tileIndices L row rows cs cols, a < (row + rows) * L.cols
  | 0, _, _, _, a, ha => by simp [tileIndices] at ha
  | rows + 1, cs, cols, hcs, a, ha => by
      simp only [tileIndices, List.mem_append] at ha
      rcases ha with ha | ha
      · have hlt := rowIndices_lt (row * L.cols) cs cols L.cols hcs a ha
        have hle : (row + 1) * L.cols ≤ (row + (rows + 1)) * L.cols :=
          Nat.mul_le_mul_right _ (by omega)
        have hlt' : a < (row + 1) * L.cols := by
          rw [Nat.succ_mul]
          exact hlt
        omega
      · have ih := tileIndices_lt L (row + 1) rows cs cols hcs a ha
        have hle : (row + 1 + rows) * L.cols ≤ (row + (rows + 1)) * L.cols :=
          Nat.mul_le_mul_right _ (by omega)
        omega

theorem tileIndices_nodup (L : WLayer) (row : Nat) :
    ∀ rows cs cols, cs + cols ≤ L.cols →
      (tileIndices L row rows cs cols).Nodup
  | 0, _, _, _ => by simp [tileIndices]
  | rows + 1, cs, cols, hcs => by
      rw [tileIndices, List.nodup_append]
      refine ⟨rowIndices_nodup _ _ _, tileIndices_nodup L (row + 1) rows cs cols hcs, ?_⟩
      intro a ha b hb
      have halt := rowIndices_lt (row * L.cols) cs cols L.cols hcs a ha
      have hbge := tileIndices_ge L (row + 1) rows cs cols b hb
      have hlt' : a < (row + 1) * L.cols := by
        rw [Nat.succ_mul]
        exact halt
      omega

def tilePairs (idx : List Nat) (values : List WTrit) : List (Nat × WTrit) :=
  idx.zip values

def tileOldPairs (L : WLayer) (idx : List Nat) : List (Nat × WTrit) :=
  idx.map (fun i => (i, L.w.getD i .zero))

def writeTile (L : WLayer) (row rows cs cols : Nat) (values : List WTrit) : List WTrit :=
  writePairs L.w (tilePairs (tileIndices L row rows cs cols) values)

def readTile (L : WLayer) (row rows cs cols : Nat) : List WTrit :=
  (tileIndices L row rows cs cols).map (fun i => L.w.getD i .zero)

theorem writeTile_length (L : WLayer) (row rows cs cols : Nat) (values : List WTrit) :
    (writeTile L row rows cs cols values).length = L.w.length := by
  unfold writeTile
  exact writePairs_length L.w _

def undoTile (L : WLayer) (row rows cs cols : Nat) (values : List WTrit) : List WTrit :=
  writePairs (writeTile L row rows cs cols values)
    (tileOldPairs L (tileIndices L row rows cs cols))

theorem map_zip_fst {α β γ : Type} (l₁ : List α) (l₂ : List β) (g : α → γ)
    (h : l₂.length = l₁.length) :
    (l₁.zip l₂).map (fun p => g p.1) = l₁.map g := by
  induction l₁ generalizing l₂ with
  | nil => cases l₂ <;> simp at *
  | cons a as ih =>
      cases l₂ with
      | nil => simp at h
      | cons b bs =>
          simp only [List.zip_cons_cons, List.map_cons]
          rw [ih bs (by simpa using h)]

theorem zip_map_self (idx : List Nat) (g : Nat → WTrit) :
    idx.zip (idx.map g) = idx.map (fun i => (i, g i)) := by
  induction idx with
  | nil => rfl
  | cons i is ih => simp [ih]

theorem tileIndices_bound (L : WLayer) (row rows cs cols : Nat)
    (hwf : L.Wf) (hrows : row + rows ≤ L.rows) (hcols : cs + cols ≤ L.cols) :
    ∀ i ∈ tileIndices L row rows cs cols, i < L.w.length := by
  intro i hi
  have hlt := tileIndices_lt L row rows cs cols hcols i hi
  have hle : (row + rows) * L.cols ≤ L.rows * L.cols :=
    Nat.mul_le_mul_right _ hrows
  rw [hwf.1]
  omega

theorem undoTile_eq (L : WLayer) (row rows cs cols : Nat) (values : List WTrit)
    (hwf : L.Wf) (hrows : row + rows ≤ L.rows) (hcols : cs + cols ≤ L.cols)
    (hlen : values.length = rows * cols) :
    undoTile L row rows cs cols values = L.w := by
  let idx := tileIndices L row rows cs cols
  have hidx : idx.length = rows * cols := tileIndices_length L row rows cs cols
  have hvals : values.length = idx.length := by rw [hlen, hidx]
  have hzip : (tilePairs idx values).map Prod.fst = idx := by
    unfold tilePairs
    exact List.map_fst_zip (by omega)
  have hnd : ((tilePairs idx values).map Prod.fst).Nodup := by
    rw [hzip]
    exact tileIndices_nodup L row rows cs cols hcols
  have hb : ∀ i ∈ (tilePairs idx values).map Prod.fst, i < L.w.length := by
    intro i hi
    rw [hzip] at hi
    exact tileIndices_bound L row rows cs cols hwf hrows hcols i hi
  have hold : (tilePairs idx values).map (fun p => (p.1, L.w.getD p.1 .zero)) =
      tileOldPairs L idx := by
    unfold tilePairs tileOldPairs
    exact map_zip_fst idx values (fun i => (i, L.w.getD i .zero)) hvals
  unfold undoTile writeTile
  change writePairs (writePairs L.w (tilePairs idx values)) (tileOldPairs L idx) = L.w
  rw [← hold]
  exact writePairs_restore L.w (tilePairs idx values) .zero hnd hb

def tileFits (L : WLayer) (row rows cs cols : Nat) : Prop :=
  L.Wf ∧ rows ≠ 0 ∧ cols ≠ 0 ∧ row + rows ≤ L.rows ∧ cs + cols ≤ L.cols

instance decidableTileFits (L : WLayer) (row rows cs cols : Nat) :
    Decidable (tileFits L row rows cs cols) := by
  unfold tileFits WLayer.Wf
  infer_instance

def setTileValues (L : WLayer) (row rows cs cols : Nat) (values : List WTrit) : WLayer :=
  { L with w := writeTile L row rows cs cols values }

def setTile (L : WLayer) (row rows cs cols : Nat) (values : List WTrit) : Option WLayer :=
  if _h : tileFits L row rows cs cols ∧ values.length = rows * cols then
    some (setTileValues L row rows cs cols values)
  else
    none

def fillTile (L : WLayer) (row rows cs cols : Nat) (to : WTrit) : Option WLayer :=
  if _h : tileFits L row rows cs cols then
    some (setTileValues L row rows cs cols (List.replicate (rows * cols) to))
  else
    none

theorem setTile_revert {L L' : WLayer} {row rows cs cols : Nat} {values : List WTrit}
    (h : setTile L row rows cs cols values = some L') :
    setTile L' row rows cs cols (readTile L row rows cs cols) = some L := by
  unfold setTile at h ⊢
  split at h
  · rename_i hg
    simp only [Option.some.injEq] at h
    subst h
    have hg' : tileFits (setTileValues L row rows cs cols values)
        row rows cs cols := by
      refine ⟨?_, hg.1.2.1, hg.1.2.2.1, hg.1.2.2.2.1, hg.1.2.2.2.2⟩
      refine ⟨?_, hg.1.1.2⟩
      unfold setTileValues
      rw [writeTile_length]
      exact hg.1.1.1
    have hlen : (readTile L row rows cs cols).length = rows * cols := by
      unfold readTile
      rw [List.length_map, tileIndices_length]
    rw [dite_eq_left ⟨hg', hlen⟩]
    simp only [Option.some.injEq]
    unfold setTileValues writeTile
    simp
    have hzip : tilePairs (tileIndices L row rows cs cols)
          (readTile L row rows cs cols) =
        tileOldPairs L (tileIndices L row rows cs cols) := by
      unfold readTile tilePairs tileOldPairs
      exact zip_map_self _ _
    rw [hzip]
    change ({ L with w := undoTile L row rows cs cols values } = L)
    rw [undoTile_eq L row rows cs cols values hg.1.1 hg.1.2.2.2.1 hg.1.2.2.2.2 hg.2]
  · simp at h

theorem fillTile_revert {L L' : WLayer} {row rows cs cols : Nat} {to : WTrit}
    (h : fillTile L row rows cs cols to = some L') :
    setTile L' row rows cs cols (readTile L row rows cs cols) = some L := by
  unfold fillTile at h
  split at h
  · rename_i hg
    simp only [Option.some.injEq] at h
    subst h
    unfold setTile
    have hg' : tileFits (setTileValues L row rows cs cols
          (List.replicate (rows * cols) to)) row rows cs cols := by
      refine ⟨?_, hg.2.1, hg.2.2.1, hg.2.2.2.1, hg.2.2.2.2⟩
      refine ⟨?_, hg.1.2⟩
      unfold setTileValues
      rw [writeTile_length]
      exact hg.1.1
    have hlen : (readTile L row rows cs cols).length = rows * cols := by
      unfold readTile
      rw [List.length_map, tileIndices_length]
    rw [dite_eq_left ⟨hg', hlen⟩]
    simp only [Option.some.injEq]
    unfold setTileValues writeTile
    simp
    have hzip : tilePairs (tileIndices L row rows cs cols)
          (readTile L row rows cs cols) =
        tileOldPairs L (tileIndices L row rows cs cols) := by
      unfold readTile tilePairs tileOldPairs
      exact zip_map_self _ _
    rw [hzip]
    let vals := List.replicate (rows * cols) to
    change ({ L with w := undoTile L row rows cs cols vals } = L)
    rw [undoTile_eq L row rows cs cols vals hg.1 hg.2.2.2.1 hg.2.2.2.2 (by simp [vals])]
  · simp at h

end
end WTile
end TritFormal





-- @proof-triple positive: writePairs_getD_of_not_mem
-- @proof-triple negative: getD_set_of_ne
-- @proof-triple hardened: setTile_revert
