import MirAllocStdChain

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain

theorem sevalStmts_nil (cfg : SConfig) (h : Nat) (s : SState) :
    sevalStmts cfg h [] s = some s := by
  rfl

theorem sevalStmts_cons_assign (cfg : SConfig) (h : Nat) (slot : Nat) (e : SRV) (rest : List SSt)
    (s : SState) (v : SVal)
    (he : sevalRV cfg s h e = some v) :
    sevalStmts cfg h (SSt.sAssign slot e :: rest) s =
      sevalStmts cfg h rest { s with mem := sset s.mem (locKey h slot) v } := by
  simp only [sevalStmts, he]

theorem schain_goto_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (h : Nat) (s : SState) (cur : Nat)
    (s1 : SState) (blk : Blk) (t : Nat) (r : SOutcome) (K : Nat)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sGoto t)
    (hnext : ∀ f, K ≤ f → sevalBlocks cfg prog f fn h t s1 = r) :
    ∀ f, (K + 1) ≤ f → sevalBlocks cfg prog f fn h cur s = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm]
  exact hnext m (by omega)

theorem schain_switch_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (h : Nat) (s : SState) (cur : Nat)
    (s1 : SState) (blk : Blk) (e : SRV) (cases : List (Nat × Nat)) (oth : Nat)
    (v1 : SVal) (tg target : Nat) (r : SOutcome) (K : Nat)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sSwitch e cases oth)
    (he : sevalRV cfg s1 h e = some v1)
    (htg : switchTagS v1 = some tg)
    (htarget : switchTargetS tg cases oth = target)
    (hnext : ∀ f, K ≤ f → sevalBlocks cfg prog f fn h target s1 = r) :
    ∀ f, (K + 1) ≤ f → sevalBlocks cfg prog f fn h cur s = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, he, htg, htarget]
  exact hnext m (by omega)

theorem schain_ret_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (h : Nat) (s : SState) (cur : Nat)
    (s1 : SState) (blk : Blk) (v : SVal)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sRet)
    (hl0 : slookup s1.mem (locKey h 0) = some v) :
    ∀ f, 1 ≤ f → sevalBlocks cfg prog f fn h cur s = .ok v s1 := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, hl0]

theorem schain_call_pure_ok_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (cfn : FnD) (h : Nat)
    (s : SState) (cur : Nat) (s1 : SState) (blk : Blk)
    (fid : Nat) (args : List SRV) (vals : List SVal)
    (dest t : Nat) (rv : SVal) (s2 : SState) (r : SOutcome) (K : Nat)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sCallFn fid args dest t)
    (hargs : sevalRVList cfg s1 h args = some vals)
    (hfn : findSFn fid prog = some cfn)
    (hck : cfn.kind = .kPure)
    (hleaf : pureLeaf fid vals s1 = some (rv, s2))
    (hnext : ∀ f, K ≤ f → sevalBlocks cfg prog f fn h t { s2 with mem := sset s2.mem (locKey h dest) rv } = r) :
    ∀ f, (K + 1) ≤ f → sevalBlocks cfg prog f fn h cur s = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  have hmK : K ≤ m := by omega
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, hargs, hfn, hck, hleaf]
  all_goals exact hnext m hmK

theorem schain_call_fn_ok_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (cfn : FnD) (h : Nat)
    (s : SState) (cur : Nat) (s1 : SState) (blk : Blk)
    (fid : Nat) (args : List SRV) (vals : List SVal)
    (dest t : Nat) (rv : SVal) (s2 : SState) (r : SOutcome) (K : Nat)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sCallFn fid args dest t)
    (hargs : sevalRVList cfg s1 h args = some vals)
    (hfn : findSFn fid prog = some cfn)
    (hck : cfn.kind = .kBody)
    (hcall : ∀ f, K ≤ f → sevalBlocks cfg prog f cfn s1.nextH 0
      { s1 with nextH := s1.nextH + 1, mem := initSArgs s1.mem (locKey s1.nextH 0) 1 vals } = .ok rv s2)
    (hnext : ∀ f, K ≤ f → sevalBlocks cfg prog f fn h t
      { s2 with mem := sset s2.mem (locKey h dest) rv } = r) :
    ∀ f, (K + 1) ≤ f → sevalBlocks cfg prog f fn h cur s = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  have hmK : K ≤ m := by omega
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, hargs, hfn, hck, hcall m hmK]
  all_goals exact hnext m hmK

theorem schain_call_ext_ret_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (cfn : FnD) (h : Nat)
    (s : SState) (cur : Nat) (s1 : SState) (blk : Blk)
    (fid : Nat) (args : List SRV) (vals : List SVal)
    (dest t : Nat) (rv : SVal) (s2 : SState) (r : SOutcome) (K : Nat)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sCallFn fid args dest t)
    (hargs : sevalRVList cfg s1 h args = some vals)
    (hfn : findSFn fid prog = some cfn)
    (hck : cfn.kind = .kExt)
    (henf : cfg.ffi fid vals { s1 with calls := s1.calls ++ [(fid, vals)] } = .cRet rv s2)
    (hnext : ∀ f, K ≤ f → sevalBlocks cfg prog f fn h t
      { s2 with calls := s1.calls ++ [(fid, vals)], mem := sset s2.mem (locKey h dest) rv } = r) :
    ∀ f, (K + 1) ≤ f → sevalBlocks cfg prog f fn h cur s = r := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  have hmK : K ≤ m := by omega
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, hargs, hfn, hck, henf]
  all_goals exact hnext m hmK

