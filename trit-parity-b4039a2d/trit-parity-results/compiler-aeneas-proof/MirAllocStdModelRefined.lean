import MirAllocStdChainModel
import MirAllocContract

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain

/-- Explicit word value used by the refined model. `SVal` has no `.undef` constructor, so the model writes
an explicit `SVal.u 0` word value and tracks it in `mem` (not a Rust `undef` semantics proof). -/
def sModelZeroWord : SVal := SVal.u 0

def sWriteWords (mem : List (Nat × SVal)) (base cnt : Nat) (v : SVal) : List (Nat × SVal) :=
  match cnt with
  | 0 => mem
  | n + 1 => (base + 8 * n, v) :: sWriteWords mem base n v

theorem slookup_sWriteWords_at (mem : List (Nat × SVal)) (base cnt : Nat) (v : SVal) (i : Nat) (hi : i < cnt) :
    slookup (sWriteWords mem base cnt v) (base + 8 * i) = some v := by
  induction cnt with
  | zero => omega
  | succ n ih =>
      by_cases hin : i = n
      · subst i
        simp [sWriteWords, slookup]
      · have hilt : i < n := by omega
        have hne : base + 8 * n ≠ base + 8 * i := by omega
        simp only [sWriteWords, slookup, hne, ↓reduceIte]
        exact ih hilt

theorem slookup_sWriteWords_outside (mem : List (Nat × SVal)) (base cnt : Nat) (v : SVal) (a : Nat)
    (hout : ∀ i, i < cnt → a ≠ base + 8 * i) :
    slookup (sWriteWords mem base cnt v) a = slookup mem a := by
  induction cnt with
  | zero => rfl
  | succ n ih =>
      have hne : base + 8 * n ≠ a := by
        intro heq
        exact hout n (by omega) (by omega)
      simp only [sWriteWords, slookup]
      rw [ite_eq_right hne]
      exact ih (fun i hi => hout i (by omega))

def findLiveSz (l : List (Nat × Nat)) (p : Nat) : Option Nat :=
  match l with
  | [] => none
  | (b, sz) :: rest => if b = p then some sz else findLiveSz rest p

/-- Refined pure model on `SState` (bookkeeping plus explicit `mem` word writes, still not libc C source). -/
def stdOsFFI2 (fid : Nat) (vals : List SVal) (s : SState) : SFFIRes :=
  if fid = 7 then .cRet (SVal.u 1) s
  else if fid = 10 then
    match vals with
    | [.u sz, .u al] =>
        let b := alignUp s.nextPtr al
        let mem1 := sWriteWords s.mem b (sz / 8) sModelZeroWord
        .cRet (SVal.ptr b) { s with live := (b, sz) :: s.live, mem := mem1, nextPtr := b + sz, allocLog := s.allocLog ++ [(b, sz)] }
    | _ => .cDiv s
  else if fid = 20 then
    match vals with
    | [.ptr p, .u sz, .u _al] =>
        if sz = 0 then .cRet (SVal.prod []) s
        else
          let mem1 := sWriteWords s.mem p (sz / 8) sModelZeroWord
          .cRet (SVal.prod []) { s with live := s.live.filter (fun q => !(q.1 == p)), mem := mem1, freeLog := s.freeLog ++ [(p, sz)] }
    | _ => .cDiv s
  else if fid = 22 then .cDiv s
  else if fid = 25 then
    match vals with
    | [.u sz] =>
        let b := alignUp s.nextPtr 16
        let mem1 := sWriteWords s.mem b (sz / 8) sModelZeroWord
        .cRet (SVal.ptr b) { s with live := (b, sz) :: s.live, mem := mem1, nextPtr := b + sz, allocLog := s.allocLog ++ [(b, sz)] }
    | _ => .cDiv s
  else if fid = 26 then
    match vals with
    | [p] =>
        match p with
        | .ptr pa =>
            match findLiveSz s.live pa with
            | none => .cRet (SVal.prod []) s
            | some sz =>
                let mem1 := sWriteWords s.mem pa (sz / 8) sModelZeroWord
                .cRet (SVal.prod []) { s with live := s.live.filter (fun q => !(q.1 == pa)), mem := mem1, freeLog := s.freeLog ++ [(pa, sz)] }
        | _ => .cRet (SVal.prod []) s
    | _ => .cDiv s
  else if fid = 31 then .cDiv s
  else if fid = 44 then
    match vals with
    | [.ptr outA, .u alM, .u sz] =>
        let b := alignUp s.nextPtr alM
        let mem1 := sWriteWords s.mem b (sz / 8) sModelZeroWord
        let s1 := { s with live := (b, sz) :: s.live, mem := mem1, nextPtr := b + sz, allocLog := s.allocLog ++ [(b, sz)] }
        .cRet (SVal.u 0) { s1 with mem := sset s1.mem outA (SVal.ptr b) }
    | _ => .cDiv s
  else .cDiv s

