import Aeneas
import ExtractBulkReplaceConcrete
open Aeneas Aeneas.Std Result ControlFlow Error
set_option linter.dupNamespace false
set_option linter.hashCommand false
set_option linter.unusedVariables false
set_option linter.style.whitespace false
set_option linter.style.setOption false
set_option linter.style.longLine false
set_option linter.internalConstructors false
set_option maxHeartbeats 1000000
set_option maxRecDepth 2048
noncomputable section

namespace extract_packed

/-- Concrete model for slice `Iterator::all`, aliasing the existing concrete model. -/
def core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
  {T : Type _} {F : Type _} (opsfunctionFnMutFTupleSharedATBoolInst :
  core.ops.function.FnMut F T Bool) :
  core.slice.iter.Iter T → F → Result (Bool × (core.slice.iter.Iter T)) :=
  extract_bulk_replace.core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
    opsfunctionFnMutFTupleSharedATBoolInst

/-- [trit_core::bulk::TriVec]
    Source: '/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation/crates/trit-core/src/bulk.rs', lines 69:0-69:17
    Name pattern: [trit_core::bulk::TriVec]
    Visibility: public -/
@[rust_type "trit_core::bulk::TriVec"]
structure trit_core.bulk.TriVec where
  len : Std.Usize
  ones : alloc.vec.Vec Std.U64
  unknowns : Option (alloc.vec.Vec Std.U64)


/-- [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{closure}]
    Source: '/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation/crates/trit-core/src/bulk.rs', lines 408:29-408:33
    Name pattern: [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure] -/
@[reducible, rust_type
  "trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure"]
def trit_core.bulk.TriVec.replace_unknowns.closure := Unit

/-- [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{impl core::ops::function::FnMut<(&'_1 u64,), bool> for trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{closure}<'_0, '_1>}::call_mut]:
    Source: '/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation/crates/trit-core/src/bulk.rs', lines 408:29-408:33
    Name pattern: [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{core::ops::function::FnMut<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>}::call_mut] -/
@[rust_fun
  "trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{core::ops::function::FnMut<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>}::call_mut"]
def
  trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
  (c : trit_core.bulk.TriVec.replace_unknowns.closure) (tupled_args : Std.U64)
  :
  Result (Bool × trit_core.bulk.TriVec.replace_unknowns.closure)
  := do
  ok (tupled_args = 0#u64, ())

/-- [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{impl core::ops::function::FnOnce<(&'_1 u64,), bool> for trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{closure}<'_0, '_1>}::call_once]:
    Source: '/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation/crates/trit-core/src/bulk.rs', lines 408:29-408:33
    Name pattern: [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{core::ops::function::FnOnce<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>}::call_once] -/
@[rust_fun
  "trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{core::ops::function::FnOnce<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>}::call_once"]
def
  trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1U64Bool.call_once
  (c : trit_core.bulk.TriVec.replace_unknowns.closure) (i : Std.U64) :
  Result Bool
  := do
  let (b, _) ←
    trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
      () i
  ok b

/-- Trait implementation: [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{impl core::ops::function::FnOnce<(&'_1 u64,), bool> for trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{closure}<'_0, '_1>}]
    Source: '/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation/crates/trit-core/src/bulk.rs', lines 408:29-408:33
    Name pattern: [core::ops::function::FnOnce<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>] -/
@[reducible, rust_trait_impl
  "core::ops::function::FnOnce<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>"]
def
  trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1U64Bool
  : core.ops.function.FnOnce trit_core.bulk.TriVec.replace_unknowns.closure
  Std.U64 Bool := {
  call_once :=
    trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1U64Bool.call_once
}

/-- Trait implementation: [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{impl core::ops::function::FnMut<(&'_1 u64,), bool> for trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::{closure}<'_0, '_1>}]
    Source: '/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation/crates/trit-core/src/bulk.rs', lines 408:29-408:33
    Name pattern: [core::ops::function::FnMut<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>] -/
@[reducible, rust_trait_impl
  "core::ops::function::FnMut<trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns::closure<'0, '1>, (&'1 u64), bool>"]
def
  trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
  : core.ops.function.FnMut trit_core.bulk.TriVec.replace_unknowns.closure
  Std.U64 Bool := {
  FnOnceInst :=
    trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1U64Bool
  call_mut :=
    trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool.call_mut
}

/-- [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns]:
    Source: '/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation/crates/trit-core/src/bulk.rs', lines 407:4-407:52
    Name pattern: [trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns] -/
@[rust_fun "trit_core::bulk::{trit_core::bulk::TriVec}::replace_unknowns"]
def trit_core.bulk.TriVec.replace_unknowns
  (self : trit_core.bulk.TriVec) (planes : alloc.vec.Vec Std.U64) :
  Result trit_core.bulk.TriVec
  := do
  let s := alloc.vec.Vec.deref planes
  let i ← core.slice.Slice.iter s
  let (b, _) ←
    core.slice.iter.Iter.Insts.CoreIterTraitsIteratorIteratorSharedAT.all
      trit_core.bulk.TriVec.replace_unknowns.closure.Insts.CoreOpsFunctionFnMutTupleShared1U64Bool
      i ()
  let o ← if b
            then ok none
            else ok (some planes)
  if b
  then ok { self with unknowns := o }
  else ok { self with unknowns := o }


end extract_packed
