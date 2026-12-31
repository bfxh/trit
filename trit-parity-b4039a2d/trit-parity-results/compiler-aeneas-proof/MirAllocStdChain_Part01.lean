import MirAllocHeapLemmas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
namespace StdChain
/-- Value model for the std ULLBC interpreter (`usize` scalars, bools, pointer addresses, products, fn pointers). -/
inductive SVal where
  | u (n : Nat)
  | b (x : Bool)
  | ptr (addr : Nat)
  | prod (fs : List SVal)
  | fnp (fid : Nat)
  deriving Repr

inductive SStep where
  | field (i : Nat)
  | deref
  deriving Repr

inductive SRoot where
  | loc (slot : Nat)
  | glob (g : Nat)
  deriving Repr

structure P where
  root : SRoot
  steps : List SStep
  deriving Repr

inductive SConst where
  | cU (n : Nat)
  | cB (b : Bool)
  | cUnit
  | cFn (fid : Nat)
  deriving Repr

inductive SBin where
  | sLe | sNe | sEq | sSubUB
  deriving Repr

inductive SRV where
  | sRead (p : P)
  | sConst (c : SConst)
  | sBin (b : SBin) (a c : SRV)
  | sCast (a : SRV)
  | sRef (p : P)
  | sRaw (p : P)
  | sAgg (es : List SRV)
  | sDisc (p : P)
  | sUbChecks
  deriving Repr

inductive SSt where
  | sAssign (slot : Nat) (e : SRV)
  deriving Repr

inductive STm where
  | sRet
  | sGoto (t : Nat)
  | sSwitch (e : SRV) (cases : List (Nat × Nat)) (oth : Nat)
  | sCallFn (fid : Nat) (args : List SRV) (dest : Nat) (t : Nat)
  | sCallDyn (f : SRV) (args : List SRV) (dest : Nat) (t : Nat)
  | sUbT (code : Nat)
  | sResume
  | sTermT
  deriving Repr

structure Blk where
  lbl : Nat
  stmts : List SSt
  term : STm
  deriving Repr

inductive SFnKind where
  | kBody | kExt | kPure
  deriving Repr

structure FnD where
  fid : Nat
  argCount : Nat
  kind : SFnKind
  blocks : List Blk
  extSymbol : String
  deriving Repr

structure SState where
  mem : List (Nat × SVal)
  live : List (Nat × Nat)
  nextPtr : Nat
  allocLog : List (Nat × Nat)
  freeLog : List (Nat × Nat)
  nextH : Nat
  calls : List (Nat × List SVal)
  deriving Repr

inductive SFFIRes where
  | cRet (rv : SVal) (s : SState)
  | cDiv (s : SState)

structure SConfig where
  ubChecks : Bool
  minAlign : Nat
  sizeOfUsize : Nat
  ffi : Nat → List SVal → SState → SFFIRes
  dynCall : SVal → List SVal → SState → SFFIRes

inductive SOutcome where
  | ok (v : SVal) (s : SState)
  | ub (code : Nat) (s : SState)
  | unwind (s : SState)
  | term (s : SState)
  | extDiv (symId : Nat) (args : List SVal) (s : SState)
  | outOfBudget (s : SState)
  deriving Repr

def slookup (l : List (Nat × SVal)) (k : Nat) : Option SVal :=
  match l with
  | [] => none
  | (j, v) :: rest => if j = k then some v else slookup rest k

def sset (l : List (Nat × SVal)) (k : Nat) (v : SVal) : List (Nat × SVal) := (k, v) :: l

theorem slookup_sset_self (l : List (Nat × SVal)) (k : Nat) (v : SVal) :
    slookup (sset l k v) k = some v := by
  simp [slookup, sset]

theorem slookup_sset_ne (l : List (Nat × SVal)) (k j : Nat) (v : SVal) (h : k ≠ j) :
    slookup (sset l k v) j = slookup l j := by
  simp [slookup, sset, h]

theorem slookup_sset_self_ne (l : List (Nat × SVal)) (k j : Nat) (v : SVal) (h : j ≠ k) :
    slookup (sset l k v) j = slookup l j := by
  exact slookup_sset_ne l k j v (Ne.symm h)

