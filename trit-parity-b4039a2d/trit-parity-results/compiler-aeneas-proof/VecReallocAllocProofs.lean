import BorrowTreeAllocLayoutProofs

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option maxHeartbeats 2000000
set_option maxRecDepth 8192

namespace VecReallocModel

open BorrowAllocProof

theorem writeBytesFixed_cons (x : Nat) (xs vals : List Nat) (o : Nat) :
    writeBytesFixed (x :: xs) (o + 1) vals = x :: writeBytesFixed xs o vals := by
  simp only [writeBytesFixed, List.take_succ_cons, List.cons_append]
  have hidx : o + 1 + vals.length = (o + vals.length) + 1 := by omega
  rw [hidx, List.drop_succ_cons]

theorem writeBytesFixed_take_upto (l vals : List Nat) (off : Nat)
    (h : off + vals.length ≤ l.length) :
    (writeBytesFixed l off vals).take (off + vals.length) = l.take off ++ vals := by
  induction off generalizing l with
  | zero =>
      simp only [writeBytesFixed, Nat.zero_add, List.take_zero, List.nil_append]
      exact List.take_left
  | succ o ih =>
      cases l with
      | nil => simp at h
      | cons x xs =>
          have h' : o + vals.length ≤ xs.length := by
            simp only [List.length_cons] at h
            omega
          rw [writeBytesFixed_cons]
          have hidx : o + 1 + vals.length = (o + vals.length) + 1 := by omega
          rw [hidx, List.take_succ_cons, ih xs h']
          simp only [List.take_succ_cons, List.cons_append]

theorem updBlockBytes_eq_self_of_ne (bid : Nat) (nb : List Nat) (blk : MBlock) (h : blk.id ≠ bid) :
    updBlockBytes bid nb blk = blk := by
  simp [updBlockBytes, h]

theorem findLiveBlock_dealloc_ne_aux (did id : Nat) (hne : id ≠ did) (bs : List MBlock) :
    findLiveBlock id (bs.map (updBlockLive did)) = findLiveBlock id bs := by
  induction bs with
  | nil => rfl
  | cons b rest ih =>
      by_cases hbdid : b.id = did
      · have hbid : b.id ≠ id := by
          intro hh
          exact hne (by rw [← hh, hbdid])
        have hlivef : (updBlockLive did b).live = false := by simp [updBlockLive, hbdid]
        have hup_id : (updBlockLive did b).id = b.id := rfl
        simp only [List.map_cons, findLiveBlock, hup_id, hlivef, hbid, false_and, ↓reduceIte]
        exact ih
      · have hup : updBlockLive did b = b := by simp [updBlockLive, hbdid]
        simp only [List.map_cons, hup]
        rw [findLiveBlock, findLiveBlock, ih]

theorem findLiveBlock_dealloc_ne (m : MState) (did id : Nat) (hne : id ≠ did) :
    findLiveBlock id (dealloc m did).blocks = findLiveBlock id m.blocks :=
  findLiveBlock_dealloc_ne_aux did id hne m.blocks

theorem dealloc_preserves_other_ptrRead (m : MState) (did : Nat) (p : Ptr) (n : Nat)
    (hne : p.allocId ≠ did) :
    ptrRead (dealloc m did) p n = ptrRead m p n := by
  simp only [ptrRead, findLiveBlock_dealloc_ne m did p.allocId hne]

theorem findLiveBlock_ptrWrite {m m' : MState} {p : Ptr} {vals : List Nat}
    (hwr : ptrWrite m p vals = some m') :
    ∃ b nb, findLiveBlock p.allocId m.blocks = some b ∧
      findLiveBlock p.allocId m'.blocks = some (updBlockBytes b.id nb b) ∧
      nb = writeBytesFixed b.bytes p.offset vals := by
  obtain ⟨b, hfb, hg, rfl⟩ := ptrWrite_some_eq hwr
  refine ⟨b, writeBytesFixed b.bytes p.offset vals, hfb, ?_, rfl⟩
  rw [findLiveBlock_map_of_live_id]
  · rw [hfb]
    rfl
  · intro blk; rfl
  · intro blk; exact updBlockBytes_live _ _ blk

theorem ptrWrite_preserves_other_alloc_ptrRead {m m' : MState} {p1 p2 : Ptr} {vals : List Nat} {n : Nat}
    (hwr : ptrWrite m p1 vals = some m') (hne : p2.allocId ≠ p1.allocId) :
    ptrRead m' p2 n = ptrRead m p2 n := by
  obtain ⟨b, hfb, hg, hm'⟩ := ptrWrite_some_eq hwr
  have hbid : b.id = p1.allocId := (findLiveBlock_mem hfb).2.1
  have hmap_live : findLiveBlock p2.allocId m'.blocks =
      (findLiveBlock p2.allocId m.blocks).map
        (updBlockBytes b.id (writeBytesFixed b.bytes p1.offset vals)) := by
    rw [hm']
    exact findLiveBlock_map_of_live_id _ _ _ (fun blk => rfl) (fun blk => updBlockBytes_live _ _ blk)
  simp only [ptrRead, hmap_live]
  rcases option_eq_none_or_some (findLiveBlock p2.allocId m.blocks) with hfb2 | ⟨b2, hfb2⟩
  · rw [hfb2]
    rfl
  · rw [hfb2]
    simp only [Option.map_some]
    have hb2_id : b2.id = p2.allocId := (findLiveBlock_mem hfb2).2.1
    have hne2 : b2.id ≠ b.id := by
      rw [hb2_id, hbid]
      exact hne
    rw [updBlockBytes_eq_self_of_ne _ _ b2 hne2]

theorem findLiveBlock_allocState_self (m : MState) (size align : Nat) :
    findLiveBlock m.nextId (allocState m size align).blocks =
      some (MBlock.mk m.nextId (alignUp m.nextBase align) size align true (List.replicate size 0)) := by
  simp [findLiveBlock, allocState]

theorem findLiveBlock_allocState_ne (m : MState) (size align id : Nat) (h : id ≠ m.nextId) :
    findLiveBlock id (allocState m size align).blocks = findLiveBlock id m.blocks := by
  simp [findLiveBlock, allocState, Ne.symm h]

/-- `Vec` control block: provenance `allocId`, base address `base`, current length `len`, capacity `cap`. -/
structure CapVec where
  allocId : Nat
  base : Nat
  len : Nat
  cap : Nat
  deriving Repr, BEq

/-- Well-formedness of `v` relative to allocator state `m` for element byte size `sz`. -/
def VecWf (v : CapVec) (sz : Nat) (m : MState) : Prop :=
  ∃ b, findLiveBlock v.allocId m.blocks = some b ∧ v.base = b.base ∧
    b.size = v.cap * sz ∧ v.len ≤ v.cap

/-- Logical content of `v` as the first `v.len * sz` bytes of its live allocation block. -/
def vecLogicalBytes (m : MState) (v : CapVec) (sz : Nat) : List Nat :=
  match findLiveBlock v.allocId m.blocks with
  | some b => b.bytes.take (v.len * sz)
  | none => []

/-- Fresh `Vec` allocation with capacity `cap` and length `0` via the proven `allocState`. -/
def vecNew (cap sz al : Nat) (m : MState) : CapVec × MState :=
  let m1 := allocState m (cap * sz) al
  ({ allocId := m.nextId, base := alignUp m.nextBase al, len := 0, cap := cap }, m1)

/-- Capacity-aware `Vec::push` over byte elements of fixed size `sz` and alignment `al`:
- `elemBytes.length ≠ sz` rejected (`none`);
- `len < cap`: in-place `ptrWrite` at byte offset `len * sz`, same `allocId`/`base`/`cap`, no realloc;
- `len = cap`: `realloc` semantics — allocate fresh block of capacity `2*cap + 1` at `m.nextId`,
  copy `len*sz` live bytes, write new element, free old block via `dealloc` (old `allocId` becomes
  dangling; use-after-free rejected). -/
def vecPush (sz al : Nat) (v : CapVec) (elemBytes : List Nat) (m : MState) :
    Option (CapVec × MState) :=
  if elemBytes.length ≠ sz then none
  else if v.len < v.cap then
    match ptrWrite m { allocId := v.allocId, offset := v.len * sz } elemBytes with
    | none => none
    | some m1 => some ({ v with len := v.len + 1 }, m1)
  else
    match ptrRead m { allocId := v.allocId, offset := 0 } (v.len * sz) with
    | none => none
    | some oldBytes =>
        let m1 := allocState m ((2 * v.cap + 1) * sz) al
        match ptrWrite m1 { allocId := m.nextId, offset := 0 } oldBytes with
        | none => none
        | some m2 =>
            match ptrWrite m2 { allocId := m.nextId, offset := v.len * sz } elemBytes with
            | none => none
            | some m3 =>
                some ({ allocId := m.nextId, base := alignUp m.nextBase al,
                        len := v.len + 1, cap := 2 * v.cap + 1 }, dealloc m3 v.allocId)

/-- `Vec::truncate`: keeps allocation (`allocId`), `base`, `cap`, and heap state `m` unchanged;
only sets logical length to `min len n`. Never reallocates or frees. -/
def vecTruncate (v : CapVec) (n : Nat) : CapVec :=
  { v with len := min v.len n }

theorem vecNew_spec (m : MState) (cap sz al : Nat) (hwf : WfM m) (hsz : 0 < sz) (hal : 0 < al) :
    WfM (vecNew cap sz al m).2 ∧ VecWf (vecNew cap sz al m).1 sz (vecNew cap sz al m).2 ∧
      (vecNew cap sz al m).1.len = 0 ∧ (vecNew cap sz al m).1.cap = cap ∧
      vecLogicalBytes (vecNew cap sz al m).2 (vecNew cap sz al m).1 sz = [] := by
  have hwf1 : WfM (allocState m (cap * sz) al) := alloc_preserves_WfM hwf hal
  have hfl := findLiveBlock_allocState_self m (cap * sz) al
  have hv : VecWf { allocId := m.nextId, base := alignUp m.nextBase al, len := 0, cap := cap } sz
      (allocState m (cap * sz) al) := by
    refine ⟨MBlock.mk m.nextId (alignUp m.nextBase al) (cap * sz) al true (List.replicate (cap * sz) 0),
      hfl, rfl, rfl, Nat.zero_le _⟩
  refine ⟨hwf1, hv, rfl, rfl, ?_⟩
  simp [vecNew, vecLogicalBytes, hfl]



theorem ptrWrite_live_block_info {m m' : MState} {p : Ptr} {vals : List Nat} {b0 : MBlock}
    (hfb : findLiveBlock p.allocId m.blocks = some b0)
    (hwr : ptrWrite m p vals = some m') :
    ∃ b', findLiveBlock p.allocId m'.blocks = some b' ∧ b'.base = b0.base ∧
      b'.size = b0.size ∧ b'.bytes = writeBytesFixed b0.bytes p.offset vals := by
  obtain ⟨b, nb, hfb1, hfb2, hnb⟩ := findLiveBlock_ptrWrite hwr
  have hb_eq : b = b0 := Option.some.inj (hfb1.symm.trans hfb)
  subst b
  refine ⟨updBlockBytes b0.id nb b0, hfb2, rfl, rfl, ?_⟩
  rw [updBlockBytes_bytes_eq _ _ _ rfl, hnb]

theorem vecPush_in_place_spec (sz al : Nat) (v : CapVec) (elemBytes : List Nat) (m : MState)
    (hwf : WfM m) (hvwf : VecWf v sz m) (hlt : v.len < v.cap) (helem : elemBytes.length = sz) :
    ∃ v' m', vecPush sz al v elemBytes m = some (v', m') ∧
      WfM m' ∧ VecWf v' sz m' ∧
      v'.len = v.len + 1 ∧ v'.cap = v.cap ∧ v'.allocId = v.allocId ∧ v'.base = v.base ∧
      m'.nextId = m.nextId ∧ m'.nextBase = m.nextBase ∧
      vecLogicalBytes m' v' sz = vecLogicalBytes m v sz ++ elemBytes ∧
      (∀ (p : Ptr) (n : Nat), p.allocId ≠ v.allocId → ptrRead m' p n = ptrRead m p n) := by
  obtain ⟨b, hfb, hbase, hsize, hlencap⟩ := hvwf
  obtain ⟨hbmem, hbid, hblive⟩ := findLiveBlock_mem hfb
  obtain ⟨hW1, hW2, hW3, hW4, hW5, hW6⟩ := hwf
  have hbytes_len : b.bytes.length = v.cap * sz := (hW4 b hbmem).trans hsize
  have hwrite_len : v.len * sz + elemBytes.length ≤ b.bytes.length := by
    rw [helem, hbytes_len]
    have hm := Nat.mul_le_mul_right sz (show v.len + 1 ≤ v.cap by omega)
    rw [Nat.succ_mul] at hm
    exact hm
  let m1 : MState := { m with blocks := m.blocks.map (updBlockBytes b.id (writeBytesFixed b.bytes (v.len * sz) elemBytes)) }
  have hwr : ptrWrite m { allocId := v.allocId, offset := v.len * sz } elemBytes = some m1 := by
    simp [ptrWrite, hfb, m1, hwrite_len]
  have hwf1 : WfM m1 := ptrWrite_preserves_WfM ⟨hW1, hW2, hW3, hW4, hW5, hW6⟩ hwr
  obtain ⟨b1, hfl1, hb1_base, hb1_size, hb1_bytes⟩ :=
    ptrWrite_live_block_info (p := { allocId := v.allocId, offset := v.len * sz }) hfb hwr
  have hvec : vecPush sz al v elemBytes m = some ({ v with len := v.len + 1 }, m1) := by
    simp [vecPush, helem, hlt, hwr]
  refine ⟨{ v with len := v.len + 1 }, m1, hvec, hwf1, ?_, rfl, rfl, rfl, rfl, rfl, rfl, ?_, ?_⟩
  · refine ⟨b1, hfl1, ?_, ?_, ?_⟩
    · show v.base = b1.base
      exact hbase.trans hb1_base.symm
    · show b1.size = v.cap * sz
      exact hb1_size.trans hsize
    · show v.len + 1 ≤ v.cap
      omega
  · simp only [vecLogicalBytes, hfl1, hfb]
    rw [hb1_bytes]
    have hidx : (v.len + 1) * sz = v.len * sz + elemBytes.length := by
      rw [helem]
      exact Nat.succ_mul v.len sz
    rw [hidx]
    exact writeBytesFixed_take_upto b.bytes elemBytes (v.len * sz) hwrite_len
  · intro p n hp
    exact ptrWrite_preserves_other_alloc_ptrRead hwr hp

theorem vecPush_realloc_spec (sz al : Nat) (v : CapVec) (elemBytes : List Nat) (m : MState)
    (hwf : WfM m) (hvwf : VecWf v sz m) (hge : v.len = v.cap) (helem : elemBytes.length = sz)
    (hsz : 0 < sz) (hal : 0 < al) :
    ∃ v' m', vecPush sz al v elemBytes m = some (v', m') ∧
      WfM m' ∧ VecWf v' sz m' ∧
      v'.len = v.len + 1 ∧ v'.cap = 2 * v.cap + 1 ∧ v'.allocId ≠ v.allocId ∧
      m'.nextId = m.nextId + 1 ∧
      vecLogicalBytes m' v' sz = vecLogicalBytes m v sz ++ elemBytes ∧
      (∀ n, ptrRead m' { allocId := v.allocId, offset := 0 } n = none) ∧
      (∀ (vals : List Nat), ptrWrite m' { allocId := v.allocId, offset := 0 } vals = none) ∧
      (ptrRead m' { allocId := v'.allocId, offset := 0 } (v'.len * sz) =
        some (vecLogicalBytes m' v' sz)) := by
  obtain ⟨b, hfb, hbase, hsize, hlencap⟩ := hvwf
  obtain ⟨hbmem, hbid, hblive⟩ := findLiveBlock_mem hfb
  obtain ⟨hW1, hW2, hW3, hW4, hW5, hW6⟩ := hwf
  have hbytes_len : b.bytes.length = v.cap * sz := (hW4 b hbmem).trans hsize
  have hle_old : v.len * sz ≤ b.bytes.length := by
    rw [hbytes_len]
    exact Nat.mul_le_mul_right sz hlencap
  have hid_lt : v.allocId < m.nextId := by
    have := hW2 b hbmem
    rw [hbid] at this
    exact this
  have hid_ne : v.allocId ≠ m.nextId := by omega
  let oldBytes := b.bytes.take (v.len * sz)
  have hold_len : oldBytes.length = v.len * sz := by
    simp only [oldBytes, List.length_take]
    exact Nat.min_eq_left hle_old
  have hread : ptrRead m { allocId := v.allocId, offset := 0 } (v.len * sz) = some oldBytes := by
    simp [ptrRead, hfb, hle_old, oldBytes]
  let m1 := allocState m ((2 * v.cap + 1) * sz) al
  let nbk : MBlock := MBlock.mk m.nextId (alignUp m.nextBase al) ((2 * v.cap + 1) * sz) al true
    (List.replicate ((2 * v.cap + 1) * sz) 0)
  have hfl_nb : findLiveBlock m.nextId m1.blocks = some nbk := by
    simp [m1, nbk, findLiveBlock, allocState]
  have hwf1 : WfM m1 := alloc_preserves_WfM ⟨hW1, hW2, hW3, hW4, hW5, hW6⟩ hal
  have hnbklen : nbk.bytes.length = (2 * v.cap + 1) * sz := by simp [nbk]
  have hle_copy : 0 + oldBytes.length ≤ nbk.bytes.length := by
    have hm := Nat.mul_le_mul_right sz (show v.len ≤ 2 * v.cap + 1 by omega)
    omega
  let m2 : MState := { m1 with blocks := m1.blocks.map (updBlockBytes nbk.id (writeBytesFixed nbk.bytes 0 oldBytes)) }
  have hle_copy' : oldBytes.length ≤ (2 * v.cap + 1) * sz := by omega
  have hwr1 : ptrWrite m1 { allocId := m.nextId, offset := 0 } oldBytes = some m2 := by
    simp [ptrWrite, hfl_nb, hle_copy', m2, nbk]
  have hwf2 : WfM m2 := ptrWrite_preserves_WfM hwf1 hwr1
  obtain ⟨b1, hfl_m2, hb1_base, hb1_size, hb1_bytes⟩ :=
    ptrWrite_live_block_info (p := { allocId := m.nextId, offset := 0 }) hfl_nb hwr1
  have hb1_take_old : b1.bytes.take (v.len * sz) = oldBytes := by
    have h0 := writeBytesFixed_take_upto nbk.bytes oldBytes 0 hle_copy
    simp only [Nat.zero_add, List.take_zero, List.nil_append] at h0
    have h1 : b1.bytes = writeBytesFixed nbk.bytes 0 oldBytes := hb1_bytes
    rw [h1, ← hold_len]
    exact h0
  have hbound_w2 : v.len * sz + elemBytes.length ≤ b1.bytes.length := by
    obtain ⟨h2_1, h2_2, h2_3, h2_4, _, _⟩ := hwf2
    have hb1_mem := (findLiveBlock_mem hfl_m2).1
    have hlen1 : b1.bytes.length = b1.size := h2_4 b1 hb1_mem
    rw [hlen1, hb1_size]
    show v.len * sz + elemBytes.length ≤ (2 * v.cap + 1) * sz
    rw [helem]
    have hm := Nat.mul_le_mul_right sz (show v.len + 1 ≤ 2 * v.cap + 1 by omega)
    rw [Nat.succ_mul] at hm
    exact hm
  let m3 : MState := { m2 with blocks := m2.blocks.map (updBlockBytes b1.id (writeBytesFixed b1.bytes (v.len * sz) elemBytes)) }
  have hwr2 : ptrWrite m2 { allocId := m.nextId, offset := v.len * sz } elemBytes = some m3 := by
    simp [ptrWrite, hfl_m2, hbound_w2, m3]
  have hwf3 : WfM m3 := ptrWrite_preserves_WfM hwf2 hwr2
  obtain ⟨b2, hfl_m3, hb2_base, hb2_size, hb2_bytes⟩ :=
    ptrWrite_live_block_info (p := { allocId := m.nextId, offset := v.len * sz }) hfl_m2 hwr2
  let v' : CapVec := { allocId := m.nextId, base := alignUp m.nextBase al,
                       len := v.len + 1, cap := 2 * v.cap + 1 }
  let m' := dealloc m3 v.allocId
  have hne_new_old : v'.allocId ≠ v.allocId := by
    show m.nextId ≠ v.allocId
    omega
  have hfl_final : findLiveBlock v'.allocId m'.blocks = some b2 := by
    have hd := findLiveBlock_dealloc_ne m3 v.allocId v'.allocId hne_new_old
    rw [hd]
    exact hfl_m3
  have hvwf' : VecWf v' sz m' := by
    refine ⟨b2, hfl_final, ?_, ?_, ?_⟩
    · exact hb1_base.symm.trans hb2_base.symm
    · exact hb2_size.trans hb1_size
    · show v.len + 1 ≤ 2 * v.cap + 1
      omega
  have hwf' : WfM m' := dealloc_preserves_WfM m3 v.allocId hwf3
  have hlog' : vecLogicalBytes m' v' sz = vecLogicalBytes m v sz ++ elemBytes := by
    simp only [vecLogicalBytes, hfl_final, hfb]
    rw [hb2_bytes]
    have hidx : (v.len + 1) * sz = v.len * sz + elemBytes.length := by
      rw [helem]
      exact Nat.succ_mul v.len sz
    show (writeBytesFixed b1.bytes (v.len * sz) elemBytes).take ((v.len + 1) * sz) =
      b.bytes.take (v.len * sz) ++ elemBytes
    simp only [hidx, writeBytesFixed_take_upto b1.bytes elemBytes (v.len * sz) hbound_w2, hb1_take_old]
    rfl
  have hwr1' : ptrWrite (allocState m ((2 * v.cap + 1) * sz) al) { allocId := m.nextId, offset := 0 } oldBytes = some m2 := hwr1
  have hvec : vecPush sz al v elemBytes m = some (v', m') := by
    have hnlt : ¬ v.len < v.cap := by omega
    have hnel : ¬ (elemBytes.length ≠ sz) := by simp [helem]
    simp only [vecPush, hnel, hnlt, hread, ↓reduceIte, hwr1', hwr2]
    try rfl
  refine ⟨v', m', hvec, hwf', hvwf', rfl, rfl, hne_new_old, rfl, hlog', ?_, ?_, ?_⟩
  · intro n
    exact use_after_free_ptrRead_none m3 v.allocId 0 n
  · intro vals
    exact use_after_free_ptrWrite_none m3 v.allocId 0 vals
  · have hlen_b2 : b2.bytes.length = b2.size := by
      obtain ⟨_, _, _, h4', _, _⟩ := hwf'
      exact h4' b2 (findLiveBlock_mem hfl_final).1
    have hsize_b2 : b2.size = (2 * v.cap + 1) * sz := hb2_size.trans hb1_size
    have hvlen : v'.len = v.len + 1 := rfl
    have hle_read : 0 + v'.len * sz ≤ b2.bytes.length := by
      rw [Nat.zero_add, hlen_b2, hsize_b2, hvlen]
      exact Nat.mul_le_mul_right sz (by omega)
    have hle_read' : v'.len * sz ≤ b2.bytes.length := by omega
    simp only [ptrRead, vecLogicalBytes, hfl_final]
    simp [hle_read']

theorem vecPush_spec (sz al : Nat) (v : CapVec) (elemBytes : List Nat) (m : MState)
    (hwf : WfM m) (hvwf : VecWf v sz m) (helem : elemBytes.length = sz)
    (hsz : 0 < sz) (hal : 0 < al) :
    ∃ v' m', vecPush sz al v elemBytes m = some (v', m') ∧
      WfM m' ∧ VecWf v' sz m' ∧
      v'.len = v.len + 1 ∧
      vecLogicalBytes m' v' sz = vecLogicalBytes m v sz ++ elemBytes ∧
      ((v.len < v.cap → v'.allocId = v.allocId ∧ v'.cap = v.cap) ∧
       (v.len = v.cap → v'.allocId ≠ v.allocId ∧
         (∀ n, ptrRead m' { allocId := v.allocId, offset := 0 } n = none))) := by
  by_cases hlt : v.len < v.cap
  · obtain ⟨v', m', hrun, hwf', hvwf', hlen, hcap, haid, _, _, _, hlog, _⟩ :=
      vecPush_in_place_spec sz al v elemBytes m hwf hvwf hlt helem
    refine ⟨v', m', hrun, hwf', hvwf', hlen, hlog, ?_, ?_⟩
    · intro _; exact ⟨haid, hcap⟩
    · intro heq; omega
  · have hge : v.len = v.cap := by
      obtain ⟨b, _, _, _, hlc⟩ := hvwf
      omega
    obtain ⟨v', m', hrun, hwf', hvwf', hlen, hcap, haid, _, hlog, huaf, _, _⟩ :=
      vecPush_realloc_spec sz al v elemBytes m hwf hvwf hge helem hsz hal
    refine ⟨v', m', hrun, hwf', hvwf', hlen, hlog, ?_, ?_⟩
    · intro h; omega
    · intro _; exact ⟨haid, huaf⟩

def vecPushList (sz al : Nat) (v : CapVec) (elems : List (List Nat)) (m : MState) :
    Option (CapVec × MState) :=
  match elems with
  | [] => some (v, m)
  | e :: rest =>
      match vecPush sz al v e m with
      | none => none
      | some (v1, m1) => vecPushList sz al v1 rest m1

/-- End-to-end multi-push sequence theorem on the proven byte allocator:
pushing any list of `sz`-byte elements into a fresh/well-formed `Vec` (interleaving in-place pushes
and capacity reallocations automatically) always succeeds, preserves `WfM` and `VecWf`, advances
`len` by `elems.length`, and makes logical byte content equal to the concatenation
`vecLogicalBytes ++ elems.flatten`. -/
theorem vecPushList_spec (sz al : Nat) (v : CapVec) (elems : List (List Nat)) (m : MState)
    (hwf : WfM m) (hvwf : VecWf v sz m)
    (helems : ∀ e ∈ elems, e.length = sz) (hsz : 0 < sz) (hal : 0 < al) :
    ∃ v' m', vecPushList sz al v elems m = some (v', m') ∧
      WfM m' ∧ VecWf v' sz m' ∧
      v'.len = v.len + elems.length ∧
      vecLogicalBytes m' v' sz = vecLogicalBytes m v sz ++ elems.flatten := by
  induction elems generalizing v m with
  | nil =>
      exact ⟨v, m, rfl, hwf, hvwf, by simp, by simp⟩
  | cons e rest ih =>
      have he : e.length = sz := helems e (by simp)
      have hrest : ∀ x ∈ rest, x.length = sz := fun x hx => helems x (List.mem_cons_of_mem _ hx)
      obtain ⟨v1, m1, hpush, hwf1, hvwf1, hlen1, hlog1, _, _⟩ :=
        vecPush_spec sz al v e m hwf hvwf he hsz hal
      obtain ⟨vN, mN, hrunN, hwfN, hvwfN, hlenN, hlogN⟩ := ih v1 m1 hwf1 hvwf1 hrest
      refine ⟨vN, mN, ?_, hwfN, hvwfN, ?_, ?_⟩
      · show (match vecPush sz al v e m with
              | none => none
              | some (v1', m1') => vecPushList sz al v1' rest m1') = _
        rw [hpush]
        exact hrunN
      · rw [hlenN, hlen1]
        simp [List.length_cons]
        omega
      · rw [hlogN, hlog1, List.append_assoc]
        rfl

theorem vecTruncate_spec (v : CapVec) (n : Nat) (sz : Nat) (m : MState) (hvwf : VecWf v sz m) :
    VecWf (vecTruncate v n) sz m ∧
      (vecTruncate v n).allocId = v.allocId ∧ (vecTruncate v n).base = v.base ∧
      (vecTruncate v n).cap = v.cap ∧
      vecLogicalBytes m (vecTruncate v n) sz =
        (vecLogicalBytes m v sz).take (min v.len n * sz) := by
  obtain ⟨b, hfb, hbase, hsize, hlencap⟩ := hvwf
  refine ⟨⟨b, hfb, hbase, hsize, by show min v.len n ≤ v.cap; omega⟩, rfl, rfl, rfl, ?_⟩
  simp only [vecLogicalBytes, vecTruncate, hfb]
  rw [List.take_take]
  have hle : (min v.len n) * sz ≤ v.len * sz := Nat.mul_le_mul_right sz (Nat.min_le_left _ _)
  rw [Nat.min_eq_left hle]

/-- After `truncate` to `n < cap`, `len` is `min len n < cap`, so a subsequent `push` is
guaranteed to execute in place (no reallocation, same `allocId` and `cap`). -/
theorem truncate_then_push_in_place (sz al : Nat) (v : CapVec) (n : Nat) (elemBytes : List Nat)
    (m : MState) (hwf : WfM m) (hvwf : VecWf v sz m) (hn : n < v.cap) (helem : elemBytes.length = sz) :
    ∃ v' m', vecPush sz al (vecTruncate v n) elemBytes m = some (v', m') ∧
      v'.allocId = v.allocId ∧ v'.cap = v.cap ∧ m'.nextId = m.nextId ∧
      (vecTruncate v n).len < (vecTruncate v n).cap := by
  have hlt : (vecTruncate v n).len < (vecTruncate v n).cap := by
    show min v.len n < v.cap
    omega
  obtain ⟨v', m', hrun, hwfp, hvwfp, hlenp, hcapp, haidp, hbasep, hnidp, hnbasp, hlogp, hothp⟩ :=
    vecPush_in_place_spec sz al (vecTruncate v n) elemBytes m hwf
      (vecTruncate_spec v n sz m hvwf).1 hlt helem
  exact ⟨v', m', hrun, haidp, hcapp, hnidp, hlt⟩

end VecReallocModel
