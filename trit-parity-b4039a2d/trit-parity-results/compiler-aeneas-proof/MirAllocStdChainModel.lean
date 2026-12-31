import MirAllocStdChainEx
import MirAllocContract

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain

def stdOsFFI (fid : Nat) (vals : List SVal) (s : SState) : SFFIRes :=
  if fid = 7 then .cRet (SVal.u 1) s
  else if fid = 10 then
    match vals with
    | [.u sz, .u al] =>
        let b := alignUp s.nextPtr al
        .cRet (SVal.ptr b) { s with live := (b, sz) :: s.live, nextPtr := b + sz, allocLog := s.allocLog ++ [(b, sz)] }
    | _ => .cDiv s
  else if fid = 20 then
    match vals with
    | [.ptr p, .u sz, .u _al] =>
        if sz = 0 then .cRet (SVal.prod []) s
        else .cRet (SVal.prod []) { s with live := s.live.filter (fun q => !(q.1 == p)), freeLog := s.freeLog ++ [(p, sz)] }
    | _ => .cDiv s
  else if fid = 22 then .cDiv s
  else if fid = 25 then
    match vals with
    | [.u sz] =>
        let b := alignUp s.nextPtr 16
        .cRet (SVal.ptr b) { s with live := (b, sz) :: s.live, nextPtr := b + sz, allocLog := s.allocLog ++ [(b, sz)] }
    | _ => .cDiv s
  else if fid = 26 then
    match vals with
    | [p] =>
        .cRet (SVal.prod []) { s with live := match p with | .ptr pa => s.live.filter (fun q => !(q.1 == pa)) | _ => s.live }
    | _ => .cDiv s
  else if fid = 31 then .cDiv s
  else if fid = 44 then
    match vals with
    | [.ptr outA, .u alM, .u sz] =>
        let b := alignUp s.nextPtr alM
        let s1 := { s with live := (b, sz) :: s.live, nextPtr := b + sz, allocLog := s.allocLog ++ [(b, sz)] }
        .cRet (SVal.u 0) { s1 with mem := sset s1.mem outA (SVal.ptr b) }
    | _ => .cDiv s
  else .cDiv s

def stdOsConfig : SConfig :=
  { ubChecks := false, minAlign := 16, sizeOfUsize := 8, ffi := stdOsFFI, dynCall := fun _ _ s => .cDiv s }

theorem stdOsFFI_shim :
    ∀ (s_in : SState), ∃ s_out, stdOsFFI 7 [] s_in = .cRet (SVal.u 1) s_out ∧
      s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls := by
  intro s_in
  exact ⟨s_in, rfl, rfl, rfl, rfl⟩

theorem stdOsFFI_alloc (size al : Nat) :
    ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), stdOsFFI 10 [SVal.u size, SVal.u al] s_in = .cRet (SVal.ptr b) s_out := by
  intro s_in
  exact ⟨_, _, rfl⟩

theorem stdOsFFI_dealloc20 (pAddr size al : Nat) :
    ∀ (s_in : SState), ∃ s_out, stdOsFFI 20 [SVal.ptr pAddr, SVal.u size, SVal.u al] s_in = .cRet (SVal.prod []) s_out := by
  intro s_in
  by_cases hsz : size = 0
  · refine ⟨s_in, ?_⟩
    simp [stdOsFFI, hsz]
  · refine ⟨{ s_in with live := s_in.live.filter (fun q => !(q.1 == pAddr)), freeLog := s_in.freeLog ++ [(pAddr, size)] }, ?_⟩
    simp [stdOsFFI, hsz]

theorem stdOsFFI_malloc (size : Nat) :
    ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), stdOsFFI 25 [SVal.u size] s_in = .cRet (SVal.ptr b) s_out := by
  intro s_in
  exact ⟨_, _, rfl⟩

theorem stdOsFFI_free26 :
    ∀ (p : SVal) (s_in : SState), ∃ s_out, stdOsFFI 26 [p] s_in = .cRet (SVal.prod []) s_out := by
  intro p s_in
  exact ⟨_, rfl⟩

theorem stdOsFFI_div22 :
    ∀ (args : List SVal) (s_in : SState), ∃ sD, stdOsFFI 22 args s_in = .cDiv sD := by
  intro args s_in
  exact ⟨s_in, rfl⟩

theorem stdOsFFI_div31 :
    ∀ (args : List SVal) (s_in : SState), ∃ sD, stdOsFFI 31 args s_in = .cDiv sD := by
  intro args s_in
  exact ⟨s_in, rfl⟩