def locKey (h slot : Nat) : Nat := h * 256 + slot

def sgetField (v : SVal) (i : Nat) : Option SVal :=
  match v with
  | .prod fs => nthOpt fs i
  | _ => none

def sglobAddr (g : Nat) : Nat := 1000000000000 + g

def sglobConst (cfg : SConfig) (g : Nat) (s : SState) : Option SVal :=
  if g = 1 then some (.u cfg.minAlign)
  else if g = 9 then some (.u cfg.sizeOfUsize)
  else slookup s.mem (sglobAddr g)

def sreadPurePath (s : SState) (v : SVal) (path : List SStep) : Option SVal :=
  match path with
  | [] => some v
  | .field i :: rest => (sgetField v i).bind (fun nv => sreadPurePath s nv rest)
  | .deref :: rest =>
      match v with
      | .ptr a =>
          match slookup s.mem a with
          | some bv => sreadPurePath s bv rest
          | none => none
      | _ => none

def sreadPlace (cfg : SConfig) (s : SState) (h : Nat) (p : P) : Option SVal :=
  match p.root, p.steps with
  | .loc slot, [] => slookup s.mem (locKey h slot)
  | .glob g, [] => sglobConst cfg g s
  | .loc slot, _ :: _ =>
      match slookup s.mem (locKey h slot) with
      | some v => sreadPurePath s v p.steps
      | none => none
  | .glob _, _ :: _ => none

def saddrOfPlace (s : SState) (h : Nat) (p : P) : Option Nat :=
  match p.root, p.steps with
  | .loc slot, [] => some (locKey h slot)
  | .glob g, [] => some (sglobAddr g)
  | .loc slot, .deref :: rest =>
      match slookup s.mem (locKey h slot) with
      | some (.ptr a) => if rest = [] then some a else none
      | _ => none
  | _, _ => none

def sevalBin (b : SBin) (va vc : SVal) : Option SVal :=
  match b, va, vc with
  | .sLe, .u a, .u c => some (.b (decide (a ≤ c)))
  | .sNe, .u a, .u c => some (.b (decide (a ≠ c)))
  | .sEq, .u a, .u c => some (.b (decide (a = c)))
  | .sEq, .ptr a, .ptr c => some (.b (decide (a = c)))
  | .sSubUB, .u a, .u c => some (.u (a - c))
  | _, _, _ => none

def sevalConst (c : SConst) : SVal :=
  match c with
  | .cU n => .u n
  | .cB b => .b b
  | .cUnit => .prod []
  | .cFn fid => .fnp fid

def sdiscOf (v : SVal) : Option SVal :=
  match v with
  | .u n => some (.u n)
  | .b b => some (.u (if b then 1 else 0))
  | _ => none

def pureLeaf (fid : Nat) (vals : List SVal) (s : SState) : Option (SVal × SState) :=
  if fid = 11 then
    match vals with | [p] => some (p, s) | _ => none
  else if fid = 35 then
    match vals with | [a] => some (a, s) | _ => none
  else if fid = 43 then
    match vals with | [.u a, .u b] => some (.u (Nat.max a b), s) | _ => none
  else if fid = 54 then
    match vals with | [.u a] => some (.ptr a, s) | _ => none
  else if fid = 55 then
    match vals with | [p, _m] => some (p, s) | _ => none
  else if fid = 46 then
    match vals with
    | [.fnp a] => some (.b (decide (a = 0)), s)
    | [.ptr a] => some (.b (decide (a = 0)), s)
    | [.u a] => some (.b (decide (a = 0)), s)
    | _ => none
  else if fid = 45 then
    match vals with
    | [.ptr addr, _ord] =>
        match slookup s.mem addr with
        | some v => some (v, s)
        | none => none
    | _ => none
  else if fid = 104 then
    match vals with
    | [.u a, .u b] => some (.prod [.u (a + b), .b (decide (a + b ≥ 18446744073709551616))], s)
    | _ => none
  else
    none