def stdOsConfig2 : SConfig :=
  { ubChecks := false, minAlign := 16, sizeOfUsize := 8, ffi := stdOsFFI2, dynCall := fun _ _ s => .cDiv s }

/-- Unified explicit FFI contract surface for the 8 extern boundary symbols reached by S_PROG. -/
structure StdAllocFFIContracts (cfg : SConfig) : Prop where
  shim_ok : ∀ (s_in : SState), ∃ s_out, cfg.ffi 7 [] s_in = .cRet (SVal.u 1) s_out ∧
      s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls
  alloc10_ok : ∀ (size al : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState),
      cfg.ffi 10 [SVal.u size, SVal.u al] s_in = .cRet (SVal.ptr b) s_out
  dealloc20_ok : ∀ (pAddr size al : Nat) (s_in : SState), ∃ s_out,
      cfg.ffi 20 [SVal.ptr pAddr, SVal.u size, SVal.u al] s_in = .cRet (SVal.prod []) s_out
  malloc25_ok : ∀ (size : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState),
      cfg.ffi 25 [SVal.u size] s_in = .cRet (SVal.ptr b) s_out
  free26_ok : ∀ (p : SVal) (s_in : SState), ∃ s_out, cfg.ffi 26 [p] s_in = .cRet (SVal.prod []) s_out
  pm44_ok : ∀ (al size outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState),
      cfg.ffi 44 [SVal.ptr outA, SVal.u (Nat.max al cfg.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧
      slookup s_out.mem outA = some (SVal.ptr b)
  div22_ok : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 22 args s_in = .cDiv sD
  div31_ok : ∀ (args : List SVal) (s_in : SState), ∃ sD, cfg.ffi 31 args s_in = .cDiv sD

theorem stdOsFFI2_satisfies_contracts : StdAllocFFIContracts stdOsConfig2 := by
  constructor
  · intro s_in
    exact ⟨s_in, rfl, rfl, rfl, rfl⟩
  · intro size al s_in
    exact ⟨_, _, rfl⟩
  · intro pAddr size al s_in
    by_cases hsz : size = 0
    · exact ⟨s_in, by simp [stdOsFFI2, stdOsConfig2, hsz]⟩
    · exact ⟨{ s_in with live := s_in.live.filter (fun q => !(q.1 == pAddr)), mem := sWriteWords s_in.mem pAddr (size / 8) sModelZeroWord, freeLog := s_in.freeLog ++ [(pAddr, size)] }, by simp [stdOsFFI2, stdOsConfig2, hsz]⟩
  · intro size s_in
    exact ⟨_, _, rfl⟩
  · intro p s_in
    cases p with
    | ptr pa =>
        cases hfind : findLiveSz s_in.live pa with
        | none => exact ⟨s_in, by simp [stdOsFFI2, stdOsConfig2, hfind]⟩
        | some sz => exact ⟨{ s_in with live := s_in.live.filter (fun q => !(q.1 == pa)), mem := sWriteWords s_in.mem pa (sz / 8) sModelZeroWord, freeLog := s_in.freeLog ++ [(pa, sz)] }, by simp [stdOsFFI2, stdOsConfig2, hfind]⟩
    | u n => exact ⟨s_in, by simp [stdOsFFI2, stdOsConfig2]⟩
    | b b => exact ⟨s_in, by simp [stdOsFFI2, stdOsConfig2]⟩
    | prod fs => exact ⟨s_in, by simp [stdOsFFI2, stdOsConfig2]⟩
    | fnp fid => exact ⟨s_in, by simp [stdOsFFI2, stdOsConfig2]⟩
  · intro al size outA s_in
    refine ⟨alignUp s_in.nextPtr (Nat.max al 8), { s_in with
      live := (alignUp s_in.nextPtr (Nat.max al 8), size) :: s_in.live,
      mem := sset (sWriteWords s_in.mem (alignUp s_in.nextPtr (Nat.max al 8)) (size / 8) sModelZeroWord) outA (SVal.ptr (alignUp s_in.nextPtr (Nat.max al 8))),
      nextPtr := alignUp s_in.nextPtr (Nat.max al 8) + size,
      allocLog := s_in.allocLog ++ [(alignUp s_in.nextPtr (Nat.max al 8), size)] }, ?_, ?_⟩
    · rfl
    · exact slookup_sset_self _ _ _
  · intro args s_in
    exact ⟨s_in, rfl⟩
  · intro args s_in
    exact ⟨s_in, rfl⟩

theorem contract_alloc_chain (cfg : SConfig) (hC : StdAllocFFIContracts cfg) (s : SState) (size al : Nat) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 9 ≤ f → sevalFn cfg S_PROG f 0 s [SVal.prod [SVal.u size, SVal.u al]] = SOutcome.ok (SVal.ptr b) s_fin) ∧
      (s_fin.calls = s.calls ++ [(7, []), (10, [SVal.u size, SVal.u al])]) := by
  have hsh : ∀ (s_in : SState), ∃ s_out, cfg.ffi 7 [] s_in = .cRet (SVal.u 1) s_out ∧
      s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls := hC.shim_ok
  have ha : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 10 [SVal.u size, SVal.u al] s_in = .cRet (SVal.ptr b) s_out :=
    hC.alloc10_ok size al
  exact alloc_ex_std_chain (cfg := cfg) (s := s) size al hsh ha

theorem contract_dealloc_chain (cfg : SConfig) (hC : StdAllocFFIContracts cfg) (s : SState) (pAddr size al : Nat) :
    ∃ s_fin, (∀ f, 10 ≤ f → sevalFn cfg S_PROG f 1 s [SVal.ptr pAddr, SVal.prod [SVal.u size, SVal.u al]] = .ok (SVal.prod []) s_fin) ∧
      (s_fin.calls = s.calls ++ [(20, [SVal.ptr pAddr, SVal.u size, SVal.u al])]) := by
  have hd : ∀ (s_in : SState), ∃ s_out, cfg.ffi 20 [SVal.ptr pAddr, SVal.u size, SVal.u al] s_in = .cRet (SVal.prod []) s_out :=
    hC.dealloc20_ok pAddr size al
  exact dealloc_std_chain (cfg := cfg) (s := s) pAddr size al hd

theorem contract_rdl_alloc_malloc_chain (cfg : SConfig) (hC : StdAllocFFIContracts cfg) (hub : cfg.ubChecks = false)
    (s : SState) (size al : Nat) (hal90 : al ≤ cfg.minAlign) (hal91 : al ≤ size) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 15 ≤ f → sevalFn cfg S_PROG f 3 s [SVal.u size, SVal.u al] = .ok (SVal.ptr b) s_fin) ∧
      (s_fin.calls = s.calls ++ [(25, [SVal.u size])]) := by
  have hm : ∀ (s_in : SState), ∃ (b : Nat) (s_out : SState), cfg.ffi 25 [SVal.u size] s_in = .cRet (SVal.ptr b) s_out :=
    hC.malloc25_ok size
  exact rdl_alloc_malloc_ex_std_chain (cfg := cfg) (s := s) (size := size) (al := al)
    (hub := hub) (hl90 := hal90) (hl91 := hal91) (hffi_malloc := hm)

