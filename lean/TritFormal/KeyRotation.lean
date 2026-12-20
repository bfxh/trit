/-
trit-formal / KeyRotation.lean

**PSK 轮换窗口状态机（模型层）**：对应 `crates/trit-immune/src/sync/keys.rs` 的
`KeyRing`（主钥签、退役钥只验不签）与 `tests/rotation_tcp.rs` 里的三段轮换。

模型
----
- `KeyId := Nat`：`key_id(key)` 的 8 字节指纹抽象（只用到相等 / 不等）。
- `Ring = { sign : KeyId, accept : List KeyId }`：`sign` 是主钥（签名只用它），
  `accept` 是验证时依次试的钥表（主钥在前、退役钥在后，对应 `KeyRing::keys()`）。
- `Verify r k`：钥 `k` 在环上就认（`KEYID` 点名后按 id 选钥，模型里就是成员关系）。
- `Talks a b`：**双向**能通帧 —— A 主钥签的帧 B 认，B 主钥签的帧 A 也认。

四阶段（对应 `KeyRing::new` / `.retire` 的三种组合，旧钥 `a`、新钥 `b`）
--------------------------------------------------------------------
- `s0 a`     = `new(a)`            主钥 a，只认 a（稳定态，旧钥）
- `s1 a b`   = `new(a).retire(b)`  主钥 a，认 {a, b}（新钥先入退役位，只验不签）
- `s2 a b`   = `new(b).retire(a)`  主钥 b，认 {b, a}（切主钥，旧钥留退役窗）
- `s3 b`     = `new(b)`            主钥 b，只认 b（关窗，旧钥被拒）

已证
----
- `wellFormed_*`：四个阶段都良构（主钥总在环上；`retire` 保良构）；
- `verify_s0/s1/s2/s3`：四阶段各自认哪些钥；`closed_rejects_old`：关窗后旧钥必被拒；
- `talks_same_stage` / `talks_adjacent`：同阶段、相邻阶段（同步/异步差一步）都互通；
- `not_talks_s0_s2` / `not_talks_s1_s3` / `not_talks_s0_s3`：**跳步就断** ——
  对端还在 s0 时己方已切 s2（跳过预置），或对端还在 s1 时己方已关窗，双向验证失败；
- `talks_stage_gap_le_one` / `not_talks_of_gap`：四阶段真值表恰是「阶段差 ≤ 1」；
- `reach_invariant`：带栅栏的状态机（每端一次只进一格，且对端至少在同一阶段才许进）
  从 `(0, 0)` 出发，任意交错都维持「阶段差 ≤ 1」；
- `reach_talks`：**窗口安全主定理** —— 栅栏协议下两端任意时刻都互通；
- `reach_progress` / `reach_final`：栅栏不会死锁，且 `(3, 3)` 可达（能走完轮换）。

边界：MAC / HMAC 与 `key_id` 的哈希性质不入模型（抽象成互异 `KeyId`）；多把退役钥、
并发多轮轮换、环文件解析（`parse_ring`）与「无 KEYID 老帧逐个试钥」不建模；这是
**模型层**，不是 Rust 实现的 refinement 证明。
-/
import Init.RCases
import Init.Omega
import Init.Data.List.Lemmas
import Init.NotationExtra

namespace TritFormal
namespace KeyRotation

/-- 密钥指纹：`key_id` 前 8 字节的抽象，只用到相等 / 不等。 -/
abbrev KeyId := Nat

/-- 密钥环：`sign` 主钥（签名只用它），`accept` 验证时接受的钥表（主钥在前、退役钥在后）。 -/
structure Ring where
  sign : KeyId
  accept : List KeyId
  deriving DecidableEq, Repr

/-- 验帧：签名帧里点名的钥在环上就认。 -/
def Verify (r : Ring) (k : KeyId) : Prop := k ∈ r.accept

/-- 良构：主钥一定在环上（`KeyRing::new` 保证；`retire` 只加不改主钥）。 -/
def WellFormed (r : Ring) : Prop := r.sign ∈ r.accept

/-- 双向互通：A 的主钥帧 B 认，B 的主钥帧 A 也认。 -/
def Talks (a b : Ring) : Prop := Verify b a.sign ∧ Verify a b.sign

