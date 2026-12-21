import TritFormal.Balanced
import TritFormal.TritLinear

/-!
TritFormal / NativeMachine.lean

**NTVM-1 原生三值向量执行模型**（对应 `crates/trit-machines/src/native/`）：
81-lane 平衡三值寄存器（`3^4`）、9 个寄存器（`3^2`）、243 字内存
（`3^5`）、K3 逻辑 / `F₃` 算术 / `DOT3` / `SUM3` 与 `BR3` 三路分支。

已证：
- `neg_eq_notK`：平衡三进制取负与 K3 `NOT` 是同一个原生操作；
- `add3_assoc` / `mul3_add3_distrib_left`：原生 `F₃` ALU 是交换环；
- `wordDot_eq_weighted` / `wordDot_compress`：`DOT3` 的双平面语义
  等于 `F₃` 加权线性式；
- `native_dot_separation`：一条原生 `DOT3` 指令即可得到任意满支撑
  `F₃` 线性式；二进制位查询侧仍受 `TritLinear.weighted_separation`
  的精确下界约束（自适应 `n+1`、固定 `2n`）。
- 边界：这里建模的是指令集语义与 `F₃` 查询分离，不建模二进制宿主机
  上的模拟耗时；Rust 侧的实测读数见 `docs/research/TRIT-NATIVE-MACHINE.md`。
-/

namespace TritFormal.NativeMachine

open TritFormal.TritParity

/-! ## 三值数字与原生 ALU -/

/-- 平衡三值数字 / K3 真值：`neg = -1 = False`，`zero = 0 = Unknown`，
`pos = +1 = True`。 -/
inductive Trit
  | neg
  | zero
  | pos
  deriving DecidableEq, Repr

/-- 映射到 `F₃` 标准位：`neg = 2`、`zero = 0`、`pos = 1`。 -/
def toD : Trit → D
  | .neg => 2
  | .zero => 0
  | .pos => 1

/-- 从 `F₃` 标准位还原三值数字。 -/
def fromD (d : D) : Trit :=
  if d = 0 then .zero else if d = 1 then .pos else .neg

theorem toD_fromD : ∀ d : D, toD (fromD d) = d := by decide
theorem fromD_toD : ∀ a : Trit, fromD (toD a) = a := by
  intro a; cases a <;> rfl

/-- K3 `NOT`。 -/
def notK : Trit → Trit
  | .neg => .pos
  | .zero => .zero
  | .pos => .neg

/-- 平衡三进制取负。 -/
def neg : Trit → Trit
  | .neg => .pos
  | .zero => .zero
  | .pos => .neg

/-- K3 合取。 -/
def andK : Trit → Trit → Trit
  | .neg, _ => .neg
  | _, .neg => .neg
  | .pos, .pos => .pos
  | _, _ => .zero

/-- K3 析取。 -/
def orK : Trit → Trit → Trit
  | .pos, _ => .pos
  | _, .pos => .pos
  | .neg, .neg => .neg
  | _, _ => .zero

/-- K3 经典异或：任一 `Unknown` 则 `Unknown`。 -/
def xorK : Trit → Trit → Trit
  | .zero, _ => .zero
  | _, .zero => .zero
  | .pos, .pos => .neg
  | .neg, .neg => .neg
  | _, _ => .pos

/-- `F₃` 逐位加法。 -/
def add3 : Trit → Trit → Trit
  | .neg, .neg => .pos
  | .neg, .zero => .neg
  | .neg, .pos => .zero
  | .zero, .neg => .neg
  | .zero, .zero => .zero
  | .zero, .pos => .pos
  | .pos, .neg => .zero
  | .pos, .zero => .pos
  | .pos, .pos => .neg

/-- `F₃` 逐位乘法。 -/
def mul3 : Trit → Trit → Trit
  | .neg, .neg => .pos
  | .neg, .zero => .zero
  | .neg, .pos => .neg
  | .zero, _ => .zero
  | .pos, .neg => .neg
  | .pos, .zero => .zero
  | .pos, .pos => .pos

theorem neg_eq_notK : ∀ a, neg a = notK a := by
  intro a; cases a <;> rfl
theorem neg_involutive : ∀ a, neg (neg a) = a := by
  intro a; cases a <;> rfl

theorem zero_ne_pos : (Trit.zero : Trit) ≠ .pos := by
  decide
theorem add3_assoc : ∀ a b c, add3 (add3 a b) c = add3 a (add3 b c) := by
  intro a b c; cases a <;> cases b <;> cases c <;> rfl
theorem add3_comm : ∀ a b, add3 a b = add3 b a := by
  intro a b; cases a <;> cases b <;> rfl
theorem add3_zero : ∀ a, add3 a .zero = a := by
  intro a; cases a <;> rfl
theorem add3_neg : ∀ a, add3 a (neg a) = .zero := by
  intro a; cases a <;> rfl
theorem mul3_add3_distrib_left :
    ∀ a b c, mul3 a (add3 b c) = add3 (mul3 a b) (mul3 a c) := by
  intro a b c; cases a <;> cases b <;> cases c <;> rfl