theorem contract_rdl_alloc_posix_memalign_chain (cfg : SConfig) (hC : StdAllocFFIContracts cfg) (hub : cfg.ubChecks = false)
    (s : SState) (size al : Nat) (hal92 : ¬ (al ≤ cfg.minAlign)) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 19 ≤ f → sevalFn cfg S_PROG f 3 s [SVal.u size, SVal.u al] = .ok (SVal.ptr b) s_fin) ∧ True := by
  have hpm : ∀ (outA : Nat) (s_in : SState), ∃ (b : Nat) (s_out : SState),
      cfg.ffi 44 [SVal.ptr outA, SVal.u (Nat.max al cfg.sizeOfUsize), SVal.u size] s_in = .cRet (SVal.u 0) s_out ∧
      slookup s_out.mem outA = some (SVal.ptr b) := hC.pm44_ok al size
  exact rdl_alloc_posix_memalign_ex_std_chain (cfg := cfg) (s := s) (size := size) (al := al)
    (hub := hub) (hl92 := hal92) (hffi_pm := hpm)

theorem contract_rdl_dealloc_free_chain (cfg : SConfig) (hC : StdAllocFFIContracts cfg) (hub : cfg.ubChecks = false)
    (s : SState) (pAddr size al : Nat) :
    ∃ s_fin, (∀ f, 8 ≤ f → sevalFn cfg S_PROG f 4 s [SVal.ptr pAddr, SVal.u size, SVal.u al] = .ok (SVal.prod []) s_fin) ∧ True := by
  exact rdl_dealloc_std_chain (cfg := cfg) (s := s) pAddr size al hub hC.free26_ok

