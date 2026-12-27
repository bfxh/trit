/-
trit-formal / MachinesRefines.lean

`trit-machines` 实验机器核心纯函数的隔离 refinement 模型：
- `vm`：三值栈机算子与无跳转直线程序的求值；
- `ca`：规则编号三进制展开与元胞单步（含边界 `F`）；
- `graded`：投票、合成、分块与 Heun 强化权重；
- `snn`：泄漏/发放门限、续跑状态对齐与稀疏度分母守卫。

NTVM-1 的文本汇编/反汇编（`native/text.rs`）与 CLI 薄包装（`native_cli.rs`）
仍不在本文件的定理模型内；它们作为核心指令集/编解码的格式与 IO 层纳入
`.github/lean-scope.txt` 证明域（改动必须触发 Lean 全量验证、native 黄金向量
对齐与 Rust 测试），核心语义仍由 `NativeMachine` / `NativeCodec` /
`NativeVectors` 形式化。
-/
import TritFormal.Trit
import TritFormal.K3
import Init.Omega
import Init.Data.List.Lemmas
import Init.Data.List.Range

namespace TritFormal.MachinesRefines

open TritFormal

/-- 默认值查表，越界返回 `d`。 -/
def listAt {α : Type} : List α → Nat → α → α
  | [], _, d => d
  | x :: _, 0, _ => x
  | _ :: xs, n + 1, d => listAt xs n d

/-! ## 三值栈机 `vm.rs` -/

/-- `vm::Not`。 -/
def vmNot : Ternary → Ternary
  | .False => .True
  | .True => .False
  | .Unknown => .Unknown

/-- `vm::and`。 -/
def vmAnd : Ternary → Ternary → Ternary
  | .False, _ => .False
  | _, .False => .False
  | .True, .True => .True
  | _, _ => .Unknown

/-- `vm::or`。 -/
def vmOr : Ternary → Ternary → Ternary
  | .True, _ => .True
  | _, .True => .True
  | .False, .False => .False
  | _, _ => .Unknown

/-- `vm::xor`。 -/
def vmXor : Ternary → Ternary → Ternary
  | .Unknown, _ => .Unknown
  | _, .Unknown => .Unknown
  | .True, .True => .False
  | .False, .False => .False
  | _, _ => .True

/-- 栈机指令。 -/
inductive VmOp where
  | push (value : Ternary)
  | dup
  | vnot
  | band
  | bor
  | bxor
  | halt
  deriving DecidableEq

/-- 单条非跳转指令对栈的作用（栈顶在表头，镜像 Rust 的 `Vec::pop`）。 -/
def vmStepOp (op : VmOp) (stack : List Ternary) : Option (List Ternary) :=
  match op, stack with
  | .push value, _ => some (value :: stack)
  | .dup, value :: _ => some (value :: value :: stack)
  | .vnot, a :: rest => some (vmNot a :: rest)
  | .band, b :: a :: rest => some (vmAnd a b :: rest)
  | .bor, b :: a :: rest => some (vmOr a b :: rest)
  | .bxor, b :: a :: rest => some (vmXor a b :: rest)
  | .halt, _ => some stack
  | _, _ => none

/-- 无跳转直线程序的求值。 -/
def vmStraight (program : List VmOp) (stack : List Ternary) : Option (List Ternary) :=
  match program with
  | [] => some stack
  | op :: rest =>
      match vmStepOp op stack with
      | none => none
      | some next => vmStraight rest next

theorem vmNot_refines (a : Ternary) : vmNot a = Ternary.knot a := by
  cases a <;> rfl

theorem vmAnd_refines (a b : Ternary) : vmAnd a b = K3.kand a b := by
  cases a <;> cases b <;> rfl

theorem vmOr_refines (a b : Ternary) : vmOr a b = K3.kor a b := by
  cases a <;> cases b <;> rfl

theorem vmXor_refines (a b : Ternary) : vmXor a b = K3.kxor a b := by
  cases a <;> cases b <;> rfl

theorem vmStraight_and (a b : Ternary) :
    vmStraight [.push a, .push b, .band, .halt] [] = some [vmAnd a b] := by
  simp [vmStraight, vmStepOp]

