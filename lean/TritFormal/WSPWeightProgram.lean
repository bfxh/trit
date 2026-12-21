/-
trit-formal / WSPWeightProgram.lean

`trit-wspace::weight_program` 的协议模型：步骤级别与程序最弱级别、证书级别
`satisfies`、探针验收规则 `probeOk`、证书见证条件 `freshCertificateOk` 与
`apply_program` 的验收/回滚结果分类 `acceptanceModel`。

模型聚焦控制流与见证语义：`applyOk` 代表步骤应用与探针读数均成功；FNV-1a
摘要/封签、权重校验和与 `Net` 编辑内部实现不在本模块的抽象面内。
-/

import TritFormal.WspPatch
import TritFormal.WspNetJournal
import Init.RCases
import Init.Omega
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace WeightProgram

/-- 证书能提供的保证级别（对应 Rust `CertificateLevel`）。 -/
inductive CertificateLevel where
  /-- 精确等价（`Exact`）。 -/
  | exact
  /-- 结构/范围检查（`Local`）。 -/
  | local
  /-- 探针统计证据（`Empirical`）。 -/
  | empirical
  deriving DecidableEq, Repr

namespace CertificateLevel

/-- 级别强度：数字越大越强，对应 Rust `CertificateLevel::rank`。 -/
def rank : CertificateLevel → Nat
  | .exact => 3
  | .local => 2
  | .empirical => 1

/-- 本级证书是否满足 `required`（更高级别可向下兼容）。 -/
def satisfies (self required : CertificateLevel) : Bool :=
  decide (self.rank >= required.rank)

theorem satisfies_refl (level : CertificateLevel) :
    level.satisfies level = true := by
  cases level <;> simp [satisfies, rank]

theorem satisfies_of_rank {level required : CertificateLevel}
    (h : required.rank ≤ level.rank) :
    level.satisfies required = true := by
  simp [satisfies, h]

end CertificateLevel

/-- 指令种类（对应 Rust `ProgramStep` 的三个构造子；载荷不影响级别）。 -/
inductive StepKind where
  /-- 精确 gauge 规则。 -/
  | gauge
  /-- 输出层单权重 readout 编辑。 -/
  | readoutEdit
  /-- 隐藏层秩 1 外积门控。 -/
  | lowRankGate
  deriving DecidableEq, Repr

/-- 单条指令能提供的最高证书级别（对应 `ProgramStep::level`）。 -/
def StepKind.level : StepKind → CertificateLevel
  | .gauge => .exact
  | .readoutEdit => .local
  | .lowRankGate => .empirical

/-- 两个级别中较弱者（按 `rank` 取小）。 -/
def weakest (a b : CertificateLevel) : CertificateLevel :=
  if a.rank <= b.rank then a else b

/-- 整段程序的证书级别：取各步骤最弱者，空程序视为 `exact`
（对应 `WeightProgram::level`）。 -/
def programLevel : List StepKind → CertificateLevel
  | [] => .exact
  | step :: rest => weakest step.level (programLevel rest)

theorem programLevel_nil : programLevel [] = .exact := rfl

/-- 任一指令的级别都不弱于整段程序的级别：程序不能宣称超过某步的能力。 -/
theorem programLevel_rank_le_of_mem {step : StepKind} {steps : List StepKind}
    (h : step ∈ steps) :
    (programLevel steps).rank ≤ step.level.rank := by
  induction steps with
  | nil => cases h
  | cons head tail ih =>
      simp only [List.mem_cons] at h
      cases h with
      | inl heq =>
          subst heq
          simp only [programLevel, weakest]
          split <;> omega
      | inr hmem =>
          have htail := ih hmem
          simp only [programLevel, weakest]
          split <;> omega

theorem programLevel_cons_le_head (step : StepKind) (steps : List StepKind) :
    (programLevel (step :: steps)).rank ≤ step.level.rank := by
  simp only [programLevel, weakest]
  split <;> omega

/-- 探针验收规则（对应 Rust `ProbeRule`）。 -/
inductive ProbeRule where
  /-- 前向输出必须逐位相同。 -/
  | equal
  /-- 失配数不得增加。 -/
  | nonRegression
  /-- 失配数必须严格下降。 -/
  | improvement
  deriving DecidableEq, Repr

/-- 探针验收策略（`probe` 只保留是否存在，因为判定只关心有无探针）。 -/
structure Policy where
  /-- 至少要求的证书级别。 -/
  require : CertificateLevel
  /-- 是否提供了探针。 -/
  hasProbe : Bool
  /-- 探针验收规则。 -/
  rule : ProbeRule
  deriving DecidableEq, Repr

/-- `AcceptancePolicy::exact()`。 -/
def Policy.exact : Policy :=
  { require := .exact, hasProbe := false, rule := .equal }

/-- `AcceptancePolicy::local()`。 -/
def Policy.local : Policy :=
  { require := .local, hasProbe := false, rule := .nonRegression }

/-- `AcceptancePolicy::empirical(probe)`（总是带探针）。 -/
def Policy.empirical : Policy :=
  { require := .empirical, hasProbe := true, rule := .improvement }

/-- `Empirical` 程序的探针规则始终提升为严格改善，忽略策略里的较弱规则。 -/
def effectiveRule (level : CertificateLevel) (rule : ProbeRule) : ProbeRule :=
  match level with
  | .empirical => .improvement
  | _ => rule

/-- `probe` 的验收判定（对应 `apply_program` 中 `probe_ok` 的分支表）。 -/
def probeOk (hasProbe : Bool) (rule : ProbeRule) (forwardEqual : Bool)
    (lossBefore lossAfter : Option Nat) : Bool :=
  match hasProbe, rule with
  | false, .improvement => false
  | false, _ => true
  | true, .equal => forwardEqual
  | true, .nonRegression =>
      match lossBefore, lossAfter with
      | some b, some a => decide (a ≤ b)
      | _, _ => false
  | true, .improvement =>
      match lossBefore, lossAfter with
      | some b, some a => decide (a < b)
      | _, _ => false

/-- 新生成证书的见证一致性检查（`Certificate::verify` 去掉摘要/封签后的部分）。 -/
def freshCertificateOk (level : CertificateLevel) (hasProbe : Bool)
    (forwardEqual : Bool) (lossBefore lossAfter : Option Nat) : Bool :=
  match level with
  | .exact =>
      if hasProbe then
        forwardEqual &&
          match lossBefore, lossAfter with
          | some b, some a => decide (b = a)
          | _, _ => false
      else true
  | .local => true
  | .empirical =>
      hasProbe &&
        match lossBefore, lossAfter with
        | some b, some a => decide (a < b)
        | _, _ => false

