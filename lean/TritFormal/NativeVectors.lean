/-
TritFormal / NativeVectors.lean

**自动生成**：由 `crates/trit-machines/examples/native_vectors.rs`
产出，并由 `scripts/native_lean_align.py` 逐字核对；不要手改。
-/

import TritFormal.NativeCodec

namespace TritFormal.NativeVectors

open TritFormal.NativeMachine
open TritFormal.NativeCodec

set_option maxRecDepth 20000

def wordOf (xs : List Trit) : Word 81 := fun i => xs.getD i.val .zero

def emptyState : State 81 :=
  { regs := fun _ => fun _ => .zero
  , mem := fun _ => fun _ => .zero
  , pc := 0, flag := .zero, steps := 0, status := .running }

def goldenPrograms : List (List Instr) :=
  [ [Instr.load ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.load ⟨1, by decide⟩ ⟨1, by decide⟩, Instr.store ⟨1, by decide⟩ ⟨2, by decide⟩, Instr.splat ⟨2, by decide⟩ .pos, Instr.neg ⟨3, by decide⟩ ⟨0, by decide⟩, Instr.band ⟨4, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.bor ⟨5, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.bxor ⟨6, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.add3 ⟨7, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.mul3 ⟨8, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.dot3 ⟨2, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.sum3 ⟨3, by decide⟩ ⟨0, by decide⟩, Instr.br3 ⟨0, by decide⟩ ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.jmp ⟨0, by decide⟩, Instr.halt]
  , [Instr.load ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.load ⟨1, by decide⟩ ⟨1, by decide⟩, Instr.dot3 ⟨2, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.halt]
  , [Instr.load ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.sum3 ⟨1, by decide⟩ ⟨0, by decide⟩, Instr.halt]
  , [Instr.load ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.load ⟨1, by decide⟩ ⟨1, by decide⟩, Instr.add3 ⟨2, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.mul3 ⟨3, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.sum3 ⟨4, by decide⟩ ⟨2, by decide⟩, Instr.dot3 ⟨5, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.halt]
  , [Instr.load ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.load ⟨1, by decide⟩ ⟨1, by decide⟩, Instr.neg ⟨2, by decide⟩ ⟨0, by decide⟩, Instr.band ⟨3, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.bor ⟨4, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.bxor ⟨5, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩, Instr.store ⟨5, by decide⟩ ⟨2, by decide⟩, Instr.halt]
  , [Instr.load ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.sum3 ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.br3 ⟨3, by decide⟩ ⟨5, by decide⟩ ⟨7, by decide⟩, Instr.splat ⟨1, by decide⟩ .pos, Instr.halt, Instr.splat ⟨1, by decide⟩ .zero, Instr.halt, Instr.splat ⟨1, by decide⟩ .neg, Instr.halt]
  , [Instr.jmp ⟨0, by decide⟩]
  ]

def goldenBytes : List (List Nat) :=
  [ [0, 0, 27, 1, 28, 2, 56, 2, 84, 0, 112, 9, 140, 9, 168, 9, 196, 9, 224, 9, 63, 9, 91, 0, 11, 0, 0, 0, 12, 0, 13, 0]
  , [0, 0, 27, 1, 63, 9, 13, 0]
  , [0, 0, 37, 0, 13, 0]
  , [0, 0, 27, 1, 61, 9, 89, 9, 118, 2, 144, 9, 13, 0]
  , [0, 0, 27, 1, 57, 0, 85, 9, 113, 9, 141, 9, 136, 2, 13, 0]
  , [0, 0, 10, 0, 11, 3, 5, 7, 29, 2, 13, 0, 29, 1, 13, 0, 29, 0, 13, 0]
  , [12, 0]
  ]

theorem encode_vectors_agree :
    goldenPrograms.map encodeProg = goldenBytes := by decide

theorem decode_vectors_agree :
    goldenPrograms.map (fun p => decode (encodeProg p)) = goldenPrograms.map some := by
  decide