/-- `KeyRing::new k`：单钥环。 -/
def fresh (k : KeyId) : Ring := { sign := k, accept := [k] }

/-- `KeyRing::retire r k`：主钥不变，`k` 进退役位（只验不签）。 -/
def retire (r : Ring) (k : KeyId) : Ring := { sign := r.sign, accept := r.accept ++ [k] }

/-- 阶段 0：`new(a)`，旧钥稳定态。 -/
def s0 (a : KeyId) : Ring := fresh a
/-- 阶段 1：`new(a).retire(b)`，预置新钥（只验不签）。 -/
def s1 (a b : KeyId) : Ring := retire (fresh a) b
/-- 阶段 2：`new(b).retire(a)`，切主钥、旧钥留退役窗。 -/
def s2 (a b : KeyId) : Ring := retire (fresh b) a
/-- 阶段 3：`new(b)`，关窗。 -/
def s3 (b : KeyId) : Ring := fresh b

/-- 按阶段号取环：0 / 1 / 2 / 3 之外的数落到关窗态（只证 `≤ 3` 用）。 -/
def stageAt (a b : KeyId) : Nat → Ring
  | 0 => s0 a
  | 1 => s1 a b
  | 2 => s2 a b
  | _ => s3 b

/-! ## 基本语义：良构与认哪些钥 -/

theorem wellFormed_fresh (k : KeyId) : WellFormed (fresh k) := by
  simp [WellFormed, fresh]

theorem wellFormed_retire {r : Ring} (hr : WellFormed r) (k : KeyId) :
    WellFormed (retire r k) := by
  simp [WellFormed, retire]
  exact Or.inl hr

theorem wellFormed_s0 (a : KeyId) : WellFormed (s0 a) := wellFormed_fresh a

theorem wellFormed_s1 (a b : KeyId) : WellFormed (s1 a b) := by
  simp [WellFormed, s1, fresh, retire]

theorem wellFormed_s2 (a b : KeyId) : WellFormed (s2 a b) := by
  simp [WellFormed, s2, fresh, retire]

theorem wellFormed_s3 (b : KeyId) : WellFormed (s3 b) := wellFormed_fresh b

theorem verify_s0 (a k : KeyId) : Verify (s0 a) k ↔ k = a := by
  simp [Verify, s0, fresh]

theorem verify_s1 (a b k : KeyId) : Verify (s1 a b) k ↔ k = a ∨ k = b := by
  simp [Verify, s1, fresh, retire]

theorem verify_s2 (a b k : KeyId) : Verify (s2 a b) k ↔ k = b ∨ k = a := by
  simp [Verify, s2, fresh, retire]

theorem verify_s3 (b k : KeyId) : Verify (s3 b) k ↔ k = b := by
  simp [Verify, s3, fresh]

/-- 关窗后旧钥必被拒（`retired_key_gone_means_old_client_is_rejected` 的模型版）。 -/
theorem closed_rejects_old {a b : KeyId} (h : a ≠ b) : ¬ Verify (s3 b) a := by
  rw [verify_s3]
  exact h

/-- 退役窗里新旧钥都认（`s1` / `s2` 的 `accept` 含两把钥）。 -/
theorem window_accepts_both (a b : KeyId) :
    Verify (s1 a b) a ∧ Verify (s1 a b) b ∧ Verify (s2 a b) a ∧ Verify (s2 a b) b := by
  simp [Verify, s1, s2, fresh, retire]

/-! ## 四阶段互通真值表 -/

theorem talks_comm {a b : Ring} : Talks a b ↔ Talks b a := by
  simp [Talks, And.comm]

theorem talks_same_s0 (a : KeyId) : Talks (s0 a) (s0 a) := by
  simp [Talks, Verify, s0, fresh]

theorem talks_same_s1 (a b : KeyId) : Talks (s1 a b) (s1 a b) := by
  simp [Talks, Verify, s1, fresh, retire]

theorem talks_same_s2 (a b : KeyId) : Talks (s2 a b) (s2 a b) := by
  simp [Talks, Verify, s2, fresh, retire]

theorem talks_same_s3 (b : KeyId) : Talks (s3 b) (s3 b) := by
  simp [Talks, Verify, s3, fresh]