def findSBlk (lbl : Nat) (bs : List Blk) : Option Blk :=
  match bs with
  | [] => none
  | b :: rest => if b.lbl = lbl then some b else findSBlk lbl rest

def findSFn (fid : Nat) (fs : List FnD) : Option FnD :=
  match fs with
  | [] => none
  | f :: rest => if f.fid = fid then some f else findSFn fid rest

def initSArgs (m : List (Nat × SVal)) (base : Nat) (i : Nat) (vals : List SVal) : List (Nat × SVal) :=
  match vals with
  | [] => m
  | v :: rest => sset (initSArgs m base (i + 1) rest) (base + i) v

theorem slookup_initSArgs_ge (m : List (Nat × SVal)) (base i j : Nat) (vals : List SVal)
    (hij : i ≤ j) (hj : j - i < vals.length) :
    slookup (initSArgs m base i vals) (base + j) = nthOpt vals (j - i) := by
  induction vals generalizing i j with
  | nil => simp at hj
  | cons v rest ih =>
      by_cases hji : j = i
      · subst j
        have hsub0 : i - i = 0 := by omega
        simp only [hsub0, initSArgs, sset, slookup, ↓reduceIte, nthOpt]
      · have hpos : ¬ (base + i = base + j) := by omega
        have hrest : j - (i + 1) < rest.length := by
          simp only [List.length_cons] at hj
          omega
        have hsub : j - i = (j - (i + 1)) + 1 := by omega
        rw [hsub]
        simp only [initSArgs, sset, slookup, hpos, ↓reduceIte, nthOpt]
        exact ih (i + 1) j (by omega) hrest

theorem slookup_initSArgs_lt (m : List (Nat × SVal)) (base i j : Nat) (vals : List SVal)
    (hji : j < i) :
    slookup (initSArgs m base i vals) (base + j) = slookup m (base + j) := by
  induction vals generalizing i with
  | nil => rfl
  | cons v rest ih =>
      have hne : ¬ (base + i = base + j) := by omega
      simp only [initSArgs, sset, slookup, hne, ↓reduceIte]
      exact ih (i + 1) (by omega)

def switchTargetS (tag : Nat) (cases : List (Nat × Nat)) (oth : Nat) : Nat :=
  match cases with
  | [] => oth
  | (c, b) :: rest => if c = tag then b else switchTargetS tag rest oth

def switchTagS (v : SVal) : Option Nat :=
  match v with
  | .u n => some n
  | .b b => some (if b then 1 else 0)
  | _ => none

mutual
def sevalRV (cfg : SConfig) (s : SState) (h : Nat) (e : SRV) : Option SVal :=
  match e with
  | .sRead p => sreadPlace cfg s h p
  | .sConst c => some (sevalConst c)
  | .sBin b a c =>
      match sevalRV cfg s h a, sevalRV cfg s h c with
      | some va, some vc => sevalBin b va vc
      | _, _ => none
  | .sCast a => sevalRV cfg s h a
  | .sRef p =>
      match saddrOfPlace s h p with
      | some addr => some (.ptr addr)
      | none => none
  | .sRaw p =>
      match saddrOfPlace s h p with
      | some addr => some (.ptr addr)
      | none => none
  | .sAgg es =>
      match sevalRVList cfg s h es with
      | some vs => some (.prod vs)
      | none => none
  | .sDisc p =>
      match sreadPlace cfg s h p with
      | some v => sdiscOf v
      | none => none
  | .sUbChecks => some (.b cfg.ubChecks)
termination_by sizeOf e

def sevalRVList (cfg : SConfig) (s : SState) (h : Nat) (es : List SRV) : Option (List SVal) :=
  match es with
  | [] => some []
  | e :: rest =>
      match sevalRV cfg s h e, sevalRVList cfg s h rest with
      | some v, some vs => some (v :: vs)
      | _, _ => none
termination_by sizeOf es
end

def sevalStmts (cfg : SConfig) (h : Nat) (stmts : List SSt) (s : SState) : Option SState :=
  match stmts with
  | [] => some s
  | st :: rest =>
      match st with
      | .sAssign slot e =>
          match sevalRV cfg s h e with
          | some v => sevalStmts cfg h rest { s with mem := sset s.mem (locKey h slot) v }
          | none => none