theorem toD_add3 : ∀ a b, toD (add3 a b) = toD a + toD b := by
  intro a b; cases a <;> cases b <;> decide
theorem toD_mul3 : ∀ a b, toD (mul3 a b) = toD a * toD b := by
  intro a b; cases a <;> cases b <;> decide

theorem nonzero_of_ne_zero : ∀ d : D, d ≠ 0 → Linear.Nonzero d := by
  intro d h
  have hd := (by decide : ∀ i : D, i = 0 ∨ i = 1 ∨ i = 2) d
  rcases hd with rfl | rfl | rfl
  · exact absurd rfl h
  · exact Or.inl rfl
  · exact Or.inr rfl

/-! ## 向量字与原生指令 -/

/-- `n`-lane 三值向量字；Rust 侧固定 `n = 81`。 -/
abbrev Word (n : Nat) := Fin n → Trit

def vNeg {n : Nat} (w : Word n) : Word n := fun i => neg (w i)
def vAnd {n : Nat} (a b : Word n) : Word n := fun i => andK (a i) (b i)
def vOr {n : Nat} (a b : Word n) : Word n := fun i => orK (a i) (b i)
def vXor {n : Nat} (a b : Word n) : Word n := fun i => xorK (a i) (b i)
def vAdd3 {n : Nat} (a b : Word n) : Word n := fun i => add3 (a i) (b i)
def vMul3 {n : Nat} (a b : Word n) : Word n := fun i => mul3 (a i) (b i)

theorem vNeg_lane {n : Nat} (w : Word n) (i : Fin n) : vNeg w i = neg (w i) := rfl
theorem vAnd_lane {n : Nat} (a b : Word n) (i : Fin n) :
    vAnd a b i = andK (a i) (b i) := rfl
theorem vAdd3_lane {n : Nat} (a b : Word n) (i : Fin n) :
    vAdd3 a b i = add3 (a i) (b i) := rfl

/-- `F₃` 全 lane 求和。 -/
def wordSum {n : Nat} (w : Word n) : D := total (m := n) (fun i => toD (w i))

/-- `F₃` 双向量点积（`DOT3` 指令的数学语义）。 -/
def wordDot {n : Nat} (u v : Word n) : D :=
  total (m := n) (fun i => toD (mul3 (u i) (v i)))

theorem wordDot_eq_weighted {n : Nat} (u v : Word n) :
    wordDot u v = Linear.weighted (fun i => toD (u i)) (fun i => toD (v i)) := by
  simp only [wordDot, Linear.weighted, ternary]
  exact congrArg (total (m := n)) (funext fun i => toD_mul3 (u i) (v i))

theorem wordDot_compress {n : Nat} (w : Word n) (x : Row n) :
    wordDot w (fun i => fromD (x i)) =
      Linear.weighted (fun i => toD (w i)) x := by
  rw [wordDot_eq_weighted]
  apply congrArg (total (m := n))
  funext i
  dsimp only
  rw [toD_fromD]

/-- NTVM-1 指令（与 Rust `native::Op` 一一对应）。 -/
inductive Instr where
  | load (dst : Fin 9) (addr : Fin 243)
  | store (src : Fin 9) (addr : Fin 243)
  | splat (dst : Fin 9) (value : Trit)
  | neg (dst src : Fin 9)
  | band (dst a b : Fin 9)
  | bor (dst a b : Fin 9)
  | bxor (dst a b : Fin 9)
  | add3 (dst a b : Fin 9)
  | mul3 (dst a b : Fin 9)
  | dot3 (dst a b : Fin 9)
  | sum3 (dst src : Fin 9)
  | br3 (onNeg onZero onPos : Nat)
  | jmp (target : Nat)
  | halt

structure State (n : Nat) where
  regs : Fin 9 → Word n
  mem : Fin 243 → Word n
  pc : Nat
  flag : Trit
  halted : Bool

def setReg {n : Nat} (regs : Fin 9 → Word n) (i : Fin 9) (v : Word n) :
    Fin 9 → Word n :=
  fun j => if j = i then v else regs j

def fetch : List Instr → Nat → Option Instr
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, k + 1 => fetch xs k