theorem stdOsFFI_pm_contract (al size : Nat) :
    ∀ (outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState),
      stdOsFFI 44 [SVal.ptr outA, SVal.u (Nat.max al stdOsConfig.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧
      slookup s_out.mem outA = some (SVal.ptr b) := by
  intro outA s_in
  refine ⟨alignUp s_in.nextPtr (Nat.max al 8),
    { s_in with
      live := (alignUp s_in.nextPtr (Nat.max al 8), size) :: s_in.live,
      nextPtr := alignUp s_in.nextPtr (Nat.max al 8) + size,
      allocLog := s_in.allocLog ++ [(alignUp s_in.nextPtr (Nat.max al 8), size)],
      mem := sset s_in.mem outA (SVal.ptr (alignUp s_in.nextPtr (Nat.max al 8))) }, ?_, ?_⟩
  · rfl
  · exact slookup_sset_self _ _ _

theorem std_model_alloc_chain (s : SState) (size al : Nat) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 9 ≤ f → sevalFn stdOsConfig S_PROG f 0 s [SVal.prod [SVal.u size, SVal.u al]] = SOutcome.ok (SVal.ptr b) s_fin) ∧
      (s_fin.calls = s.calls ++ [(7, []), (10, [SVal.u size, SVal.u al])]) := by
  have hsh : ∀ (s_in : SState), ∃ s_out, stdOsConfig.ffi 7 [] s_in = .cRet (SVal.u 1) s_out ∧
      s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls := stdOsFFI_shim
  have ha : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), stdOsConfig.ffi 10 [SVal.u size, SVal.u al] s_in = .cRet (SVal.ptr b) s_out :=
    stdOsFFI_alloc size al
  exact alloc_ex_std_chain (cfg := stdOsConfig) (s := s) size al hsh ha

theorem std_model_dealloc_chain (s : SState) (pAddr size al : Nat) :
    ∃ s_fin, (∀ f, 10 ≤ f → sevalFn stdOsConfig S_PROG f 1 s [SVal.ptr pAddr, SVal.prod [SVal.u size, SVal.u al]] = .ok (SVal.prod []) s_fin) ∧
      (s_fin.calls = s.calls ++ [(20, [SVal.ptr pAddr, SVal.u size, SVal.u al])]) := by
  have hd : ∀ (s_in : SState), ∃ s_out, stdOsConfig.ffi 20 [SVal.ptr pAddr, SVal.u size, SVal.u al] s_in = .cRet (SVal.prod []) s_out :=
    stdOsFFI_dealloc20 pAddr size al
  exact dealloc_std_chain (cfg := stdOsConfig) (s := s) pAddr size al hd

theorem std_model_rdl_alloc_malloc_chain (s : SState) (size al : Nat) (hal90 : al ≤ 16) (hal91 : al ≤ size) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 19 ≤ f → sevalFn stdOsConfig S_PROG f 3 s [SVal.u size, SVal.u al] = .ok (SVal.ptr b) s_fin) ∧
      (s_fin.calls = s.calls ++ [(25, [SVal.u size])]) := by
  have hm : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), stdOsConfig.ffi 25 [SVal.u size] s_in = .cRet (SVal.ptr b) s_out :=
    stdOsFFI_malloc size
  obtain ⟨b, s_fin, hc, hcalls⟩ := rdl_alloc_malloc_ex_std_chain (cfg := stdOsConfig) (s := s) (size := size) (al := al)
    (hub := rfl) (hl90 := hal90) (hl91 := hal91) (hffi_malloc := hm)
  refine ⟨b, s_fin, ?_, hcalls⟩
  intro f hf
  exact hc f (by omega)