/-- 阶段 0 ↔ 阶段 1：己方已预置新钥、对端还没预置（仍用旧钥签），互通。 -/
theorem talks_s0_s1 (a b : KeyId) : Talks (s0 a) (s1 a b) := by
  simp [Talks, Verify, s0, s1, fresh, retire]

/-- 阶段 1 ↔ 阶段 2：**轮换中段**（`mixed_signing_keys_converge_in_the_window` 的模型版）：
一端旧钥签、另一端新钥签，两边都认两把钥，互通。 -/
theorem talks_s1_s2 (a b : KeyId) : Talks (s1 a b) (s2 a b) := by
  simp [Talks, Verify, s1, s2, fresh, retire]

/-- 阶段 2 ↔ 阶段 3：己方已关窗、对端还在退役窗，互通。 -/
theorem talks_s2_s3 (a b : KeyId) : Talks (s2 a b) (s3 b) := by
  simp [Talks, Verify, s2, s3, fresh, retire]

/-- 跳过预置（对端还在 s0，己方直接切到 s2）：己方新钥签的帧对端不认，断。 -/
theorem not_talks_s0_s2 {a b : KeyId} (h : a ≠ b) : ¬ Talks (s0 a) (s2 a b) := by
  intro ht
  simp [Talks, Verify, s0, s2, fresh, retire] at ht
  exact h ht.symm

/-- 跳过切换（对端还在 s1 用旧钥签，己方已关窗到 s3）：旧钥帧被关窗方拒，断。 -/
theorem not_talks_s1_s3 {a b : KeyId} (h : a ≠ b) : ¬ Talks (s1 a b) (s3 b) := by
  intro ht
  simp [Talks, Verify, s1, s3, fresh, retire] at ht
  exact h ht

/-- 一步到位（s0 ↔ s3，两端同时直切且不同步）：断（`direct_switch` 反例）。 -/
theorem not_talks_s0_s3 {a b : KeyId} (h : a ≠ b) : ¬ Talks (s0 a) (s3 b) := by
  intro ht
  simp [Talks, Verify, s0, s3, fresh] at ht
  exact h ht.left

/-- 四阶段真值表的正方向：阶段差 ≤ 1 必互通（`a ≠ b`）。 -/
theorem talks_stage_gap_le_one {a b : KeyId} (_h : a ≠ b) {i j : Nat}
    (hi : i ≤ 3) (hj : j ≤ 3) (hij : i ≤ j + 1) (hji : j ≤ i + 1) :
    Talks (stageAt a b i) (stageAt a b j) := by
  have hi' : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 := by omega
  have hj' : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 := by omega
  rcases hi' with rfl | rfl | rfl | rfl <;> rcases hj' with rfl | rfl | rfl | rfl <;>
    simp [Talks, Verify, stageAt, s0, s1, s2, s3, fresh, retire] <;>
    omega

/-- 四阶段真值表的负方向：阶段差 ≥ 2 必不互通。 -/
theorem not_talks_of_gap {a b : KeyId} (h : a ≠ b) {i j : Nat}
    (hi : i ≤ 3) (hj : j ≤ 3) (hgap : j + 1 < i ∨ i + 1 < j) :
    ¬ Talks (stageAt a b i) (stageAt a b j) := by
  have hi' : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 := by omega
  have hj' : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 := by omega
  rcases hi' with rfl | rfl | rfl | rfl <;> rcases hj' with rfl | rfl | rfl | rfl <;>
    simp_all [Talks, Verify, stageAt, s0, s1, s2, s3, fresh, retire] <;>
    exact fun hba => h hba.symm

/-- 合并的陈述：四阶段里两两互通 ⇔ 阶段差 ≤ 1。 -/
theorem talks_stage_iff {a b : KeyId} (h : a ≠ b) {i j : Nat}
    (hi : i ≤ 3) (hj : j ≤ 3) :
    Talks (stageAt a b i) (stageAt a b j) ↔ i ≤ j + 1 ∧ j ≤ i + 1 := by
  constructor
  · intro ht
    constructor
    · by_cases hle : i ≤ j + 1
      · exact hle
      · exfalso
        exact not_talks_of_gap h hi hj (Or.inl (by omega)) ht
    · by_cases hle : j ≤ i + 1
      · exact hle
      · exfalso
        exact not_talks_of_gap h hi hj (Or.inr (by omega)) ht
  · intro hpair
    exact talks_stage_gap_le_one h hi hj hpair.1 hpair.2