/-- `apply_program` 的结果分类（`ProgramReport` 的提交/回滚与证书有无）。 -/
inductive ProgramOutcome where
  /-- 某步应用或探针读数失败，返回 `Err` 且网络不变。 -/
  | error
  /-- 验收拒绝且未生成证书（探针不足或探针验收失败）。 -/
  | rejectedNone
  /-- 验收拒绝但生成了证书（级别不满足或证书复核失败）。 -/
  | rejectedSome
  /-- 验收通过并提交，带证书。 -/
  | accepted
  deriving DecidableEq, Repr

/-- `apply_program` 的控制流模型。 -/
def acceptanceModel (applyOk : Bool) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel) : ProgramOutcome :=
  match applyOk with
  | false => .error
  | true =>
      if decide (level = .empirical) && !hasProbe then
        .rejectedNone
      else if !probeOk hasProbe (effectiveRule level rule) forwardEqual lossBefore lossAfter then
        .rejectedNone
      else if !freshCertificateOk level hasProbe forwardEqual lossBefore lossAfter then
        .rejectedSome
      else if level.satisfies require then
        .accepted
      else
        .rejectedSome

/-- 模型化策略的验收结果与策略字段的组合判定。 -/
def acceptanceWithPolicy (applyOk : Bool) (level : CertificateLevel)
    (policy : Policy) (forwardEqual : Bool)
    (lossBefore lossAfter : Option Nat) : ProgramOutcome :=
  acceptanceModel applyOk level policy.hasProbe policy.rule forwardEqual
    lossBefore lossAfter policy.require

/-- 验收通过蕴含策略要求的级别确实被满足。 -/
theorem accepted_implies_satisfies
    (applyOk : Bool) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (h : acceptanceModel applyOk level hasProbe rule forwardEqual lossBefore
      lossAfter require = .accepted) :
    level.satisfies require = true := by
  unfold acceptanceModel at h
  split at h
  · simp at h
  · split at h
    · simp at h
    · split at h
      · simp at h
      · split at h
        · simp at h
        · split at h <;> simp at * <;> assumption

/-- 验收通过蕴含探针规则成立（`Empirical` 级强制使用严格改善规则）。 -/
theorem accepted_implies_probeOk
    (applyOk : Bool) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (h : acceptanceModel applyOk level hasProbe rule forwardEqual lossBefore
      lossAfter require = .accepted) :
    probeOk hasProbe (effectiveRule level rule) forwardEqual lossBefore lossAfter = true := by
  unfold acceptanceModel at h
  split at h
  · simp at h
  · split at h
    · simp at h
    · split at h
      · simp at h
      · split at h
        · simp at h
        · split at h <;> simp at * <;> assumption

/-- `Empirical` 级验收通过必然满足严格改善规则，与策略原 `rule` 无关。 -/
theorem accepted_empirical_implies_improved
    (applyOk hasProbe : Bool) (rule : ProbeRule) (forwardEqual : Bool)
    (lossBefore lossAfter : Option Nat) (require : CertificateLevel)
    (h : acceptanceModel applyOk .empirical hasProbe rule forwardEqual lossBefore
      lossAfter require = .accepted) :
    probeOk hasProbe .improvement forwardEqual lossBefore lossAfter = true := by
  have hp := accepted_implies_probeOk applyOk .empirical hasProbe rule forwardEqual
    lossBefore lossAfter require h
  simpa [effectiveRule] using hp

/-- 验收通过蕴含新证书见证检查通过。 -/
theorem accepted_implies_certificateOk
    (applyOk : Bool) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (h : acceptanceModel applyOk level hasProbe rule forwardEqual lossBefore
      lossAfter require = .accepted) :
    freshCertificateOk level hasProbe forwardEqual lossBefore lossAfter = true := by
  unfold acceptanceModel at h
  split at h
  · simp at h
  · split at h
    · simp at h
    · split at h
      · simp at h
      · split at h
        · simp at h
        · split at h <;> simp at * <;> assumption

/-- 验收通过蕴含执行前阶段成功（步骤与探针读数均无错）。 -/
theorem accepted_implies_applyOk
    (applyOk : Bool) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (h : acceptanceModel applyOk level hasProbe rule forwardEqual lossBefore
      lossAfter require = .accepted) :
    applyOk = true := by
  unfold acceptanceModel at h
  cases applyOk with
  | false => simp at h
  | true => rfl

/-- `Empirical` 程序在无探针时必然在验收门被拒绝，不生成证书。 -/
theorem empirical_no_probe_rejected (applyOk : Bool) (forwardEqual : Bool)
    (lossBefore lossAfter : Option Nat) (require : CertificateLevel) :
    acceptanceModel applyOk .empirical false .equal forwardEqual lossBefore
      lossAfter require =
      (match applyOk with | false => .error | true => .rejectedNone) := by
  unfold acceptanceModel
  cases applyOk <;> simp

/-- `ProgramReport` 的提交/回滚/证书状态摘要（步骤失败返回 `Error` 时没有报告，全 false）。 -/
structure ReportModel where
  /-- 是否生成了 `ProgramReport`。 -/
  hasReport : Bool
  /-- 是否通过验收。 -/
  accepted : Bool
  /-- 是否提交候选网络。 -/
  committed : Bool
  /-- 是否保持原网络不变。 -/
  rolledBack : Bool
  /-- 是否带证书。 -/
  hasCertificate : Bool
  deriving DecidableEq, Repr

/-- 从验收结果推导报告布尔字段（对应 Rust `ProgramReport` / `Err`）。 -/
def reportModel : ProgramOutcome → ReportModel
  | .error =>
      { hasReport := false, accepted := false, committed := false,
        rolledBack := false, hasCertificate := false }
  | .rejectedNone =>
      { hasReport := true, accepted := false, committed := false,
        rolledBack := true, hasCertificate := false }
  | .rejectedSome =>
      { hasReport := true, accepted := false, committed := false,
        rolledBack := true, hasCertificate := true }
  | .accepted =>
      { hasReport := true, accepted := true, committed := true,
        rolledBack := false, hasCertificate := true }

/-- 事务结束后网络状态：仅 `accepted` 提交候选网，其余保持原网。 -/
def finalState {α : Type} (outcome : ProgramOutcome) (before candidate : α) : α :=
  match outcome with
  | .accepted => candidate
  | .error => before
  | .rejectedNone => before
  | .rejectedSome => before

/-- 逐条执行程序步骤（`none` 表示某步失败）。 -/
def applySteps {α : Type} (step : StepKind → α → Option α) :
    List StepKind → α → Option α
  | [], state => some state
  | kind :: rest, state =>
      match step kind state with
      | none => none
      | some next => applySteps step rest next

