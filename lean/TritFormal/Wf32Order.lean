/-
trit-formal / Wf32Order.lean

**WF32 队列依赖次序**：`attn_core.wgsl` 的前向/反向内核和 `block/training.rs` 的训练
反向派发链都依赖「生产者先于消费者」。本模块把两个实际派发序列建模为秩函数 + 依赖表：

- `attnSeq = [scores, softmax, out, dp, dv, ds, dq, dk]`（`AttnCore::encode_forward` /
  `encode_backward` 的派发次序）；
- `trainSeq`（`Training::encode` 的 dW / LN / attention 反向链）。

证明每条依赖的秩严格小于消费者（`attn_dep_rank` / `train_dep_rank`），于是按秩排出的
派发序列里依赖一定先出现（`deps_before`）。负向定理：把 `ds` 提到 `dp` 之前（或把
`dw3` 提到 `mse` 之前）就违反依赖；加固后的通用定理 `ordered_deps_before` 说明
「秩有序 ⇒ 位置有序」的充分条件。 -/
import Init.Omega

namespace Wf32Order

/-- 通用：依赖表 + 秩函数有序 = 每条依赖秩小于消费者。 -/
def Ordered {α : Type} (rank : α → Nat) (deps : α → List α) : Prop :=
  ∀ o d, d ∈ deps o → rank d < rank o

/-- **加固后（通用）**：若派发序列的每个元素位置等于秩，且依赖表按秩有序，
则任意依赖在序列中的位置都严格早于消费者。 -/
theorem ordered_deps_before {α : Type} [BEq α] (seq : List α) (rank : α → Nat)
    (deps : α → List α) (hpos : ∀ o ∈ seq, seq.idxOf o = rank o)
    (hord : Ordered rank deps) (o d : α) (ho : o ∈ seq) (hdm : d ∈ seq)
    (hd : d ∈ deps o) : seq.idxOf d < seq.idxOf o := by
  rw [hpos d hdm, hpos o ho]
  exact hord o d hd

/-- Attention 内核（与 `attn_core.wgsl` 入口同名）。 -/
inductive AttnOp
  | scores | softmax | out | dp | dv | ds | dq | dk
  deriving DecidableEq, Repr

/-- 派发次序：前向 3 个，然后反向 `dp → dv → ds → dq → dk`。 -/
def attnSeq : List AttnOp :=
  [.scores, .softmax, .out, .dp, .dv, .ds, .dq, .dk]

def attnRank : AttnOp → Nat
  | .scores => 0 | .softmax => 1 | .out => 2 | .dp => 3 | .dv => 4
  | .ds => 5 | .dq => 6 | .dk => 7

/-- 依赖表：一行写完的 attention 数据流（`out` 之后才能有 `dp/dv`，`ds` 依赖 `dp`，
`dq/dk` 依赖 `ds`）。 -/
def attnDeps : AttnOp → List AttnOp
  | .scores => []
  | .softmax => [.scores]
  | .out => [.softmax]
  | .dp => [.out]
  | .dv => [.out]
  | .ds => [.dp, .out]
  | .dq => [.ds]
  | .dk => [.ds]

theorem attn_dep_rank : ∀ (o d : AttnOp), d ∈ attnDeps o → attnRank d < attnRank o := by
  intro o d h
  cases o with
  | scores => simp [attnDeps] at h
  | softmax => simp [attnDeps] at h; rw [h]; decide
  | out => simp [attnDeps] at h; rw [h]; decide
  | dp => simp [attnDeps] at h; rw [h]; decide
  | dv => simp [attnDeps] at h; rw [h]; decide
  | ds => simp [attnDeps] at h; rcases h with rfl | rfl <;> decide
  | dq => simp [attnDeps] at h; rw [h]; decide
  | dk => simp [attnDeps] at h; rw [h]; decide

theorem attn_pos_eq_rank : ∀ (o : AttnOp), attnSeq.idxOf o = attnRank o := by
  intro o
  cases o <;> decide

theorem attn_deps_before (o d : AttnOp) (h : d ∈ attnDeps o) :
    attnSeq.idxOf d < attnSeq.idxOf o := by
  rw [attn_pos_eq_rank, attn_pos_eq_rank]
  exact attn_dep_rank o d h

/-- 训练反向派发链（`Training::encode` 的拓扑序）。 -/
inductive TrainOp
  | fwd | mse | dw3 | dw1 | ln2b | dwo | attnb | dwq | dwk | dwv | ln1b
  deriving DecidableEq, Repr

def trainSeq : List TrainOp :=
  [.fwd, .mse, .dw3, .dw1, .ln2b, .dwo, .attnb, .dwq, .dwk, .dwv, .ln1b]

def trainRank : TrainOp → Nat
  | .fwd => 0 | .mse => 1 | .dw3 => 2 | .dw1 => 3 | .ln2b => 4 | .dwo => 5
  | .attnb => 6 | .dwq => 7 | .dwk => 8 | .dwv => 9 | .ln1b => 10

def trainDeps : TrainOp → List TrainOp
  | .fwd => []
  | .mse => [.fwd]
  | .dw3 => [.mse]
  | .dw1 => [.dw3]
  | .ln2b => [.dw1]
  | .dwo => [.ln2b]
  | .attnb => [.dwo]
  | .dwq => [.attnb]
  | .dwk => [.attnb]
  | .dwv => [.attnb]
  | .ln1b => [.dwq, .dwk, .dwv]

theorem train_dep_rank : ∀ (o d : TrainOp), d ∈ trainDeps o → trainRank d < trainRank o := by
  intro o d h
  cases o with
  | fwd => simp [trainDeps] at h
  | mse => simp [trainDeps] at h; rw [h]; decide
  | dw3 => simp [trainDeps] at h; rw [h]; decide
  | dw1 => simp [trainDeps] at h; rw [h]; decide
  | ln2b => simp [trainDeps] at h; rw [h]; decide
  | dwo => simp [trainDeps] at h; rw [h]; decide
  | attnb => simp [trainDeps] at h; rw [h]; decide
  | dwq => simp [trainDeps] at h; rw [h]; decide
  | dwk => simp [trainDeps] at h; rw [h]; decide
  | dwv => simp [trainDeps] at h; rw [h]; decide
  | ln1b => simp [trainDeps] at h; rcases h with rfl | rfl | rfl <;> decide

theorem train_pos_eq_rank : ∀ (o : TrainOp), trainSeq.idxOf o = trainRank o := by
  intro o
  cases o <;> decide

theorem train_deps_before (o d : TrainOp) (h : d ∈ trainDeps o) :
    trainSeq.idxOf d < trainSeq.idxOf o := by
  rw [train_pos_eq_rank, train_pos_eq_rank]
  exact train_dep_rank o d h

theorem attn_seq_ordered : Ordered attnRank attnDeps := attn_dep_rank

theorem train_seq_ordered : Ordered trainRank trainDeps := train_dep_rank

-- @proof-triple positive: attn_deps_before
-- @proof-triple negative: swapped_order_violates
-- @proof-triple hardened: ordered_deps_before

/-- **负向定理**：把 `ds` 提到 `dp` 之前（或 `dw3` 提到 `mse` 之前）必然违反依赖次序 ——
两个错误顺序里消费者都排在了生产者前面。 -/
theorem swapped_order_violates :
    ¬ (attnRank AttnOp.ds < attnRank AttnOp.dp) ∧
    ¬ (trainRank TrainOp.dw3 < trainRank TrainOp.mse) := by
  decide

end Wf32Order