def fnpTag (v : SVal) : Nat :=
  match v with
  | .fnp fid => fid
  | _ => 0

def sevalBlocks (cfg : SConfig) (prog : List FnD) (fuel : Nat) (fn : FnD) (h : Nat) (cur : Nat) (s : SState) : SOutcome :=
  match fuel with
  | 0 => .outOfBudget s
  | k + 1 =>
      match findSBlk cur fn.blocks with
      | none => .ub 900003 s
      | some blk =>
          match sevalStmts cfg h blk.stmts s with
          | none => .ub 900003 s
          | some s1 =>
              match blk.term with
              | .sRet =>
                  match slookup s1.mem (locKey h 0) with
                  | some v => .ok v s1
                  | none => .ub 900003 s1
              | .sGoto t => sevalBlocks cfg prog k fn h t s1
              | .sSwitch e cases oth =>
                  match sevalRV cfg s1 h e with
                  | some v =>
                      match switchTagS v with
                      | some tg => sevalBlocks cfg prog k fn h (switchTargetS tg cases oth) s1
                      | none => .ub 900003 s1
                  | none => .ub 900003 s1
              | .sCallFn fid args dest t =>
                  match sevalRVList cfg s1 h args with
                  | none => .ub 900003 s1
                  | some vals =>
                      match findSFn fid prog with
                      | none => .ub 900003 s1
                      | some cfn =>
                          match cfn.kind with
                          | .kExt =>
                              let s1log := { s1 with calls := s1.calls ++ [(fid, vals)] }
                              match cfg.ffi fid vals s1log with
                              | .cRet rv s2 =>
                                  let s2f := { s2 with calls := s1log.calls, mem := sset s2.mem (locKey h dest) rv }
                                  sevalBlocks cfg prog k fn h t s2f
                              | .cDiv s2 =>
                                  .extDiv fid vals { s2 with calls := s1log.calls }
                          | .kBody =>
                              let h2 := s1.nextH
                              let s1a := { s1 with nextH := s1.nextH + 1 }
                              let cloc_mem := initSArgs s1a.mem (locKey h2 0) 1 vals
                              let s1c := { s1a with mem := cloc_mem }
                              match sevalBlocks cfg prog k cfn h2 0 s1c with
                              | .ok rv s2 =>
                                  let s2f := { s2 with mem := sset s2.mem (locKey h dest) rv }
                                  sevalBlocks cfg prog k fn h t s2f
                              | .ub c s2 => .ub c s2
                              | .unwind s2 => .unwind s2
                              | .term s2 => .term s2
                              | .extDiv sym args2 s2 => .extDiv sym args2 s2
                              | .outOfBudget s2 => .outOfBudget s2
                          | .kPure =>
                              match pureLeaf fid vals s1 with
                              | some (rv, s2) =>
                                  let s2f := { s2 with mem := sset s2.mem (locKey h dest) rv }
                                  sevalBlocks cfg prog k fn h t s2f
                              | none => .ub 900003 s1
              | .sCallDyn f args dest t =>
                  match sevalRV cfg s1 h f, sevalRVList cfg s1 h args with
                  | some fv, some vals =>
                      let s1log := { s1 with calls := s1.calls ++ [(fnpTag fv, vals)] }
                      match cfg.dynCall fv vals s1log with
                      | .cRet rv s2 =>
                          let s2f := { s2 with calls := s1log.calls, mem := sset s2.mem (locKey h dest) rv }
                          sevalBlocks cfg prog k fn h t s2f
                      | .cDiv s2 =>
                          .extDiv (fnpTag fv) vals { s2 with calls := s1log.calls }
                  | _, _ => .ub 900003 s1
              | .sUbT code => .ub code s1
              | .sResume => .unwind s1
              | .sTermT => .term s1