/-- 完整的抽象事务模型：步骤失败/验收拒绝回滚，验收通过才提交候选状态。 -/
def transactionModel {α : Type} (step : StepKind → α → Option α) (before : α)
    (steps : List StepKind) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel) : ProgramOutcome × α :=
  match applySteps step steps before with
  | none => (.error, before)
  | some candidate =>
      let outcome := acceptanceModel true level hasProbe rule forwardEqual
        lossBefore lossAfter require
      (outcome, finalState outcome before candidate)

theorem report_accepted_iff_committed (outcome : ProgramOutcome) :
    (reportModel outcome).accepted = (reportModel outcome).committed := by
  cases outcome <;> rfl

theorem report_committed_implies_has_certificate (outcome : ProgramOutcome) :
    (reportModel outcome).committed = true →
      (reportModel outcome).hasCertificate = true := by
  cases outcome <;> simp [reportModel]

theorem report_accepted_implies_not_rolled_back (outcome : ProgramOutcome) :
    (reportModel outcome).accepted = true →
      (reportModel outcome).rolledBack = false := by
  cases outcome <;> simp [reportModel]

theorem report_rolled_back_implies_not_accepted (outcome : ProgramOutcome) :
    (reportModel outcome).rolledBack = true →
      (reportModel outcome).accepted = false := by
  cases outcome <;> simp [reportModel]

theorem finalState_accepted {α : Type} (before candidate : α) :
    finalState .accepted before candidate = candidate := rfl

theorem finalState_of_ne_accepted {α : Type} (outcome : ProgramOutcome)
    (before candidate : α) (h : outcome ≠ .accepted) :
    finalState outcome before candidate = before := by
  cases outcome <;> simp [finalState] at *

theorem applySteps_nil {α : Type} (step : StepKind → α → Option α) (state : α) :
    applySteps step [] state = some state := rfl

theorem applySteps_cons_none {α : Type} (step : StepKind → α → Option α)
    (kind : StepKind) (rest : List StepKind) (state : α)
    (h : step kind state = none) :
    applySteps step (kind :: rest) state = none := by
  simp [applySteps, h]

theorem applySteps_cons_some {α : Type} (step : StepKind → α → Option α)
    (kind : StepKind) (rest : List StepKind) (state next : α)
    (h : step kind state = some next) :
    applySteps step (kind :: rest) state = applySteps step rest next := by
  simp [applySteps, h]

