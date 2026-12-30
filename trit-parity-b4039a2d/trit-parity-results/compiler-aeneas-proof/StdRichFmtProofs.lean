import Aeneas

open Aeneas Aeneas.Std Result ControlFlow Error
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 1000000
set_option maxRecDepth 4096

namespace StdRichFmtProof

-- Model definitions below are copied verbatim (byte-identical `def`/`theorem` text) from concrete
-- models used in the real `trit_core` refinement proofs.

def optionAsRef {T : Type _} (o : Option T) : Result (Option T) :=
  ok o

def optionMapOr {T : Type _} {U : Type _} {F : Type _}
    (inst : core.ops.function.FnOnce F T U) (o : Option T) (d : U) (f : F) : Result U :=
  match o with
  | none => ok d
  | some x => inst.call_once f x

def optionIsNoneOr {T : Type _} {F : Type _}
    (inst : core.ops.function.FnOnce F T Bool) (o : Option T) (f : F) : Result Bool :=
  match o with
  | none => ok true
  | some x => inst.call_once f x

def resultUnwrapOrElse {T : Type _} {E : Type _} {F : Type _}
    (inst : core.ops.function.FnOnce F E T) (r : core.result.Result T E) (f : F) :
    Result T :=
  match r with
  | .Ok v => ok v
  | .Err e => inst.call_once f e

def optionGetOrInsertWith {T : Type _} {F : Type _}
    (inst : core.ops.function.FnOnce F Unit T)
    (opt : Option T) (f : F) : Result (T × (T → Option T)) :=
  match opt with
  | some x => ok (x, fun x' => some x')
  | none => do
      let x ← inst.call_once f ()
      ok (x, fun x' => some x')