theorem vmStraight_not (a : Ternary) :
    vmStraight [.push a, .vnot, .halt] [] = some [vmNot a] := by
  simp [vmStraight, vmStepOp]

/-! ## 三值元胞自动机 `ca.rs` -/

/-- `ca::rule::offset`：`F=0, X=1, T=2`。 -/
def caOffset : Ternary → Nat
  | .False => 0
  | .Unknown => 1
  | .True => 2

/-- 单个三进制位解码。 -/
def caDigit (d : Nat) : Ternary :=
  match d % 3 with
  | 0 => .False
  | 1 => .Unknown
  | _ => .True

/-- 低位对应 `sum = 0` 的 3 进制展开。 -/
def caDigits (rest : Nat) : Nat → List Ternary
  | 0 => []
  | n + 1 => caDigit rest :: caDigits (rest / 3) n

/-- `Rule::from_index`：只接受 `0..2187`。 -/
def caRuleFromIndex (index : Nat) : Option (List Ternary) :=
  if index < 2187 then some (caDigits index 7) else none

theorem caDigits_length (rest n : Nat) : (caDigits rest n).length = n := by
  induction n generalizing rest with
  | zero => rfl
  | succ k ih => simp [caDigits, ih]

theorem caRuleFromIndex_length (index : Nat) (h : index < 2187) :
    ∃ digits, caRuleFromIndex index = some digits ∧ digits.length = 7 := by
  refine ⟨caDigits index 7, ?_, caDigits_length index 7⟩
  simp [caRuleFromIndex, h]

theorem caRuleFromIndex_reject (index : Nat) (h : 2187 ≤ index) :
    caRuleFromIndex index = none := by
  simp [caRuleFromIndex, Nat.not_lt.mpr h]

/-- `ca::step` 的边界取值：左右越界按 `F`。 -/
def caNeighbor (cells : List Ternary) (i : Nat) : Nat × Nat × Nat :=
  (caOffset (if i = 0 then Ternary.False else listAt cells (i - 1) Ternary.False),
   caOffset (listAt cells i Ternary.False),
   caOffset (if i + 1 >= cells.length then Ternary.False
             else listAt cells (i + 1) Ternary.False))

/-- 单步演化，规则表按邻域和查表。 -/
def caStepAt (table cells : List Ternary) (i : Nat) : Ternary :=
  listAt table ((caNeighbor cells i).1 + (caNeighbor cells i).2.1 +
    (caNeighbor cells i).2.2) Ternary.False

def caStep (table cells : List Ternary) : List Ternary :=
  (List.range cells.length).map (caStepAt table cells)

theorem caStep_length (table cells : List Ternary) :
    (caStep table cells).length = cells.length := by
  simp only [caStep, List.length_map, List.length_range]

/-! ## 分级回路 `graded.rs` -/

/-- `graded::vote`：正票多 `T`、负票多 `F`、平票 `U`。 -/
def gradedVote (plus minus : Int) : Ternary :=
  if plus > minus then .True else if minus > plus then .False else .Unknown

/-- `graded::majority`：对一组票计数后复用 `vote`。 -/
def gradedMajority (votes : List Ternary) : Ternary :=
  gradedVote (votes.countP (fun v => v == .True))
    (votes.countP (fun v => v == .False))

/-- `graded::block_of`：`neuron * seeds / size`。 -/
def gradedBlockOf (neuron size seeds : Nat) : Nat :=
  neuron * seeds / size

/-- `i32::signum` 的三值符号。 -/
def signum (x : Int) : Int :=
  if x > 0 then 1 else if x < 0 then -1 else 0

/-- `graded::reinforce` 只补空连接，非空连接保持不变。 -/
def gradedReinforceWeight (current sourcePolarity listenerPolarity : Int) : Int :=
  if current = 0 then signum sourcePolarity * signum listenerPolarity else current

theorem gradedVote_tie (x : Int) : gradedVote x x = .Unknown := by
  unfold gradedVote
  rw [if_neg (by omega), if_neg (by omega)]

theorem gradedVote_pos {plus minus : Int} (h : plus > minus) :
    gradedVote plus minus = .True := by
  unfold gradedVote
  rw [if_pos h]

