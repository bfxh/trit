/-
trit-formal / WSPWeightProgram.lean

`trit-wspace::weight_program` 的协议模型：步骤级别与程序最弱级别、证书级别
`satisfies`、探针验收规则 `probeOk`、证书见证条件 `freshCertificateOk` 与
`apply_program` 的验收/回滚结果分类 `acceptanceModel`。

模型聚焦控制流与见证语义：`applyOk` 代表步骤应用与探针读数均成功；FNV-1a
摘要/封签、权重校验和与 `Net` 编辑内部实现不在本模块的抽象面内。
-/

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
        | some _, some _ => true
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
      else if !probeOk hasProbe rule forwardEqual lossBefore lossAfter then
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
        · split at h <;> simp_all

/-- 验收通过蕴含探针规则成立。 -/
theorem accepted_implies_probeOk
    (applyOk : Bool) (level : CertificateLevel) (hasProbe : Bool)
    (rule : ProbeRule) (forwardEqual : Bool) (lossBefore lossAfter : Option Nat)
    (require : CertificateLevel)
    (h : acceptanceModel applyOk level hasProbe rule forwardEqual lossBefore
      lossAfter require = .accepted) :
    probeOk hasProbe rule forwardEqual lossBefore lossAfter = true := by
  unfold acceptanceModel at h
  split at h
  · simp at h
  · split at h
    · simp at h
    · split at h
      · simp at h
      · split at h
        · simp at h
        · split at h <;> simp_all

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
        · split at h <;> simp_all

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
  cases outcome <;> simp_all [finalState]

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

end WeightProgram
end WSP
end TritFormal