theorem transaction_step_failure_preserves {α : Type}
    (step : StepKind → α → Option α) (before : α) (steps : List StepKind)
    (level : CertificateLevel) (hasProbe : Bool) (rule : ProbeRule)
    (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (h : applySteps step steps before = none) :
    (transactionModel step before steps level hasProbe rule forwardEqual
      lossBefore lossAfter require).1 = .error ∧
    (transactionModel step before steps level hasProbe rule forwardEqual
      lossBefore lossAfter require).2 = before := by
  simp [transactionModel, h]

theorem transaction_rejected_preserves {α : Type}
    (step : StepKind → α → Option α) (before candidate : α)
    (steps : List StepKind) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (happly : applySteps step steps before = some candidate)
    (hout : acceptanceModel true level hasProbe rule forwardEqual lossBefore
      lossAfter require ≠ .accepted) :
    (transactionModel step before steps level hasProbe rule forwardEqual
      lossBefore lossAfter require).2 = before := by
  unfold transactionModel
  rw [happly]
  exact finalState_of_ne_accepted _ before candidate hout

theorem transaction_accepted_commits {α : Type}
    (step : StepKind → α → Option α) (before candidate : α)
    (steps : List StepKind) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (happly : applySteps step steps before = some candidate)
    (hout : acceptanceModel true level hasProbe rule forwardEqual lossBefore
      lossAfter require = .accepted) :
    (transactionModel step before steps level hasProbe rule forwardEqual
      lossBefore lossAfter require).1 = .accepted ∧
    (transactionModel step before steps level hasProbe rule forwardEqual
      lossBefore lossAfter require).2 = candidate := by
  unfold transactionModel
  rw [happly]
  simp [hout, finalState]

/-! ## 证书校验分类

`Certificate::verify` 的字段只有“是否与当前对象一致”影响结果，FNV-1a 的具体字节
布局不在本抽象层展开。这里按 Rust 的检查顺序建模第一处失败原因。 -/

/-- 证书校验时观察到的等价事实（摘要/封签只保留是否一致）。 -/
structure CertificateFacts where
  /-- 封签与证书字段重算一致。 -/
  sealOk : Bool
  /-- 证书级别。 -/
  level : CertificateLevel
  /-- 当前程序级别。 -/
  programLevel : CertificateLevel
  /-- 证书程序摘要与当前程序一致。 -/
  programDigestOk : Bool
  /-- 证书执行前权重摘要与当前 before 一致。 -/
  beforeDigestOk : Bool
  /-- 证书执行后权重摘要与当前 after 一致。 -/
  afterDigestOk : Bool
  /-- 证书带前向执行前见证。 -/
  forwardBefore : Bool
  /-- 证书带前向执行后见证。 -/
  forwardAfter : Bool
  /-- 证书带执行前失配数。 -/
  lossBefore : Bool
  /-- 证书带执行后失配数。 -/
  lossAfter : Bool
  /-- 前后前向见证逐位相同（缺省视为 true，不参与判定）。 -/
  forwardEqual : Bool
  /-- 前后失配数相同（缺省视为 true，不参与判定）。 -/
  lossEqual : Bool
  /-- 执行后失配数严格小于执行前（缺省视为 false）。 -/
  lossDeclined : Bool
  deriving DecidableEq, Repr

/-- `Certificate::verify` 的第一处失败原因（全部通过为 `ok`）。 -/
inductive VerifyReason where
  | ok
  | sealMismatch
  | levelMismatch
  | programDigestMismatch
  | beforeDigestMismatch
  | afterDigestMismatch
  | forwardWitnessIncomplete
  | probeWitnessIncomplete
  | witnessPresenceMismatch
  | empiricalMissingProbe
  | exactForwardChanged
  | exactLossChanged
  | empiricalNotImproved
  deriving DecidableEq, Repr

/-- 按 Rust `Certificate::verify` 的检查顺序返回原因。 -/
def verifyReason (f : CertificateFacts) : VerifyReason :=
  if !f.sealOk then .sealMismatch
  else if f.level != f.programLevel then .levelMismatch
  else if !f.programDigestOk then .programDigestMismatch
  else if !f.beforeDigestOk then .beforeDigestMismatch
  else if !f.afterDigestOk then .afterDigestMismatch
  else if f.forwardBefore != f.forwardAfter then .forwardWitnessIncomplete
  else if f.lossBefore != f.lossAfter then .probeWitnessIncomplete
  else if f.forwardBefore != f.lossBefore then .witnessPresenceMismatch
  else if decide (f.level = .empirical) && !f.lossBefore then .empiricalMissingProbe
  else if decide (f.level = .exact) && f.forwardBefore && !f.forwardEqual then
    .exactForwardChanged
  else if decide (f.level = .exact) && f.lossBefore && !f.lossEqual then
    .exactLossChanged
  else if decide (f.level = .empirical) && !f.lossDeclined then
    .empiricalNotImproved
  else .ok

theorem verify_reason_seal_mismatch (f : CertificateFacts) (h : f.sealOk = false) :
    verifyReason f = .sealMismatch := by
  simp [verifyReason, h]

theorem verify_ok_sealOk (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.sealOk = true := by
  cases hs : f.sealOk with
  | true => rfl
  | false => simp [verifyReason, hs] at h

theorem verify_ok_level (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.level = f.programLevel := by
  have hs := verify_ok_sealOk f h
  by_cases hgoal : f.level = f.programLevel
  · exact hgoal
  · exfalso
    have h1 : (!f.sealOk) = false := by simp [hs]
    have h2 : (f.level != f.programLevel) = true := bne_iff_ne.mpr hgoal
    simp [verifyReason, h1, h2] at h

theorem verify_ok_programDigest (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.programDigestOk = true := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  cases hd : f.programDigestOk with
  | true => rfl
  | false => simp [verifyReason, hl, hs, hd] at h

theorem verify_ok_beforeDigest (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.beforeDigestOk = true := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  cases hb : f.beforeDigestOk with
  | true => rfl
  | false => simp [verifyReason, hl, hs, hd, hb] at h

theorem verify_ok_afterDigest (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.afterDigestOk = true := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  cases ha : f.afterDigestOk with
  | true => rfl
  | false => simp [verifyReason, hl, hs, hd, hb, ha] at h

theorem verify_ok_forwardWitness (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.forwardBefore = f.forwardAfter := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  have ha := verify_ok_afterDigest f h
  by_cases hgoal : f.forwardBefore = f.forwardAfter
  · exact hgoal
  · exfalso
    have h1 : (!f.sealOk) = false := by simp [hs]
    have h2 : (f.level != f.programLevel) = false := by simp [hl]
    have h3 : (!f.programDigestOk) = false := by simp [hd]
    have h4 : (!f.beforeDigestOk) = false := by simp [hb]
    have h5 : (!f.afterDigestOk) = false := by simp [ha]
    have h6 : (f.forwardBefore != f.forwardAfter) = true := bne_iff_ne.mpr hgoal
    simp [verifyReason, h1, h2, h3, h4, h5, h6] at h

theorem verify_ok_probeWitness (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.lossBefore = f.lossAfter := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  have ha := verify_ok_afterDigest f h
  have hf := verify_ok_forwardWitness f h
  by_cases hgoal : f.lossBefore = f.lossAfter
  · exact hgoal
  · exfalso
    have h1 : (!f.sealOk) = false := by simp [hs]
    have h2 : (f.level != f.programLevel) = false := by simp [hl]
    have h3 : (!f.programDigestOk) = false := by simp [hd]
    have h4 : (!f.beforeDigestOk) = false := by simp [hb]
    have h5 : (!f.afterDigestOk) = false := by simp [ha]
    have h6 : (f.forwardBefore != f.forwardAfter) = false := by simp [hf]
    have h7 : (f.lossBefore != f.lossAfter) = true := bne_iff_ne.mpr hgoal
    simp [verifyReason, h1, h2, h3, h4, h5, h6, h7] at h

theorem verify_ok_witnessPresence (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.forwardBefore = f.lossBefore := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  have ha := verify_ok_afterDigest f h
  have hf := verify_ok_forwardWitness f h
  have hp := verify_ok_probeWitness f h
  by_cases hgoal : f.forwardBefore = f.lossBefore
  · exact hgoal
  · exfalso
    have h1 : (!f.sealOk) = false := by simp [hs]
    have h2 : (f.level != f.programLevel) = false := by simp [hl]
    have h3 : (!f.programDigestOk) = false := by simp [hd]
    have h4 : (!f.beforeDigestOk) = false := by simp [hb]
    have h5 : (!f.afterDigestOk) = false := by simp [ha]
    have h6 : (f.forwardBefore != f.forwardAfter) = false := by simp [hf]
    have h7 : (f.lossBefore != f.lossAfter) = false := by simp [hp]
    have h8 : (f.forwardBefore != f.lossBefore) = true := bne_iff_ne.mpr hgoal
    simp [verifyReason, h1, h2, h3, h4, h5, h6, h7, h8] at h

theorem verify_ok_empiricalProbe (f : CertificateFacts) (h : verifyReason f = .ok)
    (hlevel : f.level = .empirical) : f.lossBefore = true := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  have ha := verify_ok_afterDigest f h
  have hf := verify_ok_forwardWitness f h
  have hp := verify_ok_probeWitness f h
  have hwp := verify_ok_witnessPresence f h
  cases hlb : f.lossBefore with
  | true => rfl
  | false =>
      have h1 : (!f.sealOk) = false := by simp [hs]
      have h2 : (f.level != f.programLevel) = false := by simp [hl]
      have h3 : (!f.programDigestOk) = false := by simp [hd]
      have h4 : (!f.beforeDigestOk) = false := by simp [hb]
      have h5 : (!f.afterDigestOk) = false := by simp [ha]
      have h6 : (f.forwardBefore != f.forwardAfter) = false := by simp [hf]
      have h7 : (f.lossBefore != f.lossAfter) = false := by simp [hp]
      have h8 : (f.forwardBefore != f.lossBefore) = false := by simp [hwp]
      have h9 : (decide (f.level = .empirical) && !f.lossBefore) = true := by
        simp [hlevel, hlb]
      simp [verifyReason, h1, h2, h3, h4, h5, h6, h7, h8, h9] at h

theorem verify_ok_empiricalDeclined (f : CertificateFacts) (h : verifyReason f = .ok)
    (hlevel : f.level = .empirical) (hlb : f.lossBefore = true) :
    f.lossDeclined = true := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  have ha := verify_ok_afterDigest f h
  have hf := verify_ok_forwardWitness f h
  have hp := verify_ok_probeWitness f h
  have hwp := verify_ok_witnessPresence f h
  cases hld : f.lossDeclined with
  | true => rfl
  | false =>
      have h1 : (!f.sealOk) = false := by simp [hs]
      have h2 : (f.level != f.programLevel) = false := by simp [hl]
      have h3 : (!f.programDigestOk) = false := by simp [hd]
      have h4 : (!f.beforeDigestOk) = false := by simp [hb]
      have h5 : (!f.afterDigestOk) = false := by simp [ha]
      have h6 : (f.forwardBefore != f.forwardAfter) = false := by simp [hf]
      have h7 : (f.lossBefore != f.lossAfter) = false := by simp [hp]
      have h8 : (f.forwardBefore != f.lossBefore) = false := by simp [hwp]
      have h9 : (decide (f.level = .empirical) && !f.lossBefore) = false := by simp [hlevel, hlb]
      have h10 : (decide (f.level = .exact) && f.forwardBefore && !f.forwardEqual) = false := by
        simp [hlevel]
      have h11 : (decide (f.level = .exact) && f.lossBefore && !f.lossEqual) = false := by
        simp [hlevel]
      have h12 : (decide (f.level = .empirical) && !f.lossDeclined) = true := by
        simp [hlevel, hld]
      simp [verifyReason, h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12] at h

theorem verify_ok_exactForward (f : CertificateFacts) (h : verifyReason f = .ok)
    (hlevel : f.level = .exact) (hfb : f.forwardBefore = true) :
    f.forwardEqual = true := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  have ha := verify_ok_afterDigest f h
  have hf := verify_ok_forwardWitness f h
  have hp := verify_ok_probeWitness f h
  have hwp := verify_ok_witnessPresence f h
  cases hfe : f.forwardEqual with
  | true => rfl
  | false =>
      have h1 : (!f.sealOk) = false := by simp [hs]
      have h2 : (f.level != f.programLevel) = false := by simp [hl]
      have h3 : (!f.programDigestOk) = false := by simp [hd]
      have h4 : (!f.beforeDigestOk) = false := by simp [hb]
      have h5 : (!f.afterDigestOk) = false := by simp [ha]
      have h6 : (f.forwardBefore != f.forwardAfter) = false := by simp [hf]
      have h7 : (f.lossBefore != f.lossAfter) = false := by simp [hp]
      have h8 : (f.forwardBefore != f.lossBefore) = false := by simp [hwp]
      have h9 : (decide (f.level = .empirical) && !f.lossBefore) = false := by
        simp [hlevel]
      have h10 : (decide (f.level = .exact) && f.forwardBefore && !f.forwardEqual) = true := by
        simp [hlevel, hfb, hfe]
      simp [verifyReason, h1, h2, h3, h4, h5, h6, h7, h8, h9, h10] at h

theorem verify_ok_exactLoss (f : CertificateFacts) (h : verifyReason f = .ok)
    (hlevel : f.level = .exact) (hlb : f.lossBefore = true) :
    f.lossEqual = true := by
  have hs := verify_ok_sealOk f h
  have hl := verify_ok_level f h
  have hd := verify_ok_programDigest f h
  have hb := verify_ok_beforeDigest f h
  have ha := verify_ok_afterDigest f h
  have hf := verify_ok_forwardWitness f h
  have hp := verify_ok_probeWitness f h
  have hwp := verify_ok_witnessPresence f h
  have hfb : f.forwardBefore = true := hwp.trans hlb
  have hfe : f.forwardEqual = true := verify_ok_exactForward f h hlevel hfb
  cases hle : f.lossEqual with
  | true => rfl
  | false =>
      have h1 : (!f.sealOk) = false := by simp [hs]
      have h2 : (f.level != f.programLevel) = false := by simp [hl]
      have h3 : (!f.programDigestOk) = false := by simp [hd]
      have h4 : (!f.beforeDigestOk) = false := by simp [hb]
      have h5 : (!f.afterDigestOk) = false := by simp [ha]
      have h6 : (f.forwardBefore != f.forwardAfter) = false := by simp [hf]
      have h7 : (f.lossBefore != f.lossAfter) = false := by simp [hp]
      have h8 : (f.forwardBefore != f.lossBefore) = false := by simp [hwp]
      have h9 : (decide (f.level = .empirical) && !f.lossBefore) = false := by
        simp [hlevel]
      have h10 : (decide (f.level = .exact) && f.forwardBefore && !f.forwardEqual) = false := by
        simp [hlevel, hfb, hfe]
      have h11 : (decide (f.level = .exact) && f.lossBefore && !f.lossEqual) = true := by
        simp [hlevel, hlb, hle]
      simp [verifyReason, h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11] at h

/-- 校验通过蕴含 Rust `Certificate::verify` 的全部约束。 -/
theorem verify_ok_implies (f : CertificateFacts) (h : verifyReason f = .ok) :
    f.sealOk = true ∧ f.level = f.programLevel ∧ f.programDigestOk = true ∧
    f.beforeDigestOk = true ∧ f.afterDigestOk = true ∧
    f.forwardBefore = f.forwardAfter ∧ f.lossBefore = f.lossAfter ∧
    f.forwardBefore = f.lossBefore ∧
    (f.level = .empirical → f.lossBefore = true) ∧
    (f.level = .empirical → f.lossDeclined = true) ∧
    (f.level = .exact →
      (f.forwardBefore = true → f.forwardEqual = true) ∧
      (f.lossBefore = true → f.lossEqual = true)) := by
  refine ⟨verify_ok_sealOk f h, verify_ok_level f h, verify_ok_programDigest f h,
    verify_ok_beforeDigest f h, verify_ok_afterDigest f h,
    verify_ok_forwardWitness f h, verify_ok_probeWitness f h,
    verify_ok_witnessPresence f h, ?_, ?_, ?_⟩
  · intro hlevel
    exact verify_ok_empiricalProbe f h hlevel
  · intro hlevel
    exact verify_ok_empiricalDeclined f h hlevel
      (verify_ok_empiricalProbe f h hlevel)
  · intro hlevel
    exact ⟨fun hfb => verify_ok_exactForward f h hlevel hfb,
      fun hlb => verify_ok_exactLoss f h hlevel hlb⟩

/-! ## 语义步骤的实际权重效果

`ReadoutEdit` 写最后一层单权重；`LowRankGate` 对指定层行集合 × 列集合逐点写
`to`。这里复用 `WspCore` / `WspPatch` 的原子写与补丁事务，证明越界/空集合不改网、
成功时形状不变、目标格写入且其余格不变。 -/

/-- 对层表最后一层做变换；空层表没有输出层。 -/
def mapLast (f : WLayer → Option WLayer) (net : WLayers) : Option WLayers :=
  match net.reverse with
  | [] => none
  | L :: revFront => (f L).map (fun L' => (L' :: revFront).reverse)

theorem mapLast_nil (f : WLayer → Option WLayer) : mapLast f [] = none := rfl

theorem mapLast_append_single (front : List WLayer) (L : WLayer)
    (f : WLayer → Option WLayer) :
    mapLast f (front ++ [L]) = (f L).map (fun L' => front ++ [L']) := by
  unfold mapLast
  simp [List.reverse_append]

theorem mapLast_length {net net' : List WLayer} {f : WLayer → Option WLayer}
    (h : mapLast f net = some net') : net'.length = net.length := by
  unfold mapLast at h
  cases hr : net.reverse with
  | nil => simp [hr] at h
  | cons L revFront =>
      simp only [hr, Option.map_eq_some_iff] at h
      obtain ⟨L', _, rfl⟩ := h
      have hlen := congrArg List.length hr
      simp only [List.length_reverse, List.length_cons] at hlen ⊢
      omega

theorem setTrit_bounds_of_some {L L' : WLayer} {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') : row < L.rows ∧ col < L.cols := by
  unfold WLayer.setTrit at h
  split at h
  · assumption
  · simp at h

theorem setTrit_some_shape {L L' : WLayer} {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') :
    L'.rows = L.rows ∧ L'.cols = L.cols ∧ L'.w = L.w.set (row * L.cols + col) to := by
  unfold WLayer.setTrit at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    simp
  · simp at h

theorem setTrit_target {L L' : WLayer} (hwf : L.Wf) {row col : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') :
    L'.w[row * L.cols + col]? = some to := by
  obtain ⟨hrow, hcol⟩ := setTrit_bounds_of_some h
  obtain ⟨_, _, hw⟩ := setTrit_some_shape h
  have hle : (row + 1) * L.cols ≤ L.rows * L.cols :=
    Nat.mul_le_mul_right L.cols (Nat.succ_le_of_lt hrow)
  have hlt : row * L.cols + col < (row + 1) * L.cols := by
    rw [Nat.succ_mul]
    exact Nat.add_lt_add_left hcol (row * L.cols)
  have hidx : row * L.cols + col < L.w.length := by
    rw [hwf.1]
    exact Nat.lt_of_lt_of_le hlt hle
  rw [hw]
  exact List.getElem?_set_self hidx

theorem setTrit_other {L L' : WLayer} {row col idx : Nat} {to : WTrit}
    (h : L.setTrit row col to = some L') (hne : idx ≠ row * L.cols + col) :
    L'.w[idx]? = L.w[idx]? := by
  obtain ⟨_, _, hw⟩ := setTrit_some_shape h
  rw [hw, List.getElem?_set]
  have hne' : row * L.cols + col ≠ idx := Ne.symm hne
  simp [hne']

/-- `ReadoutEdit`：写输出层（最后一层）的单个权重；空层表或越界即 `none`。 -/
def applyReadout (net : WLayers) (cls feat : Nat) (to : WTrit) : Option WLayers :=
  mapLast (fun L => L.setTrit cls feat to) net

theorem readout_append (front : List WLayer) (L : WLayer) (cls feat : Nat)
    (to : WTrit) :
    applyReadout (front ++ [L]) cls feat to =
      (L.setTrit cls feat to).map (fun L' => front ++ [L']) := by
  simp [applyReadout, mapLast_append_single]

theorem readout_none_iff (front : List WLayer) (L : WLayer) (cls feat : Nat)
    (to : WTrit) :
    applyReadout (front ++ [L]) cls feat to = none ↔ ¬ (cls < L.rows ∧ feat < L.cols) := by
  rw [readout_append]
  unfold WLayer.setTrit
  split <;> simp at * <;> assumption

theorem readout_isSome_iff (front : List WLayer) (L : WLayer) (cls feat : Nat)
    (to : WTrit) :
    (applyReadout (front ++ [L]) cls feat to).isSome ↔
      cls < L.rows ∧ feat < L.cols := by
  rw [readout_append]
  simp [WLayer.setTrit]

theorem readout_length {front : List WLayer} {L : WLayer} {net' : List WLayer}
    {cls feat : Nat} {to : WTrit}
    (h : applyReadout (front ++ [L]) cls feat to = some net') :
    net'.length = (front ++ [L]).length := by
  exact mapLast_length h

theorem readout_target {front : List WLayer} {L : WLayer} {net' : List WLayer}
    (hwf : L.Wf) {cls feat : Nat} {to : WTrit}
    (h : applyReadout (front ++ [L]) cls feat to = some net')
    (hbounds : cls < L.rows ∧ feat < L.cols) :
    ∃ L', net' = front ++ [L'] ∧ L'.w[cls * L.cols + feat]? = some to := by
  rw [readout_append] at h
  obtain ⟨L', hset⟩ : ∃ L', L.setTrit cls feat to = some L' := by
    refine Option.isSome_iff_exists.mp ?_
    rw [setTrit_isSome_iff]
    exact hbounds
  rw [hset] at h
  have hnet : front ++ [L'] = net' := by simpa [hset] using h
  exact ⟨L', hnet.symm, setTrit_target hwf hset⟩

theorem readout_other {front : List WLayer} {L : WLayer} {net' : List WLayer}
    {cls feat idx : Nat} {to : WTrit}
    (h : applyReadout (front ++ [L]) cls feat to = some net')
    (hne : idx ≠ cls * L.cols + feat) :
    ∃ L', net' = front ++ [L'] ∧ L'.w[idx]? = L.w[idx]? := by
  rw [readout_append] at h
  cases hset : L.setTrit cls feat to with
  | none => simp [hset] at h
  | some L0 =>
      have hnet : front ++ [L0] = net' := by simpa [hset] using h
      exact ⟨L0, hnet.symm, setTrit_other hset hne⟩

/-- 一层上的门控编辑：行集合 × 列集合的笛卡尔积，按行优先展开。 -/
def gateTritEdits (rows cols : List Nat) (to : WTrit) : List TritEdit :=
  rows.flatMap (fun r => cols.map (fun c => { row := r, col := c, to := to }))

/-- 门控前置条件：行、列集合非空且都在层内。 -/
def gateBounds (L : WLayer) (rows cols : List Nat) : Prop :=
  rows ≠ [] ∧ cols ≠ [] ∧ (∀ r ∈ rows, r < L.rows) ∧ (∀ c ∈ cols, c < L.cols)

instance instDecidableGateBounds (L : WLayer) (rows cols : List Nat) :
    Decidable (gateBounds L rows cols) := by
  unfold gateBounds
  infer_instance

theorem mem_gateTritEdits {rows cols : List Nat} {to : WTrit} {e : TritEdit} :
    e ∈ gateTritEdits rows cols to ↔
      ∃ r ∈ rows, ∃ c ∈ cols, e = { row := r, col := c, to := to } := by
  constructor
  · intro he
    simp only [gateTritEdits, List.mem_flatMap, List.mem_map] at he
    obtain ⟨r, hr, c, hc, rfl⟩ := he
    exact ⟨r, hr, c, hc, rfl⟩
  · rintro ⟨r, hr, c, hc, rfl⟩
    simp only [gateTritEdits, List.mem_flatMap, List.mem_map]
    exact ⟨r, hr, c, hc, rfl⟩

theorem gateTritEdits_valid {L : WLayer} {rows cols : List Nat} {to : WTrit}
    (hb : gateBounds L rows cols) :
    ∀ e ∈ gateTritEdits rows cols to, TritEdit.InBounds L e := by
  intro e he
  rw [mem_gateTritEdits] at he
  obtain ⟨r, hr, c, hc, rfl⟩ := he
  exact ⟨hb.2.2.1 r hr, hb.2.2.2 c hc⟩

theorem gateTritEdits_to {rows cols : List Nat} {to : WTrit} :
    ∀ e ∈ gateTritEdits rows cols to, e.to = to := by
  intro e he
  rw [mem_gateTritEdits] at he
  obtain ⟨_, _, _, _, rfl⟩ := he
  rfl

/-- `LowRankGate` 在一层上的效果：条件不满足返回 `none`，否则顺序应用整批 tedit。 -/
def applyGateLayer (L : WLayer) (rows cols : List Nat) (to : WTrit) : Option WLayer :=
  if gateBounds L rows cols then applyAll L (gateTritEdits rows cols to) else none

theorem applyGateLayer_eq {L : WLayer} {rows cols : List Nat} {to : WTrit}
    (hb : gateBounds L rows cols) :
    applyGateLayer L rows cols to = applyAll L (gateTritEdits rows cols to) := by
  simp [applyGateLayer, hb]

theorem applyGateLayer_isSome_iff (L : WLayer) (rows cols : List Nat) (to : WTrit) :
    (applyGateLayer L rows cols to).isSome ↔ gateBounds L rows cols := by
  unfold applyGateLayer
  by_cases hb : gateBounds L rows cols
  · simp only [hb, ↓reduceIte]
    obtain ⟨L', hL'⟩ := applyAll_some_of_valid L (gateTritEdits rows cols to)
      (gateTritEdits_valid hb)
    simp [hL']
  · simp [hb]

theorem applyAll_some_shape {L L' : WLayer} {es : List TritEdit}
    (h : applyAll L es = some L') : L'.rows = L.rows ∧ L'.cols = L.cols := by
  induction es generalizing L with
  | nil =>
      simp only [applyAll, Option.some.injEq] at h
      subst h
      exact ⟨rfl, rfl⟩
  | cons e es ih =>
      simp only [applyAll] at h
      cases hset : applyOne L e with
      | none => simp [hset] at h
      | some L1 =>
          simp only [hset] at h
          have h1 := setTrit_some_shape hset
          obtain ⟨h2r, h2c⟩ := ih (L := L1) h
          exact ⟨h2r.trans h1.1, h2c.trans h1.2.1⟩

theorem applyAll_wf {L L' : WLayer} {es : List TritEdit}
    (hwf : L.Wf) (h : applyAll L es = some L') : L'.Wf := by
  induction es generalizing L with
  | nil =>
      simp only [applyAll, Option.some.injEq] at h
      subst h
      exact hwf
  | cons e es ih =>
      simp only [applyAll] at h
      cases hset : applyOne L e with
      | none => simp [hset] at h
      | some L1 =>
          simp only [hset] at h
          exact ih (L := L1) (WLayer.setTrit_wf hwf hset) h

theorem applyAll_pointwise_aux (L : WLayer) (es : List TritEdit) (to : WTrit)
    (hwf : L.Wf) (hto : ∀ e ∈ es, e.to = to)
    (hbounds : ∀ e ∈ es, TritEdit.InBounds L e) :
    ∀ (L' : WLayer), applyAll L es = some L' → ∀ idx : Nat,
      ((∃ e ∈ es, e.row * L.cols + e.col = idx) → L'.w[idx]? = some to) ∧
      (¬ (∃ e ∈ es, e.row * L.cols + e.col = idx) → L'.w[idx]? = L.w[idx]?) := by
  induction es generalizing L with
  | nil =>
      intro L' h idx
      simp only [applyAll, Option.some.injEq] at h
      subst h
      constructor
      · intro hmem
        rcases hmem with ⟨e, he, _⟩
        simp at he
      · intro _
        rfl
  | cons e es ih =>
      intro L' h idx
      simp only [applyAll] at h
      cases hset0 : applyOne L e with
      | none => simp [hset0] at h
      | some L1 =>
          simp only [hset0] at h
          have hset : L.setTrit e.row e.col e.to = some L1 := by
            simpa [applyOne] using hset0
          have hwf1 : L1.Wf := WLayer.setTrit_wf hwf hset
          have hshape := setTrit_some_shape hset
          have hrows1 : L1.rows = L.rows := hshape.1
          have hcols1 : L1.cols = L.cols := hshape.2.1
          have hto_e : e.to = to := hto e (by simp)
          have hto_rest : ∀ e' ∈ es, e'.to = to := by
            intro e' he'
            exact hto e' (by simp [he'])
          have hbounds_rest : ∀ e' ∈ es, TritEdit.InBounds L1 e' := by
            intro e' he'
            have hb' := hbounds e' (by simp [he'])
            unfold TritEdit.InBounds at hb' ⊢
            rw [hrows1, hcols1]
            exact hb'
          have ihL1 := ih L1 hwf1 hto_rest hbounds_rest L' h
          constructor
          · intro hmem
            rcases hmem with ⟨e', he', hidx⟩
            rw [List.mem_cons] at he'
            rcases he' with rfl | he'tail
            · have hL1 : L1.w[idx]? = some to := by
                have ht := setTrit_target hwf hset
                rw [hidx, hto_e] at ht
                exact ht
              by_cases htail : ∃ e'' ∈ es, e''.row * L1.cols + e''.col = idx
              · exact (ihL1 idx).1 htail
              · have hsame := (ihL1 idx).2 htail
                rwa [hsame]
            · have htailL1 : ∃ e'' ∈ es, e''.row * L1.cols + e''.col = idx := by
                refine ⟨e', he'tail, ?_⟩
                rw [hcols1]
                exact hidx
              exact (ihL1 idx).1 htailL1
          · intro hno
            have hhead_ne : e.row * L.cols + e.col ≠ idx := by
              intro heq
              exact hno ⟨e, by simp, heq⟩
            have htailNo : ¬ (∃ e' ∈ es, e'.row * L.cols + e'.col = idx) := by
              intro hmem
              rcases hmem with ⟨e', he', hidx⟩
              exact hno ⟨e', by simp [he'], hidx⟩
            have htailNoL1 : ¬ (∃ e' ∈ es, e'.row * L1.cols + e'.col = idx) := by
              intro hmem
              apply htailNo
              rcases hmem with ⟨e', he', hidx⟩
              refine ⟨e', he', ?_⟩
              rw [hcols1] at hidx
              exact hidx
            have hsame := (ihL1 idx).2 htailNoL1
            have hother := setTrit_other hset (Ne.symm hhead_ne)
            exact hsame.trans hother

theorem gateLayer_sets_target {L L' : WLayer} (hwf : L.Wf)
    {rows cols : List Nat} {to : WTrit} {r c : Nat}
    (h : applyGateLayer L rows cols to = some L')
    (hr : r ∈ rows) (hc : c ∈ cols) :
    L'.w[r * L.cols + c]? = some to := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  have hp := applyAll_pointwise_aux L (gateTritEdits rows cols to) to hwf
    gateTritEdits_to (gateTritEdits_valid hb) L' h' (r * L.cols + c)
  apply hp.1
  refine ⟨{ row := r, col := c, to := to }, ?_, rfl⟩
  rw [mem_gateTritEdits]
  exact ⟨r, hr, c, hc, rfl⟩

theorem index_eq_of_mul_add_eq {cols r r' c c' : Nat}
    (hc : c < cols) (hc' : c' < cols)
    (h : r' * cols + c' = r * cols + c) : r' = r ∧ c' = c := by
  have hr : r' = r := by
    by_cases hlt : r' < r
    · exfalso
      have h1 : (r' + 1) * cols ≤ r * cols :=
        Nat.mul_le_mul_right cols (Nat.succ_le_of_lt hlt)
      have h2 : r' * cols + c' < (r' + 1) * cols := by
        rw [Nat.succ_mul]
        exact Nat.add_lt_add_left hc' _
      have h3 : r * cols ≤ r * cols + c := Nat.le_add_right _ _
      omega
    · by_cases hgt : r < r'
      · exfalso
        have h1 : (r + 1) * cols ≤ r' * cols :=
          Nat.mul_le_mul_right cols (Nat.succ_le_of_lt hgt)
        have h2 : r * cols + c < (r + 1) * cols := by
          rw [Nat.succ_mul]
          exact Nat.add_lt_add_left hc _
        omega
      · omega
  subst hr
  omega

theorem gateLayer_outside {L L' : WLayer} (hwf : L.Wf)
    {rows cols : List Nat} {to : WTrit} {r c : Nat}
    (h : applyGateLayer L rows cols to = some L')
    (hrow : r < L.rows) (hcol : c < L.cols)
    (hnot : r ∉ rows ∨ c ∉ cols) :
    L'.w[r * L.cols + c]? = L.w[r * L.cols + c]? := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  have hp := applyAll_pointwise_aux L (gateTritEdits rows cols to) to hwf
    gateTritEdits_to (gateTritEdits_valid hb) L' h' (r * L.cols + c)
  apply hp.2
  intro hex
  rcases hex with ⟨e, he, hidx⟩
  rw [mem_gateTritEdits] at he
  rcases he with ⟨r', hr', c', hc', rfl⟩
  have hrbound := hb.2.2.1 r' hr'
  have hcbound := hb.2.2.2 c' hc'
  rcases index_eq_of_mul_add_eq hcol hcbound hidx with ⟨rfl, rfl⟩
  rcases hnot with hr | hc
  · exact hr hr'
  · exact hc hc'

theorem gateLayer_shape {L L' : WLayer} {rows cols : List Nat} {to : WTrit}
    (h : applyGateLayer L rows cols to = some L') :
    L'.rows = L.rows ∧ L'.cols = L.cols := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  exact applyAll_some_shape h'

theorem gateLayer_wf {L L' : WLayer} (hwf : L.Wf) {rows cols : List Nat} {to : WTrit}
    (h : applyGateLayer L rows cols to = some L') : L'.Wf := by
  have hb : gateBounds L rows cols := by
    have hs : (applyGateLayer L rows cols to).isSome := by simp [h]
    exact (applyGateLayer_isSome_iff L rows cols to).mp hs
  have h' : applyAll L (gateTritEdits rows cols to) = some L' := by
    simpa [applyGateLayer_eq hb] using h
  exact applyAll_wf hwf h'

/-- `LowRankGate` 在网络层表上的效果：替换指定层，其他层不动。 -/
def applyGate (net : WLayers) (layer : Nat) (rows cols : List Nat) (to : WTrit) :
    Option WLayers :=
  match net[layer]? with
  | none => none
  | some L => (applyGateLayer L rows cols to).map (fun L' => net.set layer L')

theorem applyGate_isSome_iff (net : WLayers) (layer : Nat) (rows cols : List Nat)
    (to : WTrit) :
    (applyGate net layer rows cols to).isSome ↔
      ∃ L, net[layer]? = some L ∧ gateBounds L rows cols := by
  unfold applyGate
  cases hget : net[layer]? with
  | none => simp
  | some L => simp [applyGateLayer_isSome_iff]

theorem applyGate_eq_some {net net' : WLayers} {layer : Nat} {rows cols : List Nat}
    {to : WTrit} (h : applyGate net layer rows cols to = some net') :
    ∃ L L', net[layer]? = some L ∧ applyGateLayer L rows cols to = some L' ∧
      net' = net.set layer L' := by
  unfold applyGate at h
  cases hget : net[layer]? with
  | none => simp [hget] at h
  | some L =>
      simp only [hget, Option.map_eq_some_iff] at h
      obtain ⟨L', hgate, hset⟩ := h
      exact ⟨L, L', rfl, hgate, hset.symm⟩

theorem applyGate_length {net net' : WLayers} {layer : Nat} {rows cols : List Nat}
    {to : WTrit} (h : applyGate net layer rows cols to = some net') :
    net'.length = net.length := by
  obtain ⟨_, _, _, _, rfl⟩ := applyGate_eq_some h
  simp [List.length_set]

theorem applyGate_getElem?_other {net net' : WLayers} {layer i : Nat}
    {rows cols : List Nat} {to : WTrit}
    (h : applyGate net layer rows cols to = some net') (hne : i ≠ layer) :
    net'[i]? = net[i]? := by
  obtain ⟨_, _, _, _, rfl⟩ := applyGate_eq_some h
  simp [Ne.symm hne]

theorem applyGate_target {net net' : WLayers} {layer : Nat} {rows cols : List Nat}
    {to : WTrit} (h : applyGate net layer rows cols to = some net') :
    ∃ L L', net[layer]? = some L ∧ net'[layer]? = some L' ∧
      applyGateLayer L rows cols to = some L' := by
  obtain ⟨L, L', hget, hgate, rfl⟩ := applyGate_eq_some h
  have hlen : layer < net.length := by
    rcases List.getElem?_eq_some_iff.mp hget with ⟨hlen, _⟩
    exact hlen
  refine ⟨L, L', hget, ?_, hgate⟩
  simp [List.getElem?_set_self hlen]

end WeightProgram
end WSP
-- @proof-triple positive: report_accepted_iff_committed
-- @proof-triple negative: finalState_of_ne_accepted
-- @proof-triple hardened: verify_ok_implies

end TritFormal