theorem contract_handle_alloc_error_chain (cfg : SConfig) (hC : StdAllocFFIContracts cfg) (s : SState) (size al : Nat) :
    ∃ s_fin, (∀ f, 9 ≤ f → sevalFn cfg S_PROG f 2 s [SVal.prod [SVal.u size, SVal.u al]] = .extDiv 22 [SVal.u size, SVal.u al] s_fin) ∧
      (s_fin.calls = s.calls ++ [(22, [SVal.u size, SVal.u al])]) := by
  exact handle_alloc_error_std_chain (cfg := cfg) (s := s) size al hC.div22_ok

theorem contract_process_abort_chain (cfg : SConfig) (hC : StdAllocFFIContracts cfg) (s : SState) :
    ∃ s_fin, (∀ f, 6 ≤ f → sevalFn cfg S_PROG f 6 s [] = .extDiv 31 [] s_fin) ∧
      (s_fin.calls = s.calls ++ [(31, [])]) := by
  exact process_abort_std_chain (cfg := cfg) (s := s) hC.div31_ok

theorem std_model2_alloc_chain (s : SState) (size al : Nat) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 9 ≤ f → sevalFn stdOsConfig2 S_PROG f 0 s [SVal.prod [SVal.u size, SVal.u al]] = SOutcome.ok (SVal.ptr b) s_fin) ∧
      (s_fin.calls = s.calls ++ [(7, []), (10, [SVal.u size, SVal.u al])]) :=
  contract_alloc_chain stdOsConfig2 stdOsFFI2_satisfies_contracts s size al

theorem std_model2_dealloc_chain (s : SState) (pAddr size al : Nat) :
    ∃ s_fin, (∀ f, 10 ≤ f → sevalFn stdOsConfig2 S_PROG f 1 s [SVal.ptr pAddr, SVal.prod [SVal.u size, SVal.u al]] = .ok (SVal.prod []) s_fin) ∧
      (s_fin.calls = s.calls ++ [(20, [SVal.ptr pAddr, SVal.u size, SVal.u al])]) :=
  contract_dealloc_chain stdOsConfig2 stdOsFFI2_satisfies_contracts s pAddr size al

theorem std_model2_rdl_alloc_malloc_chain (s : SState) (size al : Nat) (hal90 : al ≤ 16) (hal91 : al ≤ size) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 15 ≤ f → sevalFn stdOsConfig2 S_PROG f 3 s [SVal.u size, SVal.u al] = .ok (SVal.ptr b) s_fin) ∧
      (s_fin.calls = s.calls ++ [(25, [SVal.u size])]) :=
  contract_rdl_alloc_malloc_chain stdOsConfig2 stdOsFFI2_satisfies_contracts rfl s size al (by exact hal90) hal91