/-! ## 轮换窗口状态机：栅栏与安全性 -/

/-- 一步转移：每端一次只进一格（`0 → 1 → 2 → 3`），且进之前对端阶段 ≥ 自己
（落后的先追上）。没有这条栅栏就可能出现阶段差 2（如 `(2, 0)`）。 -/
inductive Step : Nat × Nat → Nat × Nat → Prop
  | left {i j : Nat} (hp : i ≤ j) (hi : i < 3) : Step (i, j) (i + 1, j)
  | right {i j : Nat} (hp : j ≤ i) (hj : j < 3) : Step (i, j) (i, j + 1)

/-- 从双方 `(0, 0)` 出发，经任意多步允许转移可达的状态对。 -/
inductive Reach : Nat × Nat → Prop
  | start : Reach (0, 0)
  | step {p q : Nat × Nat} : Reach p → Step p q → Reach q

/-- 栅栏不变式：阶段 ≤ 3，且两边阶段差 ≤ 1。 -/
theorem reach_invariant {p : Nat × Nat} (hp : Reach p) :
    p.1 ≤ 3 ∧ p.2 ≤ 3 ∧ p.1 ≤ p.2 + 1 ∧ p.2 ≤ p.1 + 1 := by
  induction hp with
  | start => simp
  | @step p q hp hst ih =>
      rcases p with ⟨i, j⟩
      cases hst with
      | left hle hlt =>
          dsimp only at ih ⊢
          omega
      | right hle hlt =>
          dsimp only at ih ⊢
          omega

/-- **窗口安全主定理**：栅栏协议下，从 `(0, 0)` 出发任意交错执行，两端任意时刻都互通。 -/
theorem reach_talks {a b : KeyId} (h : a ≠ b) {p : Nat × Nat} (hp : Reach p) :
    Talks (stageAt a b p.1) (stageAt a b p.2) := by
  have hinv := reach_invariant hp
  exact talks_stage_gap_le_one h hinv.1 hinv.2.1 hinv.2.2.1 hinv.2.2.2

/-- 活跃性：只要还没到 `(3, 3)`，总有下一步可走（栅栏不会卡死）。 -/
theorem reach_progress {p : Nat × Nat} (hp : Reach p) :
    p = (3, 3) ∨ ∃ q, Step p q := by
  have hinv := reach_invariant hp
  rcases p with ⟨i, j⟩
  simp at hinv
  by_cases hij : i < j
  · exact Or.inr ⟨(i + 1, j), Step.left (by omega) (by omega)⟩
  · by_cases hji : j < i
    · exact Or.inr ⟨(i, j + 1), Step.right (by omega) (by omega)⟩
    · by_cases h3 : i = 3
      · have hj3 : j = 3 := by omega
        left
        simp [h3, hj3]
      · exact Or.inr ⟨(i + 1, j), Step.left (by omega) (by omega)⟩

/-- 显式轮换走完：`(0, 0) → (1, 0) → (1, 1) → (2, 1) → (2, 2) → (3, 2) → (3, 3)`。 -/
theorem reach_final : Reach (3, 3) := by
  have h1 : Reach (1, 0) := Reach.step Reach.start (Step.left (by decide) (by decide))
  have h2 : Reach (1, 1) := Reach.step h1 (Step.right (by decide) (by decide))
  have h3 : Reach (2, 1) := Reach.step h2 (Step.left (by decide) (by decide))
  have h4 : Reach (2, 2) := Reach.step h3 (Step.right (by decide) (by decide))
  have h5 : Reach (3, 2) := Reach.step h4 (Step.left (by decide) (by decide))
  exact Reach.step h5 (Step.right (by decide) (by decide))

end KeyRotation
end TritFormal

-- @proof-triple positive: wellFormed_fresh
-- @proof-triple negative: closed_rejects_old
-- @proof-triple hardened: wellFormed_retire
