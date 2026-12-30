import Aeneas
import ExtractAdaptedRealQbwWordMethod
import StdRichFmtProofs

open Aeneas Aeneas.Std Result ControlFlow Error

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.dupNamespace false
set_option maxHeartbeats 1000000
set_option maxRecDepth 4096

namespace VerbatimSubst

namespace core.fmt

abbrev Error := Unit
abbrev Arguments := ByteArray
abbrev rt.Argument := ByteArray

/-- Concrete non-opaque formatter carrying a byte buffer. -/
structure Formatter where
  buf : ByteArray

def Formatter.empty : Formatter := { buf := ByteArray.empty }

structure Display (Self : Type u) where
  fmt : Self → Formatter → Result (core.result.Result Unit Error × Formatter)

/-- Concrete write_str: appends actual UTF-8 bytes of `s` to buffer. -/
def Formatter.write_str (f : Formatter) (s : Str) :
    Result (core.result.Result Unit Error × Formatter) :=
  ok (core.result.Result.Ok (), { buf := f.buf ++ StdRichFmtProof.u8sToBA s.val })

/-- Concrete write_fmt: appends rendered argument bytes to buffer. -/
def Formatter.write_fmt (f : Formatter) (a : Arguments) :
    Result (core.result.Result Unit Error × Formatter) :=
  ok (core.result.Result.Ok (), { buf := f.buf ++ a })

namespace rt
namespace Argument

/-- Concrete `Argument.new_display`: calls `Display.fmt` on fresh buffer and captures bytes. -/
def new_display {T : Type _} (inst : Display T) (x : T) : Result rt.Argument := do
  let (r, f1) ← inst.fmt x { buf := ByteArray.empty }
  match r with
  | .Ok () => ok f1.buf
  | .Err _ => fail .panic

end Argument
end rt

/-- Concrete `Arguments.new`: decodes Aeneas template bytecode and splices argument bytes. -/
def Arguments.new {N M : Usize} (tmpl : Std.Array U8 N) (args : Std.Array rt.Argument M) :
    Result Arguments :=
  StdRichFmtProof.richArgsNew (↑tmpl) (↑args)

namespace num
namespace imp

/-- Concrete `usize` Display: decimal ASCII bytes appended to formatter (not Aeneas no-op stub). -/
def DisplayUsize.fmt (u : Std.Usize) (f : Formatter) :
    Result (core.result.Result Unit Error × Formatter) :=
  Formatter.write_fmt f (StdRichFmtProof.decBytes u.val)

end imp
end num
end core.fmt

def Usize.Insts.CoreFmtDisplay : core.fmt.Display Std.Usize := {
  fmt := core.fmt.num.imp.DisplayUsize.fmt
}

namespace Shared0T
namespace Insts

def CoreFmtDisplay {T : Type _} (DisplayInst : core.fmt.Display T) : core.fmt.Display T := {
  fmt := fun x f => DisplayInst.fmt x f
}

def ThiserrorDisplayAsDisplayASharedAT.as_display
  {T : Type _} (corefmtDisplayInst : core.fmt.Display T) : T → Result T :=
  fun self => ok self

end Insts
end Shared0T

def core.option.Option.as_ref {T : Type _} (o : Option T) : Result (Option T) :=
  StdRichFmtProof.optionAsRef o

def core.option.Option.map_or {T U F : Type _} (inst : core.ops.function.FnOnce F T U)
    (o : Option T) (d : U) (f : F) : Result U :=
  StdRichFmtProof.optionMapOr inst o d f

def core.result.Result.unwrap_or_else {T E F : Type _} (inst : core.ops.function.FnOnce F E T)
    (r : core.result.Result T E) (f : F) : Result T :=
  StdRichFmtProof.resultUnwrapOrElse inst r f

set_option autoImplicit false