/-- 小步语义；`BR3` 按 `flag` 选三目标之一。 -/
def step {n : Nat} (prog : List Instr) (s : State n) : State n :=
  if s.halted then s
  else
    match fetch prog s.pc with
    | none => { s with halted := true }
    | some ins =>
      match ins with
      | Instr.load dst addr =>
        { s with regs := setReg s.regs dst (s.mem addr), pc := s.pc + 1 }
      | Instr.store src addr =>
        { s with mem := fun i => if i = addr then s.regs src else s.mem i,
                 pc := s.pc + 1 }
      | Instr.splat dst value =>
        { s with regs := setReg s.regs dst (fun _ => value), pc := s.pc + 1 }
      | Instr.neg dst src =>
        { s with regs := setReg s.regs dst (vNeg (s.regs src)), pc := s.pc + 1 }
      | Instr.band dst a b =>
        { s with regs := setReg s.regs dst (vAnd (s.regs a) (s.regs b)),
                 pc := s.pc + 1 }
      | Instr.bor dst a b =>
        { s with regs := setReg s.regs dst (vOr (s.regs a) (s.regs b)),
                 pc := s.pc + 1 }
      | Instr.bxor dst a b =>
        { s with regs := setReg s.regs dst (vXor (s.regs a) (s.regs b)),
                 pc := s.pc + 1 }
      | Instr.add3 dst a b =>
        { s with regs := setReg s.regs dst (vAdd3 (s.regs a) (s.regs b)),
                 pc := s.pc + 1 }
      | Instr.mul3 dst a b =>
        { s with regs := setReg s.regs dst (vMul3 (s.regs a) (s.regs b)),
                 pc := s.pc + 1 }
      | Instr.dot3 dst a b =>
        let r := fromD (wordDot (s.regs a) (s.regs b))
        { s with regs := setReg s.regs dst (fun _ => r), flag := r,
                 pc := s.pc + 1 }
      | Instr.sum3 dst src =>
        let r := fromD (wordSum (s.regs src))
        { s with regs := setReg s.regs dst (fun _ => r), flag := r,
                 pc := s.pc + 1 }
      | Instr.br3 a b c =>
        { s with pc := match s.flag with
                          | .neg => a | .zero => b | .pos => c }
      | Instr.jmp target => { s with pc := target }
      | Instr.halt => { s with halted := true }

def runFuel {n : Nat} (prog : List Instr) : Nat → State n → State n
  | 0, s => s
  | k + 1, s => if s.halted then s else runFuel prog k (step prog s)

theorem br3_exhaustive : ∀ t : Trit, t = .neg ∨ t = .zero ∨ t = .pos := by
  intro t; cases t <;> simp

/-- 最小的端到端程序：`LOAD r0,0; LOAD r1,1; DOT3 r2,r0,r1; HALT`。 -/
def dotProgram : List Instr :=
  [ .load ⟨0, by decide⟩ ⟨0, by decide⟩
  , .load ⟨1, by decide⟩ ⟨1, by decide⟩
  , .dot3 ⟨2, by decide⟩ ⟨0, by decide⟩ ⟨1, by decide⟩
  , .halt ]

def initDot {n : Nat} (w v : Word n) : State n :=
  { regs := fun _ => fun _ => .zero
  , mem := fun i => if i = 0 then w else if i = 1 then v else fun _ => .zero
  , pc := 0
  , flag := .zero
  , halted := false }

theorem dotProgram_correct {n : Nat} (w v : Word n) :
    let s := runFuel dotProgram 4 (initDot w v)
    s.halted = true ∧ s.flag = fromD (wordDot w v) ∧
      s.regs ⟨2, by decide⟩ = (fun _ => fromD (wordDot w v)) := by
  simp [runFuel, step, fetch, dotProgram, initDot, setReg]

/-! ## 原生 `DOT3` 与二进制位查询的分离 -/

/-- 一条原生 `DOT3` 指令得到任意满支撑 `F₃` 线性式；二进制位查询侧
无论自适应决策树还是固定 XOR 草图，都仍受
`TritLinear.weighted_separation` 的精确下界。 -/
theorem native_dot_separation {n : Nat} (hn : 0 < n) (w : Word n)
    (hw : ∀ i, toD (w i) ≠ 0) :
    (∃ t : Tree n, t.depth = n + 1 ∧
      ∀ x : Row n, t.run x = wordDot w (fun i => fromD (x i))) ∧
    (∀ t : Tree n,
      (∀ x : Row n, t.run x = wordDot w (fun i => fromD (x i))) →
      n + 1 ≤ t.depth) ∧
    (∀ m (qs : Sketch.Query n m) (g : Sketch.Bits m → D),
      (∀ x : Row n, g (Sketch.answers qs x) = wordDot w (fun i => fromD (x i))) →
      n + n ≤ m) := by
  have hnonzero : ∀ i, Linear.Nonzero (toD (w i)) :=
    fun i => nonzero_of_ne_zero (toD (w i)) (hw i)
  obtain ⟨⟨t, hdepth, hrun⟩, hlower, _hread, hfixed⟩ :=
    Linear.weighted_separation hn hnonzero
  have hfun : ∀ x : Row n,
      wordDot w (fun i => fromD (x i)) = Linear.weighted (fun i => toD (w i)) x :=
    fun x => wordDot_compress w x
  refine ⟨⟨t, hdepth, ?_⟩, ?_, ?_⟩
  · intro x
    rw [hfun]
    exact hrun x
  · intro t' ht'
    apply hlower t'
    intro x
    rw [← hfun x]
    exact ht' x
  · intro m qs g hg
    apply hfixed m qs g
    intro x
    rw [← hfun x]
    exact hg x

end TritFormal.NativeMachine

-- @proof-triple positive: dotProgram_correct
-- @proof-triple negative: zero_ne_pos
-- @proof-triple hardened: native_dot_separation