def sliceIterAllAux {T : Type _} {F : Type _}
    (inst : core.ops.function.FnMut F T Bool) :
    List T → F → Result Bool
  | [], _ => ok true
  | x :: xs, f => do
      let (b, f') ← inst.call_mut f x
      if b then sliceIterAllAux inst xs f' else ok false

def sliceIterAllModel {T : Type _} {F : Type _}
    (inst : core.ops.function.FnMut F T Bool)
    (it : core.slice.iter.Iter T) (f : F) : Result (Bool × core.slice.iter.Iter T) := do
  let b ← sliceIterAllAux inst (it.slice.val.drop it.i) f
  ok (b, it)

def vecTruncate {T : Type _} (_A : Type _) (v : alloc.vec.Vec T) (n : Std.Usize) :
    Result (alloc.vec.Vec T) :=
  ok (alloc.vec.Vec.from (v.val.take n.val) (by
    have h := v.property
    have ht := List.length_take (i := n.val) (l := v.val)
    omega))

def sliceLastMut {T : Type _} (s : Slice T) :
    Result ((Option T) × (Option T → Slice T)) :=
  match h : s.val with
  | [] => ok (none, fun _ => s)
  | x :: xs =>
    let l := x :: xs
    let last : T := l.getLast (by simp)
    let back : Option T → Slice T := fun opt =>
      match opt with
      | none => s
      | some y =>
        Slice.from (l.set (l.length - 1) y) (by
          have hs : l.length = s.val.length := by
            dsimp only [l]
            rw [← h]
          have hlen : (l.set (l.length - 1) y).length = l.length := List.length_set
          have hb := s.property
          omega)
    ok (some last, back)

def popcount64 (x : Std.U64) : Nat :=
  (List.range 64).countP (fun i => x.bv.getLsbD i)

theorem popcount64_le (x : Std.U64) : popcount64 x ≤ 64 := by
  unfold popcount64
  calc (List.range 64).countP (fun i => x.bv.getLsbD i)
      ≤ (List.range 64).length := List.countP_le_length
    _ = 64 := List.length_range

def pureFnOnce {T U : Type _} (g : T → U) : core.ops.function.FnOnce Unit T U :=
  { call_once := fun _ x => ok (g x) }

def pureFnMutBool {T : Type _} (p : T → Bool) : core.ops.function.FnMut Unit T Bool :=
  { FnOnceInst := { call_once := fun _ x => ok (p x) }, call_mut := fun _ x => ok (p x, ()) }

def failFnOnce {T U F : Type _} : core.ops.function.FnOnce F T U :=
  { call_once := fun _ _ => fail .panic }

theorem optionAsRef_eq {T : Type _} (o : Option T) : optionAsRef o = ok o := rfl

theorem optionAsRef_bind_id {T U : Type _} (o : Option T) (f : Option T → Result U) :
    (do let o1 ← optionAsRef o; f o1) = f o := by
  simp [optionAsRef, Std.bind_ok]

theorem optionMapOr_pure_call {T U F : Type _} (inst : core.ops.function.FnOnce F T U)
    (f : F) (g : T → U) (hcall : ∀ x, inst.call_once f x = ok (g x)) (o : Option T) (d : U) :
    optionMapOr inst o d f = ok (match o with | none => d | some x => g x) := by
  unfold optionMapOr
  cases o with
  | none => rfl
  | some x => exact hcall x

theorem optionMapOr_pureFnOnce {T U : Type _} (g : T → U) (o : Option T) (d : U) :
    optionMapOr (pureFnOnce g) o d () = ok (match o with | none => d | some x => g x) :=
  optionMapOr_pure_call (pureFnOnce g) () g (fun x => rfl) o d

theorem optionIsNoneOr_pure_call {T F : Type _} (inst : core.ops.function.FnOnce F T Bool)
    (f : F) (g : T → Bool) (hcall : ∀ x, inst.call_once f x = ok (g x)) (o : Option T) :
    optionIsNoneOr inst o f = ok (match o with | none => true | some x => g x) := by
  unfold optionIsNoneOr
  cases o with
  | none => rfl
  | some x => exact hcall x

theorem optionIsNoneOr_pureFnOnce {T : Type _} (g : T → Bool) (o : Option T) :
    optionIsNoneOr (pureFnOnce g) o () = ok (match o with | none => true | some x => g x) :=
  optionIsNoneOr_pure_call (pureFnOnce g) () g (fun x => rfl) o

theorem is_none_or_eq_map_or_true {T : Type _} (g : T → Bool) (o : Option T) :
    optionIsNoneOr (pureFnOnce g) o () = optionMapOr (pureFnOnce g) o true () := by
  rw [optionIsNoneOr_pureFnOnce, optionMapOr_pureFnOnce]

theorem optionGetOrInsertWith_some_no_call {T F : Type _} (inst : core.ops.function.FnOnce F Unit T)
    (x : T) (f : F) :
    optionGetOrInsertWith inst (some x) f = ok (x, fun x' => some x') := rfl

theorem optionGetOrInsertWith_some_panicking_closure {T : Type _} (x : T) (f : Unit) :
    optionGetOrInsertWith (failFnOnce : core.ops.function.FnOnce Unit Unit T) (some x) () =
      ok (x, fun x' => some x') := rfl

theorem optionGetOrInsertWith_none_runs_closure {T F : Type _} (inst : core.ops.function.FnOnce F Unit T)
    (f : F) :
    optionGetOrInsertWith inst (none : Option T) f =
      (do let x ← inst.call_once f (); ok (x, fun x' => some x')) := rfl

theorem resultUnwrapOrElse_ok_no_call {T E F : Type _} (inst : core.ops.function.FnOnce F E T)
    (v : T) (f : F) :
    resultUnwrapOrElse inst (core.result.Result.Ok v) f = ok v := rfl

theorem resultUnwrapOrElse_ok_panicking_closure {T E : Type _} (v : T) :
    resultUnwrapOrElse (failFnOnce : core.ops.function.FnOnce Unit E T) (core.result.Result.Ok v) () =
      ok v := rfl

theorem resultUnwrapOrElse_err_pure_call {T E F : Type _} (inst : core.ops.function.FnOnce F E T)
    (f : F) (g : E → T) (hcall : ∀ e, inst.call_once f e = ok (g e)) (e : E) :
    resultUnwrapOrElse inst (core.result.Result.Err e) f = ok (g e) := by
  unfold resultUnwrapOrElse
  exact hcall e

theorem sliceIterAllAux_pure_state {T F : Type _}
    (inst : core.ops.function.FnMut F T Bool) (p : T → Bool) (f : F)
    (hcall : ∀ x, inst.call_mut f x = ok (p x, f)) (l : List T) :
    sliceIterAllAux inst l f = ok (l.all p) := by
  induction l generalizing f with
  | nil => rfl
  | cons x xs ih =>
      unfold sliceIterAllAux
      rw [hcall x]
      simp only [Std.bind_ok]
      by_cases hb : p x = true
      · simp [hb, ih f hcall]
      · simp [hb]

theorem sliceIterAllModel_pure_state {T F : Type _}
    (inst : core.ops.function.FnMut F T Bool) (p : T → Bool) (f : F)
    (hcall : ∀ x, inst.call_mut f x = ok (p x, f)) (it : core.slice.iter.Iter T) :
    sliceIterAllModel inst it f = ok ((it.slice.val.drop it.i).all p, it) := by
  unfold sliceIterAllModel
  rw [sliceIterAllAux_pure_state inst p f hcall]
  simp only [Std.bind_ok]

theorem sliceIterAllModel_pureFnMut {T : Type _} (p : T → Bool) (it : core.slice.iter.Iter T) :
    sliceIterAllModel (pureFnMutBool p) it () = ok ((it.slice.val.drop it.i).all p, it) :=
  sliceIterAllModel_pure_state (pureFnMutBool p) p () (fun x => rfl) it

theorem vecTruncate_spec {T : Type _} (v : alloc.vec.Vec T) (n : Std.Usize) :
    ∃ v1 : alloc.vec.Vec T, vecTruncate T v n = ok v1 ∧
      v1.val = v.val.take n.val ∧ v1.val.length = min n.val v.val.length := by
  refine ⟨_, rfl, ?_, ?_⟩
  · simp [alloc.vec.Vec.from_val]
  · rw [alloc.vec.Vec.from_val]
    exact List.length_take

theorem vecTruncate_no_grow_val {T : Type _} (v : alloc.vec.Vec T) (n : Std.Usize)
    (h : v.val.length ≤ n.val) :
    ∃ v1 : alloc.vec.Vec T, vecTruncate T v n = ok v1 ∧ v1.val = v.val := by
  refine ⟨_, rfl, ?_⟩
  rw [alloc.vec.Vec.from_val]
  exact List.take_of_length_le h

theorem sliceLastMut_contract (s : Slice T) :
    ∃ r : Option T × (Option T → Slice T),
      sliceLastMut s = ok r ∧
      r.1 = s.val.getLast? ∧
      (r.2 none).val = s.val ∧
      (∀ y, (r.2 (some y)).val = s.val.set (s.val.length - 1) y) ∧
      (∀ u, (r.2 u).val.length = s.val.length) := by
  unfold sliceLastMut
  split
  · next hnil =>
      refine ⟨_, rfl, ?_, ?_, ?_, ?_⟩
      · simp [hnil]
      · rfl
      · intro y; simp [hnil]
      · intro u; rfl
  · next x xs hcons =>
      dsimp only
      refine ⟨_, rfl, ?_, ?_, ?_, ?_⟩
      · conv_rhs => rw [hcons]
        exact (List.getLast?_eq_some_getLast (by simp)).symm
      · rfl
      · intro y
        simp only [Slice.from_val]
        conv_rhs => rw [hcons]
      · intro u
        cases u with
        | none => rfl
        | some y =>
            dsimp only
            rw [Slice.from_val, List.length_set, ← hcons]

def listGet? {α : Type _} (l : List α) (j : Nat) : Option α :=
  match l, j with
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, j + 1 => listGet? xs j

theorem listGet?_set_spec {α : Type _} (l : List α) (i : Nat) (x : α) (j : Nat)
    (hi : i < l.length) :
    listGet? (l.set i x) j = (if i = j then some x else listGet? l j) := by
  induction l generalizing i j with
  | nil => simp at hi
  | cons a l ih =>
      cases i with
      | zero =>
          cases j with
          | zero => simp [List.set, listGet?]
          | succ j => simp [List.set, listGet?]
      | succ i =>
          cases j with
          | zero => simp [List.set, listGet?]
          | succ j =>
              simp only [List.set, listGet?, Nat.succ.injEq]
              rw [ih i j (by simp at hi; omega)]

theorem sliceLastMut_write_last_elem (s : Slice T) (y : T) (hne : s.val ≠ []) :
    ∃ r : Option T × (Option T → Slice T),
      sliceLastMut s = ok r ∧
      listGet? (r.2 (some y)).val (s.val.length - 1) = some y := by
  obtain ⟨r, hr, _, _, hback, _⟩ := sliceLastMut_contract s
  refine ⟨r, hr, ?_⟩
  have hi : s.val.length - 1 < s.val.length := by
    cases hs : s.val with
    | nil => exact (hne hs).elim
    | cons a l => simp only [List.length_cons]; omega
  rw [hback y, listGet?_set_spec s.val _ y _ hi]
  simp

theorem sliceLastMut_write_other_elem_unchanged (s : Slice T) (y : T) (j : Nat)
    (hs_ne : s.val ≠ []) (hne : j ≠ s.val.length - 1) :
    ∃ r : Option T × (Option T → Slice T),
      sliceLastMut s = ok r ∧
      listGet? (r.2 (some y)).val j = listGet? s.val j := by
  obtain ⟨r, hr, _, _, hback, _⟩ := sliceLastMut_contract s
  refine ⟨r, hr, ?_⟩
  have hi : s.val.length - 1 < s.val.length := by
    cases hs : s.val with
    | nil => exact (hs_ne hs).elim
    | cons a l => simp only [List.length_cons]; omega
  rw [hback y, listGet?_set_spec s.val _ y _ hi]
  have hne' : s.val.length - 1 ≠ j := Ne.symm hne
  simp [hne']

theorem sliceLastMut_write_idempotent (s : Slice T) (y1 y2 : T) :
    ∃ r, sliceLastMut s = ok r ∧
      ((r.2 (some y2)).val) =
        (s.val.set (s.val.length - 1) y1).set (s.val.length - 1) y2 := by
  obtain ⟨r, hr, _, _, hback, _⟩ := sliceLastMut_contract s
  refine ⟨r, hr, ?_⟩
  rw [hback y2, List.set_set]

theorem popcount64_eq_bitvec_cpop_toNat (x : Std.U64) : popcount64 x = x.bv.cpop.toNat := by
  have countP_sum (l : List Nat) (p : Nat → Bool) :
      l.countP p = (l.map (fun i => (p i).toNat)).sum := by
    induction l with
    | nil => rfl
    | cons a l ih =>
        cases hp : p a <;> simp [List.countP_cons, hp, ih, Nat.add_comm]
  have hrec (x : BitVec 64) (n : Nat) :
      x.cpopNatRec n 0 = ((List.range n).map (fun i => (x.getLsbD i).toNat)).sum := by
    induction n with
    | zero => simp [BitVec.cpopNatRec]
    | succ n ih =>
        have hstep : x.cpopNatRec (n + 1) 0 = x.cpopNatRec n 0 + (x.getLsbD n).toNat := by
          rw [BitVec.cpopNatRec_succ, zero_add, BitVec.cpopNatRec_eq]
        rw [hstep, ih, List.range_succ, List.map_append, List.sum_append]
        simp
  have hle (x : BitVec 64) (n : Nat) : x.cpopNatRec n 0 ≤ n := by
    induction n with
    | zero => simp [BitVec.cpopNatRec]
    | succ n ih =>
        have hstep : x.cpopNatRec (n + 1) 0 = x.cpopNatRec n 0 + (x.getLsbD n).toNat := by
          rw [BitVec.cpopNatRec_succ, zero_add, BitVec.cpopNatRec_eq]
        have hbit : (x.getLsbD n).toNat ≤ 1 := by
          cases x.getLsbD n <;> decide
        omega
  have hp1 : popcount64 x = x.bv.cpopNatRec 64 0 := by
    rw [show popcount64 x = (List.range 64).countP (fun i => x.bv.getLsbD i) from rfl]
    rw [countP_sum, ← hrec]
  rw [hp1, show x.bv.cpop = BitVec.ofNat 64 (x.bv.cpopNatRec 64 0) from rfl, BitVec.toNat_ofNat]
  have hp : (64 : Nat) < 2 ^ 64 := by norm_num
  have h := hle x.bv 64
  exact (Nat.mod_eq_of_lt (by omega)).symm

/-! ## Rich fmt model: actually appends bytes, calls `Display.fmt`, decodes Aeneas format bytecode -/

abbrev RichFormatter := ByteArray
abbrev RichArgument := ByteArray
abbrev RichArguments := ByteArray

def u8sToBA (l : List Std.U8) : ByteArray :=
  ByteArray.mk ((l.map (fun u => u.val.toUInt8)).toArray)

theorem u8sToBA_nil : u8sToBA [] = ByteArray.empty := by rfl

def natDigits10 (n : Nat) : List Nat :=
  if n < 10 then [n] else natDigits10 (n / 10) ++ [n % 10]
termination_by n
decreasing_by omega

def decBytes (n : Nat) : ByteArray :=
  ByteArray.mk (((natDigits10 n).map (fun d => (d + 48).toUInt8)).toArray)

structure RichDisplay (T : Type _) where
  fmt : T → RichFormatter → Result (core.result.Result Unit core.fmt.Error × RichFormatter)

/-- Rich `write_str`: appends the written bytes to the formatter buffer. -/
def richWriteBytes (f : RichFormatter) (s : ByteArray) :
    Result (core.result.Result Unit core.fmt.Error × RichFormatter) :=
  ok (core.result.Result.Ok (), f ++ s)

/-- Rich `Argument.new_display`: runs `DisplayInst.fmt` on a fresh buffer and captures bytes. -/
def richNewDisplay {T : Type _} (inst : RichDisplay T) (x : T) : Result RichArgument := do
  let (r, buf) ← inst.fmt x ByteArray.empty
  match r with
  | .Ok () => ok buf
  | .Err _ => fail .panic

def richUsizeDisplay : RichDisplay Std.Usize := {
  fmt := fun u f => richWriteBytes f (decBytes u.val)
}

theorem richNewDisplay_usize (u : Std.Usize) :
    richNewDisplay richUsizeDisplay u = ok (decBytes u.val) := by
  unfold richNewDisplay richUsizeDisplay richWriteBytes
  simp [Std.bind_ok, ByteArray.empty_append]

inductive TItem where
  | lit (bs : List Std.U8)
  | arg
  deriving Repr, DecidableEq

/-- Parser for Aeneas/Rust format bytecode: `192` (`0xC0`) is placeholder; `L` is literal length. -/
def parseRichFuel (fuel : Nat) (bs : List Std.U8) (acc : List TItem) : Option (List TItem) :=
  match bs with
  | [] => some acc.reverse
  | b :: rest =>
      match fuel with
      | 0 => none
      | f + 1 =>
          if b.val = 192 then parseRichFuel f rest (.arg :: acc)
          else
            let L := b.val
            if L ≤ rest.length then parseRichFuel f (rest.drop L) (.lit (rest.take L) :: acc)
            else none

def parseRich (bs : List Std.U8) : Option (List TItem) := parseRichFuel bs.length bs []

def renderItems (items : List TItem) (args : List RichArgument) : Option (ByteArray × List RichArgument) :=
  match items with
  | [] => some (ByteArray.empty, args)
  | .lit bs :: tl =>
      match renderItems tl args with
      | none => none
      | some (out, rest) => some (u8sToBA bs ++ out, rest)
  | .arg :: tl =>
      match args with
      | [] => none
      | a :: args' =>
          match renderItems tl args' with
          | none => none
          | some (out, rest) => some (a ++ out, rest)

/-- Rich `Arguments.new`: decodes template bytecode and splices positional arguments. -/
def richArgsNew (tmpl : List Std.U8) (args : List RichArgument) : Result RichArguments :=
  match parseRich tmpl with
  | none => fail .panic
  | some items =>
      match renderItems items args with
      | none => fail .panic
      | some (out, rest) =>
          if rest.isEmpty = true then ok out else fail .panic

-- Exact byte arrays emitted by Aeneas in `trit_core.bulk.TriVecError.Insts.CoreFmtDisplay.fmt`
def p0Tmpl : List Std.U8 := [25#u8, 228#u8, 189#u8, 141#u8, 229#u8, 185#u8, 179#u8, 233#u8, 157#u8, 162#u8, 228#u8, 184#u8, 141#u8, 232#u8, 182#u8, 179#u8, 228#u8, 187#u8, 165#u8, 232#u8, 166#u8, 134#u8, 231#u8, 155#u8, 150#u8, 32#u8, 192#u8, 14#u8, 32#u8, 228#u8, 189#u8, 141#u8, 239#u8, 188#u8, 154#u8, 233#u8, 156#u8, 128#u8, 232#u8, 166#u8, 129#u8, 32#u8, 192#u8, 16#u8, 32#u8, 119#u8, 111#u8, 114#u8, 100#u8, 115#u8, 239#u8, 188#u8, 140#u8, 229#u8, 174#u8, 158#u8, 233#u8, 153#u8, 133#u8, 32#u8, 192#u8, 0#u8]
def p1Tmpl : List Std.U8 := [7#u8, 231#u8, 180#u8, 162#u8, 229#u8, 188#u8, 149#u8, 32#u8, 192#u8, 14#u8, 32#u8, 232#u8, 182#u8, 138#u8, 231#u8, 149#u8, 140#u8, 239#u8, 188#u8, 136#u8, 108#u8, 101#u8, 110#u8, 61#u8, 192#u8, 3#u8, 239#u8, 188#u8, 137#u8, 0#u8]
def p2Tmpl : List Std.U8 := [10#u8, 229#u8, 173#u8, 151#u8, 231#u8, 180#u8, 162#u8, 229#u8, 188#u8, 149#u8, 32#u8, 192#u8, 16#u8, 32#u8, 232#u8, 182#u8, 138#u8, 231#u8, 149#u8, 140#u8, 239#u8, 188#u8, 136#u8, 119#u8, 111#u8, 114#u8, 100#u8, 115#u8, 61#u8, 192#u8, 3#u8, 239#u8, 188#u8, 137#u8, 0#u8]
def panicTmpl : List Std.U8 := [192#u8, 0#u8]

def l0a : List Std.U8 := [228#u8, 189#u8, 141#u8, 229#u8, 185#u8, 179#u8, 233#u8, 157#u8, 162#u8, 228#u8, 184#u8, 141#u8, 232#u8, 182#u8, 179#u8, 228#u8, 187#u8, 165#u8, 232#u8, 166#u8, 134#u8, 231#u8, 155#u8, 150#u8, 32#u8]
def l0b : List Std.U8 := [32#u8, 228#u8, 189#u8, 141#u8, 239#u8, 188#u8, 154#u8, 233#u8, 156#u8, 128#u8, 232#u8, 166#u8, 129#u8, 32#u8]
def l0c : List Std.U8 := [32#u8, 119#u8, 111#u8, 114#u8, 100#u8, 115#u8, 239#u8, 188#u8, 140#u8, 229#u8, 174#u8, 158#u8, 233#u8, 153#u8, 133#u8, 32#u8]
def l1a : List Std.U8 := [231#u8, 180#u8, 162#u8, 229#u8, 188#u8, 149#u8, 32#u8]
def l1b : List Std.U8 := [32#u8, 232#u8, 182#u8, 138#u8, 231#u8, 149#u8, 140#u8, 239#u8, 188#u8, 136#u8, 108#u8, 101#u8, 110#u8, 61#u8]
def l1c : List Std.U8 := [239#u8, 188#u8, 137#u8]
def l2a : List Std.U8 := [229#u8, 173#u8, 151#u8, 231#u8, 180#u8, 162#u8, 229#u8, 188#u8, 149#u8, 32#u8]
def l2b : List Std.U8 := [32#u8, 232#u8, 182#u8, 138#u8, 231#u8, 149#u8, 140#u8, 239#u8, 188#u8, 136#u8, 119#u8, 111#u8, 114#u8, 100#u8, 115#u8, 61#u8]
def l2c : List Std.U8 := [239#u8, 188#u8, 137#u8]

theorem p0_parse : parseRich p0Tmpl =
    some [.lit l0a, .arg, .lit l0b, .arg, .lit l0c, .arg, .lit []] := by rfl
theorem p1_parse : parseRich p1Tmpl =
    some [.lit l1a, .arg, .lit l1b, .arg, .lit l1c, .lit []] := by rfl
theorem p2_parse : parseRich p2Tmpl =
    some [.lit l2a, .arg, .lit l2b, .arg, .lit l2c, .lit []] := by rfl
theorem panic_parse : parseRich panicTmpl = some [.arg, .lit []] := by rfl

theorem p0_render_clean (a0 a1 a2 : RichArgument) :
    renderItems [.lit l0a, .arg, .lit l0b, .arg, .lit l0c, .arg, .lit []] [a0, a1, a2] =
      some (u8sToBA l0a ++ a0 ++ u8sToBA l0b ++ a1 ++ u8sToBA l0c ++ a2, []) := by
  simp [renderItems, u8sToBA_nil, ByteArray.append_assoc]

theorem p1_render_clean (a0 a1 : RichArgument) :
    renderItems [.lit l1a, .arg, .lit l1b, .arg, .lit l1c, .lit []] [a0, a1] =
      some (u8sToBA l1a ++ a0 ++ u8sToBA l1b ++ a1 ++ u8sToBA l1c, []) := by
  simp [renderItems, u8sToBA_nil, ByteArray.append_assoc]

theorem p2_render_clean (a0 a1 : RichArgument) :
    renderItems [.lit l2a, .arg, .lit l2b, .arg, .lit l2c, .lit []] [a0, a1] =
      some (u8sToBA l2a ++ a0 ++ u8sToBA l2b ++ a1 ++ u8sToBA l2c, []) := by
  simp [renderItems, u8sToBA_nil, ByteArray.append_assoc]

theorem richArgsNew_p0 (a0 a1 a2 : RichArgument) :
    richArgsNew p0Tmpl [a0, a1, a2] = ok (u8sToBA l0a ++ a0 ++ u8sToBA l0b ++ a1 ++ u8sToBA l0c ++ a2) := by
  simp only [richArgsNew, p0_parse]
  rw [p0_render_clean]
  rfl

theorem richArgsNew_p1 (a0 a1 : RichArgument) :
    richArgsNew p1Tmpl [a0, a1] = ok (u8sToBA l1a ++ a0 ++ u8sToBA l1b ++ a1 ++ u8sToBA l1c) := by
  simp only [richArgsNew, p1_parse]
  rw [p1_render_clean]
  rfl

theorem richArgsNew_p2 (a0 a1 : RichArgument) :
    richArgsNew p2Tmpl [a0, a1] = ok (u8sToBA l2a ++ a0 ++ u8sToBA l2b ++ a1 ++ u8sToBA l2c) := by
  simp only [richArgsNew, p2_parse]
  rw [p2_render_clean]
  rfl

theorem richArgsNew_panic (a : RichArgument) : richArgsNew panicTmpl [a] = ok a := by
  simp [richArgsNew, panic_parse, renderItems, u8sToBA_nil]

theorem u8s_l0a_eq : u8sToBA l0a = String.toUTF8 "位平面不足以覆盖 " := by decide
theorem u8s_l0b_eq : u8sToBA l0b = String.toUTF8 " 位：需要 " := by decide
theorem u8s_l0c_eq : u8sToBA l0c = String.toUTF8 " words，实际 " := by decide
theorem u8s_l1a_eq : u8sToBA l1a = String.toUTF8 "索引 " := by decide
theorem u8s_l1b_eq : u8sToBA l1b = String.toUTF8 " 越界（len=" := by decide
theorem u8s_l1c_eq : u8sToBA l1c = String.toUTF8 "）" := by decide
theorem u8s_l2a_eq : u8sToBA l2a = String.toUTF8 "字索引 " := by decide
theorem u8s_l2b_eq : u8sToBA l2b = String.toUTF8 " 越界（words=" := by decide
theorem u8s_l2c_eq : u8sToBA l2c = String.toUTF8 "）" := by decide

inductive RichTriVecError where
  | planeTooSmall (len : Std.Usize) (need : Std.Usize) (actual : Std.Usize)
  | indexOutOfRange (index : Std.Usize) (len : Std.Usize)
  | wordOutOfRange (word : Std.Usize) (words : Std.Usize)

def richAsDisplay {T : Type _} (x : T) : Result T := ok x

/-- Mirrors extracted `TriVecError.fmt` control flow with concrete byte-producing models. -/
def richTriVecErrorFmt (self : RichTriVecError) (f : RichFormatter) :
    Result (core.result.Result Unit core.fmt.Error × RichFormatter) := do
  match self with
  | .planeTooSmall len need actual =>
      let d0 ← richAsDisplay len
      let d1 ← richAsDisplay need
      let d2 ← richAsDisplay actual
      let a0 ← richNewDisplay richUsizeDisplay d0
      let a1 ← richNewDisplay richUsizeDisplay d1
      let a2 ← richNewDisplay richUsizeDisplay d2
      let a3 ← richArgsNew p0Tmpl [a0, a1, a2]
      richWriteBytes f a3
  | .indexOutOfRange index len =>
      let d0 ← richAsDisplay index
      let d1 ← richAsDisplay len
      let a0 ← richNewDisplay richUsizeDisplay d0
      let a1 ← richNewDisplay richUsizeDisplay d1
      let a2 ← richArgsNew p1Tmpl [a0, a1]
      richWriteBytes f a2
  | .wordOutOfRange word words =>
      let d0 ← richAsDisplay word
      let d1 ← richAsDisplay words
      let a0 ← richNewDisplay richUsizeDisplay d0
      let a1 ← richNewDisplay richUsizeDisplay d1
      let a2 ← richArgsNew p2Tmpl [a0, a1]
      richWriteBytes f a2

def richTriVecErrorDisplay : RichDisplay RichTriVecError := { fmt := richTriVecErrorFmt }

def richExpectedBytes (e : RichTriVecError) : ByteArray :=
  match e with
  | .planeTooSmall len need actual =>
      u8sToBA l0a ++ decBytes len.val ++ u8sToBA l0b ++ decBytes need.val ++ u8sToBA l0c ++ decBytes actual.val
  | .indexOutOfRange index len =>
      u8sToBA l1a ++ decBytes index.val ++ u8sToBA l1b ++ decBytes len.val ++ u8sToBA l1c
  | .wordOutOfRange word words =>
      u8sToBA l2a ++ decBytes word.val ++ u8sToBA l2b ++ decBytes words.val ++ u8sToBA l2c

theorem richTriVecError_fmt_eq (e : RichTriVecError) :
    richTriVecErrorDisplay.fmt e ByteArray.empty =
      ok (core.result.Result.Ok (), richExpectedBytes e) := by
  cases e with
  | planeTooSmall len need actual =>
      simp only [richTriVecErrorDisplay, richTriVecErrorFmt, richAsDisplay, richNewDisplay_usize,
        richArgsNew_p0, richWriteBytes, richExpectedBytes, Std.bind_ok, ByteArray.empty_append]
  | indexOutOfRange index len =>
      simp only [richTriVecErrorDisplay, richTriVecErrorFmt, richAsDisplay, richNewDisplay_usize,
        richArgsNew_p1, richWriteBytes, richExpectedBytes, Std.bind_ok, ByteArray.empty_append]
  | wordOutOfRange word words =>
      simp only [richTriVecErrorDisplay, richTriVecErrorFmt, richAsDisplay, richNewDisplay_usize,
        richArgsNew_p2, richWriteBytes, richExpectedBytes, Std.bind_ok, ByteArray.empty_append]

theorem richExpectedBytes_p0_str (len need actual : Std.Usize) :
    richExpectedBytes (.planeTooSmall len need actual) =
      String.toUTF8 "位平面不足以覆盖 " ++ decBytes len.val ++
      String.toUTF8 " 位：需要 " ++ decBytes need.val ++
      String.toUTF8 " words，实际 " ++ decBytes actual.val := by
  simp [richExpectedBytes, u8s_l0a_eq, u8s_l0b_eq, u8s_l0c_eq, ByteArray.append_assoc]

theorem richExpectedBytes_p1_str (index len : Std.Usize) :
    richExpectedBytes (.indexOutOfRange index len) =
      String.toUTF8 "索引 " ++ decBytes index.val ++
      String.toUTF8 " 越界（len=" ++ decBytes len.val ++
      String.toUTF8 "）" := by
  simp [richExpectedBytes, u8s_l1a_eq, u8s_l1b_eq, u8s_l1c_eq, ByteArray.append_assoc]

theorem richExpectedBytes_p2_str (word words : Std.Usize) :
    richExpectedBytes (.wordOutOfRange word words) =
      String.toUTF8 "字索引 " ++ decBytes word.val ++
      String.toUTF8 " 越界（words=" ++ decBytes words.val ++
      String.toUTF8 "）" := by
  simp [richExpectedBytes, u8s_l2a_eq, u8s_l2b_eq, u8s_l2c_eq, ByteArray.append_assoc]

theorem richNewDisplay_triVecError (e : RichTriVecError) :
    richNewDisplay richTriVecErrorDisplay e = ok (richExpectedBytes e) := by
  simp [richNewDisplay, richTriVecError_fmt_eq, Std.bind_ok]

/-- Enriched analogue of `panic!("{e}")` closure: formats via `new_display` and `Arguments.new`
on the exact `"{e}"` bytecode `[192, 0]`, then panics. -/
def richPanicMsgModel (e : RichTriVecError) : Result ByteArray := do
  let a ← richNewDisplay richTriVecErrorDisplay e
  richArgsNew panicTmpl [a]

def richPanicControlModel (e : RichTriVecError) : Result Unit := do
  let _ ← richPanicMsgModel e
  fail .panic

/-- Enriched panic model keeps Aeneas's control-flow result `fail .panic` AND recovers exact
formatted panic message bytes (instead of discarding them as `Unit`). -/
theorem rich_panic_model_spec (e : RichTriVecError) :
    richPanicControlModel e = fail .panic ∧ richPanicMsgModel e = ok (richExpectedBytes e) := by
  have hmsg : richPanicMsgModel e = ok (richExpectedBytes e) := by
    unfold richPanicMsgModel
    rw [richNewDisplay_triVecError, Std.bind_ok, richArgsNew_panic]
  refine ⟨?_, hmsg⟩
  unfold richPanicControlModel
  rw [hmsg, Std.bind_ok]

end StdRichFmtProof