def inputWList : List Trit := [.pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero, .pos, .neg, .zero]

def inputVList : List Trit := [.pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg, .pos, .zero, .neg]

def inputW : Word 81 := wordOf inputWList

def inputV : Word 81 := wordOf inputVList

theorem runtime_dot_agree :
    let s := run dotProgram 4 (initDot inputW inputV)
    s.status = .halted ∧ s.steps = 4 ∧ s.flag = .zero := by decide

theorem runtime_sum_agree :
    let s := run sumProgram 3 (initDot inputW inputV)
    s.status = .halted ∧ s.steps = 3 ∧ s.flag = .zero := by decide

theorem runtime_alu_agree :
    let s := run aluProgram 7 (initDot inputW inputV)
    s.status = .halted ∧ s.steps = 7 ∧ s.flag = .zero ∧
      s.regs ⟨2, by decide⟩ ⟨0, by decide⟩ = .neg ∧
      s.regs ⟨3, by decide⟩ ⟨0, by decide⟩ = .pos ∧
      s.regs ⟨4, by decide⟩ ⟨0, by decide⟩ = .zero ∧
      s.regs ⟨5, by decide⟩ ⟨0, by decide⟩ = .zero := by decide

theorem runtime_logic_agree :
    let s := run logicProgram 8 (initDot inputW inputV)
    s.status = .halted ∧ s.steps = 8 ∧ s.flag = .zero ∧
      s.regs ⟨2, by decide⟩ ⟨0, by decide⟩ = .neg ∧
      s.regs ⟨3, by decide⟩ ⟨0, by decide⟩ = .pos ∧
      s.regs ⟨4, by decide⟩ ⟨0, by decide⟩ = .pos ∧
      s.regs ⟨5, by decide⟩ ⟨0, by decide⟩ = .neg ∧
      s.mem ⟨2, by decide⟩ ⟨0, by decide⟩ = .neg := by decide

def branchTestProgram : List Instr := [Instr.load ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.sum3 ⟨0, by decide⟩ ⟨0, by decide⟩, Instr.br3 ⟨3, by decide⟩ ⟨5, by decide⟩ ⟨7, by decide⟩, Instr.splat ⟨1, by decide⟩ .pos, Instr.halt, Instr.splat ⟨1, by decide⟩ .zero, Instr.halt, Instr.splat ⟨1, by decide⟩ .neg, Instr.halt]

def branchNegWord : Word 81 := wordOf [.pos, .pos]

def branchZeroWord : Word 81 := wordOf []

def branchPosWord : Word 81 := wordOf [.pos]

def branchInit (m : Word 81) : State 81 :=
  { emptyState with mem := fun i => if i = 0 then m else fun _ => .zero }

theorem runtime_branch_agree :
    (let s := run branchTestProgram 8 (branchInit branchNegWord)
     s.status = .halted ∧ s.steps = 5 ∧ s.flag = .neg ∧ s.regs ⟨1, by decide⟩ ⟨0, by decide⟩ = .pos) ∧
    (let s := run branchTestProgram 8 (branchInit branchZeroWord)
     s.status = .halted ∧ s.steps = 5 ∧ s.flag = .zero ∧ s.regs ⟨1, by decide⟩ ⟨0, by decide⟩ = .zero) ∧
    (let s := run branchTestProgram 8 (branchInit branchPosWord)
     s.status = .halted ∧ s.steps = 5 ∧ s.flag = .pos ∧ s.regs ⟨1, by decide⟩ ⟨0, by decide⟩ = .neg) := by decide

theorem runtime_loop_limit_agree :
    let s := run loopProgram 3 emptyState
    s.status = .faulted .stepLimit ∧ s.steps = 3 ∧ s.pc = 0 := by decide

theorem runtime_pc_oob_agree :
    let s := run [Instr.jmp ⟨9, by decide⟩] 2 emptyState
    s.status = .faulted .pcOutOfBounds ∧ s.steps = 1 := by decide

end TritFormal.NativeVectors