def sevalFn (cfg : SConfig) (prog : List FnD) (fuel : Nat) (fid : Nat) (s : SState) (args : List SVal) : SOutcome :=
  match findSFn fid prog with
  | none => .ub 900003 s
  | some fn =>
      let h0 := s.nextH
      let s1 := { s with nextH := s.nextH + 1 }
      let m1 := initSArgs s1.mem (locKey h0 0) 1 args
      sevalBlocks cfg prog fuel fn h0 0 { s1 with mem := m1 }

def SFN_0 : FnD := (FnD.mk 0 1 SFnKind.kBody [(Blk.mk 0 [] (STm.sCallFn 7 [] 2 1)), (Blk.mk 1 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 2)), (Blk.mk 2 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 9 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 3)), (Blk.mk 3 [] (STm.sCallFn 10 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 4)), (Blk.mk 4 [] STm.sRet), (Blk.mk 5 [] (STm.sUbT 900003)), (Blk.mk 6 [] STm.sResume), (Blk.mk 7 [] STm.sResume), (Blk.mk 8 [] (STm.sUbT 900003))] "")

def SFN_1 : FnD := (FnD.mk 1 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 11 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1)), (Blk.mk 1 [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 12 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 2)), (Blk.mk 2 [] STm.sRet), (Blk.mk 3 [] STm.sResume), (Blk.mk 4 [] STm.sResume)] "")

def SFN_2 : FnD := (FnD.mk 2 1 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 2 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 3) []))]))] (STm.sCallFn 13 [(SRV.sRead (P.mk (SRoot.loc 2) [(SStep.field 0)]))] 0 1)), (Blk.mk 1 [] (STm.sUbT 900003)), (Blk.mk 2 [] STm.sResume)] "")

def SFN_3 : FnD := (FnD.mk 3 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 3 1)), (Blk.mk 1 [(SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 16 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 0 2)), (Blk.mk 2 [] STm.sRet), (Blk.mk 3 [] STm.sTermT), (Blk.mk 4 [] STm.sTermT)] "")

def SFN_4 : FnD := (FnD.mk 4 3 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 4 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 3) [])))] (STm.sCallFn 15 [(SRV.sRead (P.mk (SRoot.loc 6) [])), (SRV.sRead (P.mk (SRoot.loc 7) []))] 5 1)), (Blk.mk 1 [] (STm.sCallFn 17 [(SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 0 2)), (Blk.mk 2 [] STm.sRet), (Blk.mk 3 [] STm.sTermT), (Blk.mk 4 [] STm.sTermT)] "")

def SFN_6 : FnD := (FnD.mk 6 0 SFnKind.kBody [(Blk.mk 0 [] (STm.sCallFn 19 [] 0 1)), (Blk.mk 1 [] (STm.sUbT 900003)), (Blk.mk 2 [] STm.sResume)] "")

def SFN_7 : FnD := (FnD.mk 7 0 SFnKind.kExt [] "__rust_no_alloc_shim_is_unstable_v2")

def SFN_8 : FnD := (FnD.mk 8 1 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 0)])))] STm.sRet)] "")

def SFN_9 : FnD := (FnD.mk 9 1 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 0 (SRV.sRead (P.mk (SRoot.loc 1) [SStep.deref, (SStep.field 1)])))] STm.sRet)] "")

def SFN_10 : FnD := (FnD.mk 10 2 SFnKind.kExt [] "__rust_alloc")

def SFN_11 : FnD := (FnD.mk 11 1 SFnKind.kPure [] "")

def SFN_12 : FnD := (FnD.mk 12 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 5 (SRV.sRef (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 5) []))] 4 1)), (Blk.mk 1 [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 9 [(SRV.sRead (P.mk (SRoot.loc 7) []))] 6 2)), (Blk.mk 2 [] (STm.sCallFn 20 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 4) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 0 3)), (Blk.mk 3 [] STm.sRet), (Blk.mk 4 [] (STm.sUbT 900003)), (Blk.mk 5 [] STm.sResume), (Blk.mk 6 [] STm.sResume)] "")