theorem schain_call_ext_div_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (cfn : FnD) (h : Nat)
    (s : SState) (cur : Nat) (s1 : SState) (blk : Blk)
    (fid : Nat) (args : List SRV) (vals : List SVal)
    (dest t : Nat) (sD : SState)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sCallFn fid args dest t)
    (hargs : sevalRVList cfg s1 h args = some vals)
    (hfn : findSFn fid prog = some cfn)
    (hck : cfn.kind = .kExt)
    (henf : cfg.ffi fid vals { s1 with calls := s1.calls ++ [(fid, vals)] } = .cDiv sD) :
    ∀ f, 1 ≤ f → sevalBlocks cfg prog f fn h cur s = .extDiv fid vals { sD with calls := s1.calls ++ [(fid, vals)] } := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, hargs, hfn, hck, henf]

theorem schain_call_dyn_ret_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (h : Nat)
    (s : SState) (cur : Nat) (s1 : SState) (blk : Blk)
    (f : SRV) (args : List SRV) (fv : SVal) (vals : List SVal)
    (dest t : Nat) (rv : SVal) (s2 : SState) (r : SOutcome) (K : Nat)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sCallDyn f args dest t)
    (hef : sevalRV cfg s1 h f = some fv)
    (hargs : sevalRVList cfg s1 h args = some vals)
    (henf : cfg.dynCall fv vals { s1 with calls := s1.calls ++ [(fnpTag fv, vals)] } = .cRet rv s2)
    (hnext : ∀ f', K ≤ f' → sevalBlocks cfg prog f' fn h t
      { s2 with calls := s1.calls ++ [(fnpTag fv, vals)], mem := sset s2.mem (locKey h dest) rv } = r) :
    ∀ f', (K + 1) ≤ f' → sevalBlocks cfg prog f' fn h cur s = r := by
  intro f' hf'
  obtain ⟨m, rfl⟩ : ∃ m, f' = m + 1 := ⟨f' - 1, by omega⟩
  have hmK : K ≤ m := by omega
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, hef, hargs, henf]
  all_goals exact hnext m hmK

theorem pureLeaf_11 (p : SVal) (s : SState) : pureLeaf 11 [p] s = some (p, s) := by rfl
theorem pureLeaf_35 (a : SVal) (s : SState) : pureLeaf 35 [a] s = some (a, s) := by rfl
theorem pureLeaf_43 (a b : Nat) (s : SState) : pureLeaf 43 [.u a, .u b] s = some (.u (Nat.max a b), s) := by rfl
theorem pureLeaf_54 (a : Nat) (s : SState) : pureLeaf 54 [.u a] s = some (.ptr a, s) := by rfl
theorem pureLeaf_55 (p m : SVal) (s : SState) : pureLeaf 55 [p, m] s = some (p, s) := by rfl
theorem pureLeaf_46_fnp (a : Nat) (s : SState) : pureLeaf 46 [.fnp a] s = some (.b (decide (a = 0)), s) := by rfl

theorem pureLeaf_45 (addr : Nat) (ord v : SVal) (s : SState)
    (h : slookup s.mem addr = some v) :
    pureLeaf 45 [.ptr addr, ord] s = some (v, s) := by
  simp [pureLeaf, h]

theorem pureLeaf_104 (a b : Nat) (s : SState) :
    pureLeaf 104 [.u a, .u b] s = some (.prod [.u (a + b), .b (decide (a + b ≥ 18446744073709551616))], s) := by
  rfl

theorem schain_call_fn_ext_div_u (cfg : SConfig) (prog : List FnD) (fn : FnD) (cfn : FnD) (h : Nat)
    (s : SState) (cur : Nat) (s1 : SState) (blk : Blk)
    (fid : Nat) (args : List SRV) (vals : List SVal)
    (dest t : Nat) (sym : Nat) (args2 : List SVal) (sD : SState) (K : Nat)
    (hblk : findSBlk cur fn.blocks = some blk)
    (hstm : sevalStmts cfg h blk.stmts s = some s1)
    (hterm : blk.term = .sCallFn fid args dest t)
    (hargs : sevalRVList cfg s1 h args = some vals)
    (hfn : findSFn fid prog = some cfn)
    (hck : cfn.kind = .kBody)
    (hcall : ∀ f, K ≤ f → sevalBlocks cfg prog f cfn s1.nextH 0
      { s1 with nextH := s1.nextH + 1, mem := initSArgs s1.mem (locKey s1.nextH 0) 1 vals } = .extDiv sym args2 sD) :
    ∀ f, (K + 1) ≤ f → sevalBlocks cfg prog f fn h cur s = .extDiv sym args2 sD := by
  intro f hf
  obtain ⟨m, rfl⟩ : ∃ m, f = m + 1 := ⟨f - 1, by omega⟩
  have hmK : K ≤ m := by omega
  rw [sevalBlocks]
  simp only [hblk, hstm, hterm, hargs, hfn, hck, hcall m hmK]

theorem sevalFn_eq_of_blocks (cfg : SConfig) (prog : List FnD) (fn : FnD) (fid : Nat) (fuel : Nat)
    (s : SState) (args : List SVal) (r : SOutcome)
    (hfn : findSFn fid prog = some fn)
    (hblk : sevalBlocks cfg prog fuel fn s.nextH 0
      { s with nextH := s.nextH + 1, mem := initSArgs s.mem (locKey s.nextH 0) 1 args } = r) :
    sevalFn cfg prog fuel fid s args = r := by
  simp only [sevalFn, hfn]
  exact hblk

end StdChain
end MirAlloc