theorem std_model2_rdl_alloc_posix_memalign_chain (s : SState) (size al : Nat) (hal92 : ¬ (al ≤ 16)) :
    ∃ (b : Nat) (s_fin : SState),
      (∀ f, 19 ≤ f → sevalFn stdOsConfig2 S_PROG f 3 s [SVal.u size, SVal.u al] = .ok (SVal.ptr b) s_fin) ∧ True :=
  contract_rdl_alloc_posix_memalign_chain stdOsConfig2 stdOsFFI2_satisfies_contracts rfl s size al (by exact hal92)

theorem std_model2_rdl_dealloc_free_chain (s : SState) (pAddr size al : Nat) :
    ∃ s_fin, (∀ f, 8 ≤ f → sevalFn stdOsConfig2 S_PROG f 4 s [SVal.ptr pAddr, SVal.u size, SVal.u al] = .ok (SVal.prod []) s_fin) ∧ True :=
  contract_rdl_dealloc_free_chain stdOsConfig2 stdOsFFI2_satisfies_contracts rfl s pAddr size al

theorem std_model2_handle_alloc_error_chain (s : SState) (size al : Nat) :
    ∃ s_fin, (∀ f, 9 ≤ f → sevalFn stdOsConfig2 S_PROG f 2 s [SVal.prod [SVal.u size, SVal.u al]] = .extDiv 22 [SVal.u size, SVal.u al] s_fin) ∧
      (s_fin.calls = s.calls ++ [(22, [SVal.u size, SVal.u al])]) :=
  contract_handle_alloc_error_chain stdOsConfig2 stdOsFFI2_satisfies_contracts s size al

theorem std_model2_process_abort_chain (s : SState) :
    ∃ s_fin, (∀ f, 6 ≤ f → sevalFn stdOsConfig2 S_PROG f 6 s [] = .extDiv 31 [] s_fin) ∧
      (s_fin.calls = s.calls ++ [(31, [])]) :=
  contract_process_abort_chain stdOsConfig2 stdOsFFI2_satisfies_contracts s

theorem stdOsFFI2_alloc10_bump_word_spec (s : SState) (sz al : Nat) :
    ∃ (b : Nat) (s' : SState),
      stdOsFFI2 10 [SVal.u sz, SVal.u al] s = .cRet (SVal.ptr b) s' ∧
      s'.nextPtr = b + sz ∧
      (b, sz) ∈ s'.live ∧
      s'.allocLog = s.allocLog ++ [(b, sz)] ∧
      (∀ i, i < sz / 8 → slookup s'.mem (b + 8 * i) = some sModelZeroWord) := by
  refine ⟨alignUp s.nextPtr al, { s with
      live := (alignUp s.nextPtr al, sz) :: s.live,
      mem := sWriteWords s.mem (alignUp s.nextPtr al) (sz / 8) sModelZeroWord,
      nextPtr := alignUp s.nextPtr al + sz,
      allocLog := s.allocLog ++ [(alignUp s.nextPtr al, sz)] }, rfl, ?_, ?_, ?_, ?_⟩
  · rfl
  · simp
  · rfl
  · intro i hi
    exact slookup_sWriteWords_at _ _ _ _ i hi

theorem stdOsFFI2_free26_live_word_spec (s : SState) (pa sz : Nat) (hfind : findLiveSz s.live pa = some sz) :
    ∃ s' : SState,
      stdOsFFI2 26 [SVal.ptr pa] s = .cRet (SVal.prod []) s' ∧
      s'.freeLog = s.freeLog ++ [(pa, sz)] ∧
      (∀ q, q ∈ s'.live ↔ (q ∈ s.live ∧ q.1 ≠ pa)) ∧
      (∀ i, i < sz / 8 → slookup s'.mem (pa + 8 * i) = some sModelZeroWord) := by
  refine ⟨{ s with
      live := s.live.filter (fun q => !(q.1 == pa)),
      mem := sWriteWords s.mem pa (sz / 8) sModelZeroWord,
      freeLog := s.freeLog ++ [(pa, sz)] }, ?_, rfl, ?_, ?_⟩
  · simp [stdOsFFI2, hfind]
  · intro q
    simp [List.mem_filter, beq_iff_eq, and_comm, and_left_comm, or_imp]
  · intro i hi
    exact slookup_sWriteWords_at _ _ _ _ i hi

end StdChain
end MirAlloc