def SFN_13 : FnD := (FnD.mk 13 1 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1)), (Blk.mk 1 [(SSt.sAssign 6 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 6) []))] 5 2)), (Blk.mk 2 [] (STm.sCallFn 22 [(SRV.sRead (P.mk (SRoot.loc 3) [])), (SRV.sRead (P.mk (SRoot.loc 5) []))] 2 3)), (Blk.mk 3 [] (STm.sUbT 900003)), (Blk.mk 4 [] STm.sResume), (Blk.mk 5 [] STm.sResume), (Blk.mk 6 [] STm.sResume)] "")

def SFN_15 : FnD := (FnD.mk 15 2 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 10 SRV.sUbChecks), (SSt.sAssign 3 (SRV.sRead (P.mk (SRoot.loc 10) [])))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 3) [])) [(0, 4)] 1)), (Blk.mk 1 [(SSt.sAssign 5 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 6 (SRV.sRead (P.mk (SRoot.loc 2) [])))] (STm.sCallFn 23 [(SRV.sRead (P.mk (SRoot.loc 5) [])), (SRV.sRead (P.mk (SRoot.loc 6) []))] 4 2)), (Blk.mk 2 [] (STm.sGoto 4)), (Blk.mk 3 [] (STm.sUbT 900003)), (Blk.mk 4 [(SSt.sAssign 7 (SRV.sRead (P.mk (SRoot.loc 1) []))), (SSt.sAssign 9 (SRV.sRead (P.mk (SRoot.loc 2) []))), (SSt.sAssign 8 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 9) [])))), (SSt.sAssign 0 (SRV.sAgg [(SRV.sRead (P.mk (SRoot.loc 7) [])), (SRV.sRead (P.mk (SRoot.loc 8) []))]))] STm.sRet)] "")

def SFN_16 : FnD := (FnD.mk 16 1 SFnKind.kBody [(Blk.mk 0 [(SSt.sAssign 4 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 4) []))] 3 1)), (Blk.mk 1 [(SSt.sAssign 2 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 3) [])) (SRV.sRead (P.mk (SRoot.glob 1) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 2) [])) [(0, 13)] 2)), (Blk.mk 2 [(SSt.sAssign 7 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 21 [(SRV.sRead (P.mk (SRoot.loc 7) []))] 6 3)), (Blk.mk 3 [(SSt.sAssign 9 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 9) []))] 8 4)), (Blk.mk 4 [(SSt.sAssign 5 (SRV.sBin SBin.sLe (SRV.sRead (P.mk (SRoot.loc 6) [])) (SRV.sRead (P.mk (SRoot.loc 8) []))))] (STm.sSwitch (SRV.sRead (P.mk (SRoot.loc 5) [])) [(0, 10)] 5)), (Blk.mk 5 [(SSt.sAssign 12 (SRV.sRef (P.mk (SRoot.loc 1) [])))] (STm.sCallFn 8 [(SRV.sRead (P.mk (SRoot.loc 12) []))] 11 6)), (Blk.mk 6 [] (STm.sCallFn 25 [(SRV.sRead (P.mk (SRoot.loc 11) []))] 10 7)), (Blk.mk 7 [(SSt.sAssign 0 (SRV.sCast (SRV.sRead (P.mk (SRoot.loc 10) []))))] (STm.sGoto 16)), (Blk.mk 8 [] (STm.sUbT 900003)), (Blk.mk 9 [] STm.sResume), (Blk.mk 10 [] (STm.sGoto 14)), (Blk.mk 11 [] STm.sResume), (Blk.mk 12 [] STm.sResume), (Blk.mk 13 [] (STm.sGoto 14)), (Blk.mk 14 [(SSt.sAssign 14 (SRV.sRef (P.mk (SRoot.loc 1) []))), (SSt.sAssign 13 (SRV.sRef (P.mk (SRoot.loc 14) [SStep.deref])))] (STm.sCallFn 24 [(SRV.sRead (P.mk (SRoot.loc 13) []))] 0 15)), (Blk.mk 15 [] (STm.sGoto 16)), (Blk.mk 16 [] STm.sRet), (Blk.mk 17 [] STm.sResume), (Blk.mk 18 [] STm.sResume)] "")

end StdChain
end MirAlloc
