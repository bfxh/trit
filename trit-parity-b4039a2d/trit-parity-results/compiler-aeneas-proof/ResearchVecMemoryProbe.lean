abbrev Word := BitVec 64

abbrev Heap := Nat → Option (List Word)

def Heap.alloc (h : Heap) (addr : Nat) (cells : List Word) : Heap :=
  fun a => if a = addr then some cells else h a

def Heap.writeCell (h : Heap) (addr idx : Nat) (x : Word) : Heap :=
  fun a =>
    if a = addr then
      match h a with
      | some cells => some (cells.set idx x)
      | none => none
    else h a

structure Vec where
  addr : Nat
  len : Nat
  cap : Nat
  deriving DecidableEq

def Vec.Wf (h : Heap) (v : Vec) : Prop :=
  ∃ cells : List Word,
    h v.addr = some cells ∧ v.len ≤ cells.length ∧ cells.length = v.cap

def Vec.view (h : Heap) (v : Vec) : List Word :=
  match h v.addr with
  | some cells => cells.take v.len
  | none => []

theorem Vec.view_length {h : Heap} {v : Vec} (hwf : v.Wf h) :
    (v.view h).length = v.len := by
  rcases hwf with ⟨cells, hget, hle, _⟩
  simp [Vec.view, hget, List.length_take, Nat.min_eq_left hle]

theorem Vec.index_view {h : Heap} {v : Vec} (hwf : v.Wf h)
    (i : Nat) (hi : i < v.len) :
    ∃ cells : List Word, h v.addr = some cells ∧
      (v.view h).getD i 0 = cells.getD i 0 := by
  rcases hwf with ⟨cells, hget, hle, _⟩
  refine ⟨cells, hget, ?_⟩
  have hv : v.view h = cells.take v.len := by simp [Vec.view, hget]
  rw [hv, List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD]
  have hlt : i < (cells.take v.len).length := by
    simp [List.length_take, Nat.min_eq_left hle, hi]
  rw [List.getElem?_eq_getElem hlt, List.getElem?_eq_getElem (by omega)]
  simp [List.getElem_take]

theorem Vec.writeCell_wf {h : Heap} {v : Vec} (hwf : v.Wf h)
    (i : Nat) (hi : i < v.cap) (x : Word) :
    v.Wf (h.writeCell v.addr i x) := by
  rcases hwf with ⟨cells, hget, hle, hcap⟩
  refine ⟨cells.set i x, ?_, ?_, ?_⟩
  · simp [Heap.writeCell, hget]
  · rw [List.length_set]
    exact hle
  · rw [List.length_set, hcap]

theorem List.set_append_singleton {α : Type} (l : List α) (y x : α) :
    (l ++ [y]).set l.length x = l ++ [x] := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      simp [List.set_cons_succ, ih]

theorem List.set_append_singleton_at {α : Type} (l : List α) (y x : α)
    (i : Nat) (hi : i = l.length) :
    (l ++ [y]).set i x = l ++ [x] := by
  subst hi
  exact List.set_append_singleton l y x

theorem Vec.push_within_cap {h : Heap} {v : Vec} (hwf : v.Wf h)
    (hroom : v.len < v.cap) (x : Word) :
    let v' : Vec := { v with len := v.len + 1 }
    let h' : Heap := h.writeCell v.addr v.len x
    v'.Wf h' ∧ v'.view h' = v.view h ++ [x] := by
  rcases hwf with ⟨cells, hget, hle, hcap⟩
  have hidx : v.len < cells.length := by omega
  refine ⟨?_, ?_⟩
  · refine ⟨cells.set v.len x, ?_, ?_, ?_⟩
    · simp [Heap.writeCell, hget]
    · rw [List.length_set, hcap]
      exact Nat.succ_le_of_lt hroom
    · rw [List.length_set, hcap]
  · have htakecells : cells.take (v.len + 1) =
        cells.take v.len ++ [cells[v.len]'(by omega)] :=
      List.take_succ_eq_append_getElem hidx
    have hlen_take : (cells.take v.len).length = v.len := by
      simp [List.length_take, Nat.min_eq_left hle]
    have hset : (cells.set v.len x).take (v.len + 1) = cells.take v.len ++ [x] := by
      calc
        (cells.set v.len x).take (v.len + 1)
            = (cells.take (v.len + 1)).set v.len x := by rw [List.take_set]
        _ = ((cells.take v.len) ++ [cells[v.len]'(by omega)]).set v.len x := by
              rw [htakecells]
        _ = cells.take v.len ++ [x] :=
              List.set_append_singleton_at (cells.take v.len)
                (cells[v.len]'(by omega)) x v.len hlen_take.symm
    simp only [Vec.view, Heap.writeCell, hget, ↓reduceIte]
    exact hset

theorem Vec.truncate_wf {h : Heap} {v : Vec} (hwf : v.Wf h) (n : Nat) :
    ({ v with len := min n v.len }).Wf h := by
  rcases hwf with ⟨cells, hget, hle, hcap⟩
  refine ⟨cells, hget, ?_, hcap⟩
  show min n v.len ≤ cells.length
  omega

theorem Vec.truncate_view {h : Heap} {v : Vec} (hwf : v.Wf h) (n : Nat) :
    ({ v with len := min n v.len }).view h = (v.view h).take n := by
  rcases hwf with ⟨cells, hget, hle, _⟩
  simp only [Vec.view, hget, List.take_take, Nat.min_comm]

theorem Vec.grow_push {h : Heap} {v : Vec} (hwf : v.Wf h)
    (fresh : Nat) (_hfresh : h fresh = none) (x : Word) :
    let cells := (match h v.addr with
      | some cs => cs.take v.len
      | none => []) ++ [x]
    let h' := Heap.alloc h fresh cells
    let v' : Vec := { addr := fresh, len := v.len + 1, cap := v.len + 1 }
    v'.Wf h' ∧ v'.view h' = v.view h ++ [x] := by
  rcases hwf with ⟨oldCells, hget, hle, _⟩
  have hlen : (oldCells.take v.len ++ [x]).length = v.len + 1 := by
    simp [List.length_take, Nat.min_eq_left hle]
  refine ⟨?_, ?_⟩
  · refine ⟨oldCells.take v.len ++ [x], ?_, ?_, ?_⟩
    · simp [Heap.alloc, hget]
    · simp [hlen]
    · simp [hlen]
  · simp only [Vec.view, Heap.alloc, hget, ↓reduceIte]
    have htake_len : (oldCells.take v.len).length = v.len := by
      simp [List.length_take, Nat.min_eq_left hle]
    rw [List.take_of_length_le (by omega)]

inductive Perm where
  | free
  | shared
  | exclusive
  deriving DecidableEq

def Perm.acquireShared : Perm → Option Perm
  | .free => some .shared
  | .shared => some .shared
  | .exclusive => none

def Perm.releaseShared : Perm → Option Perm
  | .shared => some .free
  | _ => none

def Perm.acquireExclusive : Perm → Option Perm
  | .free => some .exclusive
  | _ => none

def Perm.releaseExclusive : Perm → Option Perm
  | .exclusive => some .free
  | _ => none

theorem Perm.exclusive_blocks_shared :
    Perm.exclusive.acquireShared = none := rfl

theorem Perm.shared_blocks_exclusive :
    Perm.shared.acquireExclusive = none := rfl

theorem Perm.exclusive_roundtrip :
    Perm.free.acquireExclusive.bind Perm.releaseExclusive = some Perm.free := rfl

theorem Perm.shared_roundtrip :
    Perm.free.acquireShared.bind Perm.releaseShared = some Perm.free := rfl