def vTriVecErrorFmt
  (self : _root_.trit_core.bulk.TriVecError) (__formatter : core.fmt.Formatter) :
  Result ((core.result.Result Unit core.fmt.Error) × core.fmt.Formatter)
  := do
  match self with
  | _root_.trit_core.bulk.TriVecError.PlaneTooSmall len need actual =>
    let __display_len ←
      Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display
        Usize.Insts.CoreFmtDisplay len
    let __display_need ←
      Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display
        Usize.Insts.CoreFmtDisplay need
    let __display_actual ←
      Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display
        Usize.Insts.CoreFmtDisplay actual
    let a ←
      core.fmt.rt.Argument.new_display (Shared0T.Insts.CoreFmtDisplay
        Usize.Insts.CoreFmtDisplay) __display_len
    let a1 ←
      core.fmt.rt.Argument.new_display (Shared0T.Insts.CoreFmtDisplay
        Usize.Insts.CoreFmtDisplay) __display_need
    let a2 ←
      core.fmt.rt.Argument.new_display (Shared0T.Insts.CoreFmtDisplay
        Usize.Insts.CoreFmtDisplay) __display_actual
    let a3 ←
      core.fmt.Arguments.new
        (Array.make 62#usize [
          25#u8, 228#u8, 189#u8, 141#u8, 229#u8, 185#u8, 179#u8, 233#u8,
          157#u8, 162#u8, 228#u8, 184#u8, 141#u8, 232#u8, 182#u8, 179#u8,
          228#u8, 187#u8, 165#u8, 232#u8, 166#u8, 134#u8, 231#u8, 155#u8,
          150#u8, 32#u8, 192#u8, 14#u8, 32#u8, 228#u8, 189#u8, 141#u8, 239#u8,
          188#u8, 154#u8, 233#u8, 156#u8, 128#u8, 232#u8, 166#u8, 129#u8,
          32#u8, 192#u8, 16#u8, 32#u8, 119#u8, 111#u8, 114#u8, 100#u8, 115#u8,
          239#u8, 188#u8, 140#u8, 229#u8, 174#u8, 158#u8, 233#u8, 153#u8,
          133#u8, 32#u8, 192#u8, 0#u8
          ]) (Array.make 3#usize [ a, a1, a2 ])
    core.fmt.Formatter.write_fmt __formatter a3
  | _root_.trit_core.bulk.TriVecError.IndexOutOfRange index len =>
    let __display_index ←
      Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display
        Usize.Insts.CoreFmtDisplay index
    let __display_len ←
      Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display
        Usize.Insts.CoreFmtDisplay len
    let a ←
      core.fmt.rt.Argument.new_display (Shared0T.Insts.CoreFmtDisplay
        Usize.Insts.CoreFmtDisplay) __display_index
    let a1 ←
      core.fmt.rt.Argument.new_display (Shared0T.Insts.CoreFmtDisplay
        Usize.Insts.CoreFmtDisplay) __display_len
    let a2 ←
      core.fmt.Arguments.new
        (Array.make 30#usize [
          7#u8, 231#u8, 180#u8, 162#u8, 229#u8, 188#u8, 149#u8, 32#u8, 192#u8,
          14#u8, 32#u8, 232#u8, 182#u8, 138#u8, 231#u8, 149#u8, 140#u8, 239#u8,
          188#u8, 136#u8, 108#u8, 101#u8, 110#u8, 61#u8, 192#u8, 3#u8, 239#u8,
          188#u8, 137#u8, 0#u8
          ]) (Array.make 2#usize [ a, a1 ])
    core.fmt.Formatter.write_fmt __formatter a2
  | _root_.trit_core.bulk.TriVecError.WordOutOfRange word words =>
    let __display_word ←
      Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display
        Usize.Insts.CoreFmtDisplay word
    let __display_words ←
      Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display
        Usize.Insts.CoreFmtDisplay words
    let a ←
      core.fmt.rt.Argument.new_display (Shared0T.Insts.CoreFmtDisplay
        Usize.Insts.CoreFmtDisplay) __display_word
    let a1 ←
      core.fmt.rt.Argument.new_display (Shared0T.Insts.CoreFmtDisplay
        Usize.Insts.CoreFmtDisplay) __display_words
    let a2 ←
      core.fmt.Arguments.new
        (Array.make 35#usize [
          10#u8, 229#u8, 173#u8, 151#u8, 231#u8, 180#u8, 162#u8, 229#u8,
          188#u8, 149#u8, 32#u8, 192#u8, 16#u8, 32#u8, 232#u8, 182#u8, 138#u8,
          231#u8, 149#u8, 140#u8, 239#u8, 188#u8, 136#u8, 119#u8, 111#u8,
          114#u8, 100#u8, 115#u8, 61#u8, 192#u8, 3#u8, 239#u8, 188#u8, 137#u8,
          0#u8
          ]) (Array.make 2#usize [ a, a1 ])
    core.fmt.Formatter.write_fmt __formatter a2

@[reducible]
def vTriVecErrorDisp : core.fmt.Display _root_.trit_core.bulk.TriVecError
  := {
  fmt := vTriVecErrorFmt
}

@[reducible]
def vTryGetClosure := Std.Usize

def
  vTryGetCallOnce
  (c : vTryGetClosure) (tupled_args : alloc.vec.Vec Std.U64) :
  Result Std.U64
  := do
  let i ← c / 64#usize
  let i1 ←
    alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64)
      tupled_args i
  let i2 ← c % 64#usize
  let i3 ← i1 >>> i2
  ok (i3 &&& 1#u64)

@[reducible]
def
  vTryGetClosureInst
  : core.ops.function.FnOnce vTryGetClosure (alloc.vec.Vec
  Std.U64) Std.U64 := {
  call_once :=
    vTryGetCallOnce
}

def vTryGet
  (self : _root_.trit_core.bulk.TriVec) (i : Std.Usize) :
  Result (core.result.Result _root_.trit_core.value.Ternary _root_.trit_core.bulk.TriVecError)
  := do
  if i >= self.len
  then
    ok (core.result.Result.Err (_root_.trit_core.bulk.TriVecError.IndexOutOfRange i self.len))
  else
    let i1 ← i / 64#usize
    let i2 ←
      alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64)
        self.ones i1
    let i3 ← i % 64#usize
    let i4 ← i2 >>> i3
    let ones ← lift (i4 &&& 1#u64)
    let o ← core.option.Option.as_ref self.unknowns
    let unknowns ←
      core.option.Option.map_or
        vTryGetClosureInst
        o 0#u64 i
    match ones with
    | 1#uscalar =>
      match unknowns with
      | 0#uscalar => ok (core.result.Result.Ok _root_.trit_core.value.Ternary.True)
      | _ => ok (core.result.Result.Ok _root_.trit_core.value.Ternary.False)
    | 0#uscalar =>
      match unknowns with
      | 1#uscalar => ok (core.result.Result.Ok _root_.trit_core.value.Ternary.Unknown)
      | _ => ok (core.result.Result.Ok _root_.trit_core.value.Ternary.False)
    | _ => ok (core.result.Result.Ok _root_.trit_core.value.Ternary.False)

@[reducible]
def vGetClosure := Unit

def
  vGetCallOnce
  (c : vGetClosure) (tupled_args : _root_.trit_core.bulk.TriVecError) :
  Result _root_.trit_core.value.Ternary
  := do
  let a ←
    core.fmt.rt.Argument.new_display vTriVecErrorDisp
      tupled_args
  let _ ←
    core.fmt.Arguments.new (Array.make 2#usize [ 192#u8, 0#u8 ])
      (Array.make 1#usize [ a ])
  fail panic

@[reducible]
def vGetClosureInst
  : core.ops.function.FnOnce vGetClosure _root_.trit_core.bulk.TriVecError
  _root_.trit_core.value.Ternary := {
  call_once :=
    vGetCallOnce
}

def vGet
  (self : _root_.trit_core.bulk.TriVec) (i : Std.Usize) : Result _root_.trit_core.value.Ternary := do
  let r ← vTryGet self i
  core.result.Result.unwrap_or_else
    vGetClosureInst
    r ()

@[reducible]
def vTryWordClosure := Std.Usize

def
  vTryWordCallOnce
  (c : vTryWordClosure) (tupled_args : alloc.vec.Vec Std.U64) :
  Result Std.U64
  := do
  alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64)
    tupled_args c

@[reducible]
def
  vTryWordClosureInst
  : core.ops.function.FnOnce vTryWordClosure (alloc.vec.Vec
  Std.U64) Std.U64 := {
  call_once :=
    vTryWordCallOnce
}

def vTryWord
  (self : _root_.trit_core.bulk.TriVec) (word : Std.Usize) :
  Result (core.result.Result _root_.trit_core.bits.TriBit _root_.trit_core.bulk.TriVecError)
  := do
  let i := alloc.vec.Vec.len self.ones
  if word >= i
  then
    let i1 := alloc.vec.Vec.len self.ones
    ok (core.result.Result.Err (_root_.trit_core.bulk.TriVecError.WordOutOfRange word i1))
  else
    let i1 ←
      alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64)
        self.ones word
    let o ← core.option.Option.as_ref self.unknowns
    let i2 ←
      core.option.Option.map_or
        vTryWordClosureInst
        o 0#u64 word
    ok (core.result.Result.Ok { ones := i1, unknowns := i2 })

@[reducible]
def vWordClosure := Unit

def
  vWordCallOnce
  (c : vWordClosure) (tupled_args : _root_.trit_core.bulk.TriVecError) :
  Result _root_.trit_core.bits.TriBit
  := do
  let a ←
    core.fmt.rt.Argument.new_display vTriVecErrorDisp
      tupled_args
  let _ ←
    core.fmt.Arguments.new (Array.make 2#usize [ 192#u8, 0#u8 ])
      (Array.make 1#usize [ a ])
  fail panic

@[reducible]
def vWordClosureInst
  : core.ops.function.FnOnce vWordClosure _root_.trit_core.bulk.TriVecError
  _root_.trit_core.bits.TriBit := {
  call_once :=
    vWordCallOnce
}

def vWord
  (self : _root_.trit_core.bulk.TriVec) (word : Std.Usize) : Result _root_.trit_core.bits.TriBit := do
  let r ← vTryWord self word
  core.result.Result.unwrap_or_else
    vWordClosureInst
    r ()

theorem array_coerce_make {α : Type _} (n : Usize) (l : List α) (h : l.length = ↑n) :
    (↑(Array.make n l h) : List α) = l := by
  simp [Array.make]

theorem write_fmt_buf_eq (f : core.fmt.Formatter) (a : core.fmt.Arguments) :
    ∃ f1, core.fmt.Formatter.write_fmt f a = ok (core.result.Result.Ok (), f1) ∧
      f1.buf = f.buf ++ a := by
  exact ⟨_, rfl, rfl⟩

theorem write_str_buf_eq (f : core.fmt.Formatter) (s : Str) :
    ∃ f1, core.fmt.Formatter.write_str f s = ok (core.result.Result.Ok (), f1) ∧
      f1.buf = f.buf ++ StdRichFmtProof.u8sToBA s.val := by
  exact ⟨_, rfl, rfl⟩

theorem arguments_new_spec {N M : Usize} (tmpl : Std.Array U8 N)
    (args : Std.Array core.fmt.rt.Argument M) :
    core.fmt.Arguments.new tmpl args =
      StdRichFmtProof.richArgsNew (↑tmpl) (↑args) := rfl

theorem usize_new_display_bytes (u : Std.Usize) :
    core.fmt.rt.Argument.new_display
      (Shared0T.Insts.CoreFmtDisplay Usize.Insts.CoreFmtDisplay) u =
      ok (StdRichFmtProof.decBytes u.val) := by
  simp [core.fmt.rt.Argument.new_display, Shared0T.Insts.CoreFmtDisplay, Usize.Insts.CoreFmtDisplay,
    core.fmt.num.imp.DisplayUsize.fmt, core.fmt.Formatter.write_fmt, Std.bind_ok,
    ByteArray.empty_append]

theorem p0_tmpl_eq : StdRichFmtProof.p0Tmpl =
    [25#u8, 228#u8, 189#u8, 141#u8, 229#u8, 185#u8, 179#u8, 233#u8, 157#u8, 162#u8, 228#u8, 184#u8, 141#u8,
     232#u8, 182#u8, 179#u8, 228#u8, 187#u8, 165#u8, 232#u8, 166#u8, 134#u8, 231#u8, 155#u8, 150#u8, 32#u8,
     192#u8, 14#u8, 32#u8, 228#u8, 189#u8, 141#u8, 239#u8, 188#u8, 154#u8, 233#u8, 156#u8, 128#u8,
     232#u8, 166#u8, 129#u8, 32#u8, 192#u8, 16#u8, 32#u8, 119#u8, 111#u8, 114#u8, 100#u8, 115#u8, 239#u8,
     188#u8, 140#u8, 229#u8, 174#u8, 158#u8, 233#u8, 153#u8, 133#u8, 32#u8, 192#u8, 0#u8] := rfl

theorem p1_tmpl_eq : StdRichFmtProof.p1Tmpl =
    [7#u8, 231#u8, 180#u8, 162#u8, 229#u8, 188#u8, 149#u8, 32#u8, 192#u8, 14#u8, 32#u8, 232#u8, 182#u8, 138#u8,
     231#u8, 149#u8, 140#u8, 239#u8, 188#u8, 136#u8, 108#u8, 101#u8, 110#u8, 61#u8, 192#u8, 3#u8, 239#u8,
     188#u8, 137#u8, 0#u8] := rfl

theorem p2_tmpl_eq : StdRichFmtProof.p2Tmpl =
    [10#u8, 229#u8, 173#u8, 151#u8, 231#u8, 180#u8, 162#u8, 229#u8, 188#u8, 149#u8, 32#u8, 192#u8, 16#u8,
     32#u8, 232#u8, 182#u8, 138#u8, 231#u8, 149#u8, 140#u8, 239#u8, 188#u8, 136#u8, 119#u8, 111#u8,
     114#u8, 100#u8, 115#u8, 61#u8, 192#u8, 3#u8, 239#u8, 188#u8, 137#u8, 0#u8] := rfl

theorem panic_tmpl_eq : StdRichFmtProof.panicTmpl = [192#u8, 0#u8] := rfl

theorem v_fmt_p0 (len need actual : Std.Usize) (f : core.fmt.Formatter) :
    vTriVecErrorFmt (.PlaneTooSmall len need actual) f =
      ok (core.result.Result.Ok (),
        { buf := f.buf ++ (StdRichFmtProof.u8sToBA StdRichFmtProof.l0a ++ StdRichFmtProof.decBytes len.val ++
          StdRichFmtProof.u8sToBA StdRichFmtProof.l0b ++ StdRichFmtProof.decBytes need.val ++
          StdRichFmtProof.u8sToBA StdRichFmtProof.l0c ++ StdRichFmtProof.decBytes actual.val) }) := by
  simp only [vTriVecErrorFmt, Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display,
    Std.bind_ok, usize_new_display_bytes]
  rw [arguments_new_spec]
  simp only [array_coerce_make, ← p0_tmpl_eq]
  rw [StdRichFmtProof.richArgsNew_p0]
  simp only [Std.bind_ok]
  rfl

theorem v_fmt_p1 (index len : Std.Usize) (f : core.fmt.Formatter) :
    vTriVecErrorFmt (.IndexOutOfRange index len) f =
      ok (core.result.Result.Ok (),
        { buf := f.buf ++ (StdRichFmtProof.u8sToBA StdRichFmtProof.l1a ++ StdRichFmtProof.decBytes index.val ++
          StdRichFmtProof.u8sToBA StdRichFmtProof.l1b ++ StdRichFmtProof.decBytes len.val ++
          StdRichFmtProof.u8sToBA StdRichFmtProof.l1c) }) := by
  simp only [vTriVecErrorFmt, Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display,
    Std.bind_ok, usize_new_display_bytes]
  rw [arguments_new_spec]
  simp only [array_coerce_make, ← p1_tmpl_eq]
  rw [StdRichFmtProof.richArgsNew_p1]
  simp only [Std.bind_ok]
  rfl

theorem v_fmt_p2 (word words : Std.Usize) (f : core.fmt.Formatter) :
    vTriVecErrorFmt (.WordOutOfRange word words) f =
      ok (core.result.Result.Ok (),
        { buf := f.buf ++ (StdRichFmtProof.u8sToBA StdRichFmtProof.l2a ++ StdRichFmtProof.decBytes word.val ++
          StdRichFmtProof.u8sToBA StdRichFmtProof.l2b ++ StdRichFmtProof.decBytes words.val ++
          StdRichFmtProof.u8sToBA StdRichFmtProof.l2c) }) := by
  simp only [vTriVecErrorFmt, Shared0T.Insts.ThiserrorDisplayAsDisplayASharedAT.as_display,
    Std.bind_ok, usize_new_display_bytes]
  rw [arguments_new_spec]
  simp only [array_coerce_make, ← p2_tmpl_eq]
  rw [StdRichFmtProof.richArgsNew_p2]
  simp only [Std.bind_ok]
  rfl

def expBytes (e : _root_.trit_core.bulk.TriVecError) : ByteArray :=
  match e with
  | .PlaneTooSmall a b c =>
      StdRichFmtProof.u8sToBA StdRichFmtProof.l0a ++ StdRichFmtProof.decBytes a.val ++
      StdRichFmtProof.u8sToBA StdRichFmtProof.l0b ++ StdRichFmtProof.decBytes b.val ++
      StdRichFmtProof.u8sToBA StdRichFmtProof.l0c ++ StdRichFmtProof.decBytes c.val
  | .IndexOutOfRange a b =>
      StdRichFmtProof.u8sToBA StdRichFmtProof.l1a ++ StdRichFmtProof.decBytes a.val ++
      StdRichFmtProof.u8sToBA StdRichFmtProof.l1b ++ StdRichFmtProof.decBytes b.val ++
      StdRichFmtProof.u8sToBA StdRichFmtProof.l1c
  | .WordOutOfRange a b =>
      StdRichFmtProof.u8sToBA StdRichFmtProof.l2a ++ StdRichFmtProof.decBytes a.val ++
      StdRichFmtProof.u8sToBA StdRichFmtProof.l2b ++ StdRichFmtProof.decBytes b.val ++
      StdRichFmtProof.u8sToBA StdRichFmtProof.l2c

theorem verbatim_fmt_fresh_buf (e : _root_.trit_core.bulk.TriVecError) :
    vTriVecErrorFmt e core.fmt.Formatter.empty =
      ok (core.result.Result.Ok (), { buf := expBytes e }) := by
  cases e with
  | PlaneTooSmall len need actual =>
      rw [v_fmt_p0]
      simp [core.fmt.Formatter.empty, expBytes, ByteArray.empty_append]
  | IndexOutOfRange index len =>
      rw [v_fmt_p1]
      simp [core.fmt.Formatter.empty, expBytes, ByteArray.empty_append]
  | WordOutOfRange word words =>
      rw [v_fmt_p2]
      simp [core.fmt.Formatter.empty, expBytes, ByteArray.empty_append]

theorem v_new_display_triVecError (e : _root_.trit_core.bulk.TriVecError) :
    core.fmt.rt.Argument.new_display vTriVecErrorDisp e = ok (expBytes e) := by
  have hv : vTriVecErrorDisp.fmt e { buf := ByteArray.empty } =
      ok (core.result.Result.Ok (), { buf := expBytes e }) := verbatim_fmt_fresh_buf e
  unfold core.fmt.rt.Argument.new_display
  rw [hv]
  simp [Std.bind_ok]

theorem v_args_new_panic (a : ByteArray) :
    core.fmt.Arguments.new (Array.make 2#usize [192#u8, 0#u8]) (Array.make 1#usize [a]) = ok a := by
  rw [arguments_new_spec]
  simp only [array_coerce_make, ← panic_tmpl_eq]
  exact StdRichFmtProof.richArgsNew_panic a

/-- Verbatim `word` panic closure body (elaborated with concrete fmt) formats into exact message bytes
and still evaluates to `fail .panic`. Also expose the penultimate Arguments value theorem below. -/
theorem v_word_closure_panic (e : _root_.trit_core.bulk.TriVecError) :
    vWordCallOnce () e = fail .panic := by
  unfold vWordCallOnce
  rw [v_new_display_triVecError]
  simp only [Std.bind_ok]
  rw [v_args_new_panic]
  simp only [Std.bind_ok]

theorem v_get_closure_panic (e : _root_.trit_core.bulk.TriVecError) :
    vGetCallOnce () e = fail .panic := by
  unfold vGetCallOnce
  rw [v_new_display_triVecError]
  simp only [Std.bind_ok]
  rw [v_args_new_panic]
  simp only [Std.bind_ok]

/-- The exact formatted panic message produced by running the concrete `new_display` + `Arguments.new`
sequence used in verbatim `word` closure body equals `expBytes e` (and `String.toUTF8` Rust form). -/
theorem v_panic_format_sequence_exact (e : _root_.trit_core.bulk.TriVecError) :
    (do let a ← core.fmt.rt.Argument.new_display vTriVecErrorDisp e
        core.fmt.Arguments.new (Array.make 2#usize [192#u8, 0#u8]) (Array.make 1#usize [a])) =
      ok (expBytes e) := by
  rw [v_new_display_triVecError, Std.bind_ok, v_args_new_panic]

theorem expBytes_eq_string_form_p0 (len need actual : Std.Usize) :
    expBytes (.PlaneTooSmall len need actual) =
      String.toUTF8 "位平面不足以覆盖 " ++ StdRichFmtProof.decBytes len.val ++
      String.toUTF8 " 位：需要 " ++ StdRichFmtProof.decBytes need.val ++
      String.toUTF8 " words，实际 " ++ StdRichFmtProof.decBytes actual.val := by
  simp [expBytes, StdRichFmtProof.u8s_l0a_eq, StdRichFmtProof.u8s_l0b_eq, StdRichFmtProof.u8s_l0c_eq, ByteArray.append_assoc]

-- ============================================================================
-- Pointwise bridge to `trit_core` concrete models (with Unit fmt stubs) and transfer of refinements
-- ============================================================================

theorem v_try_word_call_once_eq (c : Std.Usize) (tupled : alloc.vec.Vec Std.U64) :
    vTryWordCallOnce c tupled =
      trit_core.bulk.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once c tupled := rfl

theorem v_try_word_inst_eq :
    (vTryWordClosureInst : core.ops.function.FnOnce Std.Usize (alloc.vec.Vec Std.U64) Std.U64) =
      (trit_core.bulk.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64 :
        core.ops.function.FnOnce Std.Usize (alloc.vec.Vec Std.U64) Std.U64) := by
  have h : (vTryWordCallOnce : Std.Usize → alloc.vec.Vec Std.U64 → Result Std.U64) =
      (trit_core.bulk.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once) := by
    funext c t
    exact v_try_word_call_once_eq c t
  exact congrArg (fun f => core.ops.function.FnOnce.mk f) h

theorem v_as_ref_eq {T : Type _} (o : Option T) :
    VerbatimSubst.core.option.Option.as_ref o = trit_core.core.option.Option.as_ref o := rfl

theorem v_map_or_eq {T U F : Type _} (inst : core.ops.function.FnOnce F T U) (o : Option T) (d : U) (f : F) :
    VerbatimSubst.core.option.Option.map_or inst o d f =
      trit_core.core.option.Option.map_or inst o d f := by
  unfold VerbatimSubst.core.option.Option.map_or trit_core.core.option.Option.map_or
  unfold StdRichFmtProof.optionMapOr trit_core.optionMapOr
  rfl

theorem v_try_word_eq (self : _root_.trit_core.bulk.TriVec) (word : Std.Usize) :
    vTryWord self word = trit_core.bulk.TriVec.try_word self word := by
  unfold vTryWord trit_core.bulk.TriVec.try_word
  rw [show (vTryWordClosureInst : core.ops.function.FnOnce vTryWordClosure (alloc.vec.Vec Std.U64) Std.U64) =
      (trit_core.bulk.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64 :
        core.ops.function.FnOnce vTryWordClosure (alloc.vec.Vec Std.U64) Std.U64) from
    v_try_word_inst_eq]
  simp only [v_map_or_eq, v_as_ref_eq]

theorem v_word_any_call_once (c : vWordClosure) (e : _root_.trit_core.bulk.TriVecError) :
    vWordCallOnce c e = fail .panic := by
  have hc : c = () := rfl
  subst hc
  exact v_word_closure_panic e

theorem v_get_any_call_once (c : vGetClosure) (e : _root_.trit_core.bulk.TriVecError) :
    vGetCallOnce c e = fail .panic := by
  have hc : c = () := rfl
  subst hc
  exact v_get_closure_panic e

theorem v_word_inst_eq :
    (vWordClosureInst : core.ops.function.FnOnce Unit _root_.trit_core.bulk.TriVecError _root_.trit_core.bits.TriBit) =
      (trit_core.bulk.TriVec.word.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriBit :
        core.ops.function.FnOnce Unit _root_.trit_core.bulk.TriVecError _root_.trit_core.bits.TriBit) := by
  have h : (vWordCallOnce : Unit → _root_.trit_core.bulk.TriVecError → Result _root_.trit_core.bits.TriBit) =
      (trit_core.bulk.TriVec.word.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriBit.call_once) := by
    funext c e
    exact (v_word_any_call_once c e).trans (ExtractAdaptedRealQuery.word_closure_call_once_panic e).symm
  exact congrArg (fun f => core.ops.function.FnOnce.mk f) h

theorem v_get_inst_eq :
    (vGetClosureInst : core.ops.function.FnOnce Unit _root_.trit_core.bulk.TriVecError _root_.trit_core.value.Ternary) =
      (trit_core.bulk.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary :
        core.ops.function.FnOnce Unit _root_.trit_core.bulk.TriVecError _root_.trit_core.value.Ternary) := by
  have h : (vGetCallOnce : Unit → _root_.trit_core.bulk.TriVecError → Result _root_.trit_core.value.Ternary) =
      (trit_core.bulk.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary.call_once) := by
    funext c e
    exact (v_get_any_call_once c e).trans (ExtractAdaptedRealQuery.get_closure_call_once_panic e).symm
  exact congrArg (fun f => core.ops.function.FnOnce.mk f) h

theorem v_unwrap_eq {T E F : Type _} (inst : core.ops.function.FnOnce F E T) (r : core.result.Result T E) (f : F) :
    VerbatimSubst.core.result.Result.unwrap_or_else inst r f =
      trit_core.core.result.Result.unwrap_or_else inst r f := by
  unfold VerbatimSubst.core.result.Result.unwrap_or_else trit_core.core.result.Result.unwrap_or_else
  unfold StdRichFmtProof.resultUnwrapOrElse trit_core.resultUnwrapOrElse
  rfl

theorem v_word_eq (self : _root_.trit_core.bulk.TriVec) (word : Std.Usize) :
    vWord self word = trit_core.bulk.TriVec.word self word := by
  unfold vWord trit_core.bulk.TriVec.word
  rw [show (vWordClosureInst : core.ops.function.FnOnce vWordClosure _root_.trit_core.bulk.TriVecError _root_.trit_core.bits.TriBit) =
      (trit_core.bulk.TriVec.word.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriBit :
        core.ops.function.FnOnce vWordClosure _root_.trit_core.bulk.TriVecError _root_.trit_core.bits.TriBit) from
    v_word_inst_eq]
  simp only [v_unwrap_eq, v_try_word_eq]

theorem v_try_get_call_once_eq (c : Std.Usize) (tupled : alloc.vec.Vec Std.U64) :
    vTryGetCallOnce c tupled =
      trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once c tupled := rfl

theorem v_try_get_inst_eq :
    (vTryGetClosureInst : core.ops.function.FnOnce Std.Usize (alloc.vec.Vec Std.U64) Std.U64) =
      (trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64 :
        core.ops.function.FnOnce Std.Usize (alloc.vec.Vec Std.U64) Std.U64) := by
  have h : (vTryGetCallOnce : Std.Usize → alloc.vec.Vec Std.U64 → Result Std.U64) =
      (trit_core.bulk.TriVec.try_get.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once) := by
    funext c t
    exact v_try_get_call_once_eq c t
  exact congrArg (fun f => core.ops.function.FnOnce.mk f) h

theorem v_try_get_eq (self : _root_.trit_core.bulk.TriVec) (i : Std.Usize) :
    vTryGet self i = trit_core.bulk.TriVec.try_get self i := by
  unfold vTryGet trit_core.bulk.TriVec.try_get
  simp only [v_map_or_eq, v_as_ref_eq, v_try_get_inst_eq]
  rfl

theorem v_get_eq (self : _root_.trit_core.bulk.TriVec) (i : Std.Usize) :
    vGet self i = trit_core.bulk.TriVec.get self i := by
  unfold vGet trit_core.bulk.TriVec.get
  rw [show (vGetClosureInst : core.ops.function.FnOnce vGetClosure _root_.trit_core.bulk.TriVecError _root_.trit_core.value.Ternary) =
      (trit_core.bulk.TriVec.get.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTernary :
        core.ops.function.FnOnce vGetClosure _root_.trit_core.bulk.TriVecError _root_.trit_core.value.Ternary) from
    v_get_inst_eq]
  simp only [v_unwrap_eq, v_try_get_eq]

open TriPlane
open ExtractAdaptedRealQuery

theorem v_word_lt (self : trit_core.bulk.TriVec) (word : Usize)
    (hinv : ReadLocalInv self) (htail : (convQueryTriVec self).TailZero)
    (hword : word.val < wordCount self.len.val) :
    ∃ b : trit_core.bits.TriBit,
      vWord self word = ok b ∧
      convQueryWordSlice b =
        TriPlane.wordAt (convQueryTriVec self).toPacked word.val
          (by simpa [convQueryTriVec, HeapVec.toPacked] using hword) := by
  rw [v_word_eq]
  exact ExtractAdaptedRealQuery.word_lt self word hinv htail hword

theorem v_word_ge_panic (self : trit_core.bulk.TriVec) (word : Usize)
    (hinv : ReadLocalInv self) (hge : wordCount self.len.val ≤ word.val) :
    vWord self word = fail .panic := by
  rw [v_word_eq]
  exact ExtractAdaptedRealQuery.word_ge_panic self word hinv hge

theorem v_get_lt (self : trit_core.bulk.TriVec) (i : Usize)
    (hinv : ReadLocalInv self) (hlt : i.val < self.len.val) :
    ∃ t : trit_core.value.Ternary,
      vGet self i = ok t ∧
      convQueryTernary t = (convQueryTriVec self).get i.val := by
  rw [v_get_eq]
  exact ExtractAdaptedRealQuery.get_lt self i hinv hlt

theorem v_get_ge_panic (self : trit_core.bulk.TriVec) (i : Usize)
    (hge : self.len.val ≤ i.val) :
    vGet self i = fail .panic := by
  rw [v_get_eq]
  exact ExtractAdaptedRealQuery.get_ge_panic self i hge

end VerbatimSubst