theorem gradedVote_neg {plus minus : Int} (h : minus > plus) :
    gradedVote plus minus = .False := by
  unfold gradedVote
  rw [if_neg (by omega), if_pos h]

theorem gradedMajority_nil : gradedMajority [] = .Unknown := by
  decide

theorem gradedReinforceWeight_keeps_nonzero (current source listener : Int)
    (h : current ≠ 0) :
    gradedReinforceWeight current source listener = current := by
  simp [gradedReinforceWeight, h]

/-! ## 脉冲网络 `snn.rs` 与 `snn/stats.rs` -/

/-- 泄漏一步：整数膜电位乘 `decay_num / decay_den`，按 Rust 截断除法。 -/
def snnLeak (membrane decayNum decayDen : Int) : Int :=
  (membrane * decayNum) / decayDen

/-- 电位越过 ±threshold 的发放结果。 -/
def snnSpike (potential threshold : Int) : Int :=
  if potential >= threshold then 1
  else if potential <= -threshold then -1
  else 0

/-- `snn::sized`：不足补 `default`，超出截断。 -/
def snnSized {α : Type} [Inhabited α] : List α → Nat → List α
  | _, 0 => []
  | [], n + 1 => default :: snnSized [] n
  | x :: xs, n + 1 => x :: snnSized xs n

/-- `Stats::spikes_per_neuron_tick` 的零分母守卫：分母为 `neurons * ticks`。 -/
def snnDenominator (neurons ticks : Nat) : Nat :=
  if neurons = 0 ∨ ticks = 0 then 0 else neurons * ticks

theorem snnSpike_threshold {threshold : Int} (_h : 0 < threshold) :
    snnSpike threshold threshold = 1 := by
  simp [snnSpike]

theorem snnSpike_neg_threshold {threshold : Int} (h : 0 < threshold) :
    snnSpike (-threshold) threshold = -1 := by
  unfold snnSpike
  rw [if_neg (by omega), if_pos (by omega)]

theorem snnSpike_below {potential threshold : Int}
    (hlow : -threshold < potential) (hhigh : potential < threshold) :
    snnSpike potential threshold = 0 := by
  unfold snnSpike
  rw [if_neg (by omega), if_neg (by omega)]

theorem snnSized_length {α : Type} [Inhabited α] (source : List α) (size : Nat) :
    (snnSized source size).length = size := by
  induction source generalizing size with
  | nil =>
      induction size with
      | zero => rfl
      | succ n ih => simp [snnSized, ih]
  | cons x xs ih =>
      cases size with
      | zero => rfl
      | succ n => simp [snnSized, ih n]

theorem snnDenominator_zero {neurons ticks : Nat}
    (h : neurons = 0 ∨ ticks = 0) : snnDenominator neurons ticks = 0 := by
  simp [snnDenominator, h]

theorem snnDenominator_pos {neurons ticks : Nat}
    (hn : neurons ≠ 0) (ht : ticks ≠ 0) : 0 < snnDenominator neurons ticks := by
  simp [snnDenominator, hn, ht, Nat.mul_pos (Nat.pos_of_ne_zero hn) (Nat.pos_of_ne_zero ht)]

/-! ## 三件套锚点 -/

theorem machines_positive :
    vmXor .True .False = .True ∧ gradedVote 3 1 = .True := by
  decide

theorem machines_negative :
    vmAnd .True .Unknown ≠ .True ∧ gradedVote 1 1 ≠ .True := by
  decide

theorem machines_refines :
    (∀ a b : Ternary, vmAnd a b = K3.kand a b) ∧
    (∀ a b : Ternary, vmOr a b = K3.kor a b) ∧
    (∀ a b : Ternary, vmXor a b = K3.kxor a b) ∧
    (∀ table cells : List Ternary, (caStep table cells).length = cells.length) ∧
    (∀ (source : List Nat) (size : Nat), (snnSized source size).length = size) := by
  refine ⟨vmAnd_refines, vmOr_refines, vmXor_refines, ?_, ?_⟩
  · intro table cells
    exact caStep_length table cells
  · intro source size
    exact snnSized_length source size

-- @proof-triple positive: machines_positive
-- @proof-triple negative: machines_negative
-- @proof-triple hardened: machines_refines

end TritFormal.MachinesRefines