theorem std_model_rdl_alloc_posix_memalign_chain (s : SState) (size al : Nat) (hal92 : ¬ (al ≤ 16)) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 23 ≤ f → sevalFn stdOsConfig S_PROG f 3 s [SVal.u size, SVal.u al] = .ok (SVal.ptr b) s_fin) ∧
      True := by
  have hpm : ∀ (outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState),
      stdOsConfig.ffi 44 [SVal.ptr outA, SVal.u (Nat.max al stdOsConfig.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧
      slookup s_out.mem outA = some (SVal.ptr b) := stdOsFFI_pm_contract al size
  have h92 : ¬ (al ≤ stdOsConfig.minAlign) := hal92
  obtain ⟨b, s_fin, hc, hpost⟩ := rdl_alloc_posix_memalign_ex_std_chain (cfg := stdOsConfig) (s := s) (size := size) (al := al)
    (hub := rfl) (hl92 := h92) (hffi_pm := hpm)
  refine ⟨b, s_fin, ?_, hpost⟩
  intro f hf
  exact hc f (by omega)

theorem std_model_rdl_dealloc_free_chain (s : SState) (pAddr size al : Nat) :
    ∃ s_fin, (∀ f, 8 ≤ f → sevalFn stdOsConfig S_PROG f 4 s [SVal.ptr pAddr, SVal.u size, SVal.u al] = .ok (SVal.prod []) s_fin) ∧ True := by
  have hf : ∀ (p : SVal) (s_in : SState), ∃ s_out, stdOsConfig.ffi 26 [p] s_in = .cRet (SVal.prod []) s_out := stdOsFFI_free26
  exact rdl_dealloc_std_chain (cfg := stdOsConfig) (s := s) pAddr size al rfl hf

theorem std_model_handle_alloc_error_chain (s : SState) (size al : Nat) :
    ∃ s_fin, (∀ f, 9 ≤ f → sevalFn stdOsConfig S_PROG f 2 s [SVal.prod [SVal.u size, SVal.u al]] = .extDiv 22 [SVal.u size, SVal.u al] s_fin) ∧
      (s_fin.calls = s.calls ++ [(22, [SVal.u size, SVal.u al])]) := by
  have hd : ∀ (args : List SVal) (s_in : SState), ∃ sD, stdOsConfig.ffi 22 args s_in = .cDiv sD := stdOsFFI_div22
  exact handle_alloc_error_std_chain (cfg := stdOsConfig) (s := s) size al hd

theorem std_model_process_abort_chain (s : SState) :
    ∃ s_fin, (∀ f, 6 ≤ f → sevalFn stdOsConfig S_PROG f 6 s [] = .extDiv 31 [] s_fin) ∧
      (s_fin.calls = s.calls ++ [(31, [])]) := by
  have hd : ∀ (args : List SVal) (s_in : SState), ∃ sD, stdOsConfig.ffi 31 args s_in = .cDiv sD := stdOsFFI_div31
  exact process_abort_std_chain (cfg := stdOsConfig) (s := s) hd

theorem stdOsFFI_alloc10_bump_contract_spec (s : SState) (m : MState) (sz al : Nat)
    (hinv : HeapInv m) (hsz : 0 < sz) (hal : 0 < al)
    (hl : s.live = m.live) (hn : s.nextPtr = m.nextPtr)
    (ha : s.allocLog = m.allocLog) (hf : s.freeLog = m.freeLog) :
    ∃ (b : Nat) (s' : SState),
      stdOsFFI 10 [SVal.u sz, SVal.u al] s = .cRet (SVal.ptr b) s' ∧
      b % al = 0 ∧
      s'.nextPtr = b + sz ∧
      (b, sz) ∈ s'.live ∧
      (∀ p, p ∈ s'.live ↔ (p = (b, sz) ∨ p ∈ s.live)) ∧
      s'.allocLog = s.allocLog ++ [(b, sz)] ∧
      s'.freeLog = s.freeLog := by
  have hmOp : bumpMallocOp sz al m = some ((mallocBlock m sz al).1, (mallocBlock m sz al).2) := by
    simp [bumpMallocOp]
  obtain ⟨hmod, hres⟩ := bumpAllocContract.malloc_ok m sz al (mallocBlock m sz al).1 (mallocBlock m sz al).2 hinv hsz hal hmOp
  have hb_def : (mallocBlock m sz al).1 = alignUp m.nextPtr al := rfl
  have hn_def : (mallocBlock m sz al).2.nextPtr = alignUp m.nextPtr al + sz := rfl
  have hl_def : (mallocBlock m sz al).2.live = (alignUp m.nextPtr al, sz) :: m.live := rfl
  have ha_def : (mallocBlock m sz al).2.allocLog = m.allocLog ++ [(alignUp m.nextPtr al, sz)] := rfl
  have hf_def : (mallocBlock m sz al).2.freeLog = m.freeLog := rfl
  refine ⟨alignUp s.nextPtr al, { s with live := (alignUp s.nextPtr al, sz) :: s.live, nextPtr := alignUp s.nextPtr al + sz, allocLog := s.allocLog ++ [(alignUp s.nextPtr al, sz)] }, rfl, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [hb_def] at hmod
    rw [hn]
    exact hmod
  · rfl
  · simp
  · intro p
    simp
  · rfl
  · rfl

theorem stdOsFFI_dealloc20_free_contract_spec (s : SState) (m : MState) (p sz : Nat)
    (hinv : HeapInv m) (hsz : 0 < sz) (hmem : (p, sz) ∈ m.live)
    (hl : s.live = m.live) (hn : s.nextPtr = m.nextPtr)
    (ha : s.allocLog = m.allocLog) (hf : s.freeLog = m.freeLog) :
    ∃ (s' : SState),
      stdOsFFI 20 [SVal.ptr p, SVal.u sz, SVal.u 0] s = .cRet (SVal.prod []) s' ∧
      (∀ q, q ∈ s'.live ↔ (q ∈ s.live ∧ q.1 ≠ p)) ∧
      s'.nextPtr = s.nextPtr ∧
      s'.allocLog = s.allocLog ∧
      s'.freeLog = s.freeLog ++ [(p, sz)] := by
  have hsz0 : sz ≠ 0 := by omega
  have hpair : pairInLive m.live p sz = true := (pairInLive_iff m.live p sz).mpr hmem
  obtain ⟨m', hm'⟩ := bumpAllocContract.free_exists m p sz hinv hsz hmem
  have hfb : freeBlock m p sz = some m' := hm'
  simp [freeBlock, hsz0, hpair] at hfb
  subst m'
  have hres := bumpAllocContract.free_ok m p sz _ hinv hsz hmem hm'
  refine ⟨{ s with live := s.live.filter (fun q => !(q.1 == p)), freeLog := s.freeLog ++ [(p, sz)] }, ?_, ?_, ?_, ?_, ?_⟩
  · simp [stdOsFFI, hsz0]
  · intro q
    rw [hl]
    exact hres.live_iff q
  · rfl
  · rfl
  · rfl

end StdChain
end MirAlloc
