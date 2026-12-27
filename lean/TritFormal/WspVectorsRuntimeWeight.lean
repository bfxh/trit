/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）
-/
import TritFormal.WspVectorsRuntimeNet
import TritFormal.WspCore
import TritFormal.WspPatch
import TritFormal.WspJournal
import TritFormal.WspNetJournal
import TritFormal.WspNet
import TritFormal.WSPPlanVerify
import TritFormal.WSPPlanGauge
import TritFormal.WSPPlanRow
import TritFormal.WSPPlanLift
import TritFormal.WSPPlanSearch
import TritFormal.WSPPlanCandidates
import TritFormal.WSPPlanRowSearch
import TritFormal.WSPPlanTypes
import TritFormal.WSPWeightProgramSemantics
import TritFormal.WSPProgram
import TritFormal.WSP2Geom
import TritFormal.WSP2Scan
import TritFormal.WSP2IndexRead
import TritFormal.WSP2IndexJson
import TritFormal.WSP2IndexIO
import TritFormal.WSPWire
import TritFormal.WSPNetF32
import TritFormal.WSPNetRest
import TritFormal.WSPRepairSearch
import TritFormal.WSPRepairCore
import TritFormal.WSPGaugeChoiceFast
import TritFormal.WSPPlanErrors
import TritFormal.WSPCanonicalEntry
import TritFormal.WSPNetLayers

namespace WspVectors

open WTrit

section WeightProgramVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

structure LevelSatisfiesCase where
  name : String
  level : CertificateLevel
  required : CertificateLevel
  expected : Bool
  deriving DecidableEq

def LevelSatisfiesCase.agree (c : LevelSatisfiesCase) : Bool :=
  decide (c.level.satisfies c.required = c.expected)

def levelSatisfiesCases : List LevelSatisfiesCase := [
  { name := "exact_satisfies_exact", level := CertificateLevel.exact, required := CertificateLevel.exact, expected := true },
  { name := "exact_satisfies_local", level := CertificateLevel.exact, required := CertificateLevel.local, expected := true },
  { name := "exact_satisfies_empirical", level := CertificateLevel.exact, required := CertificateLevel.empirical, expected := true },
  { name := "local_satisfies_exact", level := CertificateLevel.local, required := CertificateLevel.exact, expected := false },
  { name := "local_satisfies_local", level := CertificateLevel.local, required := CertificateLevel.local, expected := true },
  { name := "local_satisfies_empirical", level := CertificateLevel.local, required := CertificateLevel.empirical, expected := true },
  { name := "empirical_satisfies_exact", level := CertificateLevel.empirical, required := CertificateLevel.exact, expected := false },
  { name := "empirical_satisfies_local", level := CertificateLevel.empirical, required := CertificateLevel.local, expected := false },
  { name := "empirical_satisfies_empirical", level := CertificateLevel.empirical, required := CertificateLevel.empirical, expected := true }
]

structure ProgramLevelCase where
  name : String
  steps : List StepKind
  expected : CertificateLevel
  deriving DecidableEq

def ProgramLevelCase.agree (c : ProgramLevelCase) : Bool :=
  decide (programLevel c.steps = c.expected)

def programLevelCases : List ProgramLevelCase := [
  { name := "empty", steps := [], expected := CertificateLevel.exact },
  { name := "gauge_only", steps := [StepKind.gauge], expected := CertificateLevel.exact },
  { name := "readout_only", steps := [StepKind.readoutEdit], expected := CertificateLevel.local },
  { name := "low_rank_only", steps := [StepKind.lowRankGate], expected := CertificateLevel.empirical },
  { name := "gauge_plus_readout", steps := [StepKind.gauge, StepKind.readoutEdit], expected := CertificateLevel.local },
  { name := "gauge_plus_gate", steps := [StepKind.gauge, StepKind.lowRankGate], expected := CertificateLevel.empirical },
  { name := "all_three", steps := [StepKind.gauge, StepKind.readoutEdit, StepKind.lowRankGate], expected := CertificateLevel.empirical }
]

structure PolicyCase where
  name : String
  require : CertificateLevel
  hasProbe : Bool
  rule : ProbeRule
  expected : Policy
  deriving DecidableEq

def PolicyCase.agree (c : PolicyCase) : Bool :=
  decide (({ require := c.require, hasProbe := c.hasProbe, rule := c.rule } : Policy) = c.expected)

def policyCases : List PolicyCase := [
  { name := "policy_exact", require := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, expected := Policy.exact },
  { name := "policy_local", require := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, expected := Policy.local },
  { name := "policy_empirical", require := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, expected := Policy.empirical }
]

structure AcceptanceCase where
  name : String
  applyOk : Bool
  level : CertificateLevel
  hasProbe : Bool
  rule : ProbeRule
  forwardEqual : Bool
  lossBefore : Option Nat
  lossAfter : Option Nat
  require : CertificateLevel
  expected : ProgramOutcome
  deriving DecidableEq

def AcceptanceCase.agree (c : AcceptanceCase) : Bool :=
  decide (acceptanceModel c.applyOk c.level c.hasProbe c.rule c.forwardEqual
    c.lossBefore c.lossAfter c.require = c.expected)

def acceptanceCases : List AcceptanceCase := [
  { name := "gauge_exact_no_probe", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.accepted },
  { name := "gauge_exact_with_probe", applyOk := true, level := CertificateLevel.exact, hasProbe := true, rule := ProbeRule.equal, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.exact, expected := ProgramOutcome.accepted },
  { name := "gauge_local_requirement", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "gauge_invalid_step_error", applyOk := false, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.error },
  { name := "empty_program_exact", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.accepted },
  { name := "readout_local_no_probe", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "readout_exact_policy_rejected", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.rejectedSome },
  { name := "readout_local_probe_regression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.local, expected := ProgramOutcome.rejectedNone },
  { name := "readout_local_probe_nonregression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 2), require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "readout_local_probe_forward_equal", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "readout_exact_probe_forward_changed", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.equal, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.exact, expected := ProgramOutcome.rejectedNone },
  { name := "readout_custom_exact_nonregression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.exact, expected := ProgramOutcome.rejectedSome },
  { name := "readout_custom_empirical_no_probe", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.empirical, expected := ProgramOutcome.accepted },
  { name := "readout_out_of_bounds_error", applyOk := false, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.error },
  { name := "readout_probe_dimension_mismatch_error", applyOk := false, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.error },
  { name := "gate_empirical_improves", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, expected := ProgramOutcome.accepted },
  { name := "gate_empirical_no_improvement", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.empirical, expected := ProgramOutcome.rejectedNone },
  { name := "gate_empirical_probe_regresses", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.empirical, expected := ProgramOutcome.rejectedNone },
  { name := "gate_local_no_probe", applyOk := true, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.rejectedNone },
  { name := "gate_local_with_probe_rejected_level", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.local, expected := ProgramOutcome.rejectedSome },
  { name := "mixed_program_weakest_level", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, expected := ProgramOutcome.accepted },
  { name := "gate_empty_rows_error", applyOk := false, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.error }
]

theorem level_satisfies_agree : levelSatisfiesCases.all LevelSatisfiesCase.agree = true := by decide

theorem program_level_agree : programLevelCases.all ProgramLevelCase.agree = true := by decide

theorem policy_default_agree : policyCases.all PolicyCase.agree = true := by decide

theorem acceptance_agree : acceptanceCases.all AcceptanceCase.agree = true := by decide

end WeightProgramVectors

section WeightProgramTxVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

structure ReportCase where
  applyOk : Bool
  level : CertificateLevel
  hasProbe : Bool
  rule : ProbeRule
  forwardEqual : Bool
  lossBefore : Option Nat
  lossAfter : Option Nat
  require : CertificateLevel
  outcome : ProgramOutcome
  hasReport : Bool
  accepted : Bool
  committed : Bool
  rolledBack : Bool
  hasCertificate : Bool
  finalEqualsBefore : Bool
  finalEqualsCandidate : Bool
  deriving DecidableEq

def ReportCase.agree (c : ReportCase) : Bool :=
  let outcome := acceptanceModel c.applyOk c.level c.hasProbe c.rule c.forwardEqual
    c.lossBefore c.lossAfter c.require
  let report := reportModel outcome
  let finalOk :=
    match outcome with
    | .accepted => c.finalEqualsCandidate
    | _ => c.finalEqualsBefore
  decide (c.outcome = outcome) &&
    decide (c.hasReport = report.hasReport) &&
    decide (c.accepted = report.accepted) &&
    decide (c.committed = report.committed) &&
    decide (c.rolledBack = report.rolledBack) &&
    decide (c.hasCertificate = report.hasCertificate) &&
    finalOk

def reportCases : List ReportCase := [
  { applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.exact, hasProbe := true, rule := ProbeRule.equal, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.exact, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := true },
  { applyOk := false, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.rejectedSome, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.local, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 2), require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.equal, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.exact, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.exact, outcome := ProgramOutcome.rejectedSome, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.empirical, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { applyOk := false, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := false, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.empirical, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := true },
  { applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.empirical, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.local, outcome := ProgramOutcome.rejectedSome, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := false },
  { applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { applyOk := false, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false }
]

theorem report_agree : reportCases.all ReportCase.agree = true := by decide

end WeightProgramTxVectors

section WeightProgramCertVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

structure CertCase where
  name : String
  sealOk : Bool
  level : CertificateLevel
  programLevel : CertificateLevel
  programDigestOk : Bool
  beforeDigestOk : Bool
  afterDigestOk : Bool
  forwardBefore : Bool
  forwardAfter : Bool
  lossBefore : Bool
  lossAfter : Bool
  forwardEqual : Bool
  lossEqual : Bool
  lossDeclined : Bool
  reason : VerifyReason
  deriving DecidableEq

def CertCase.agree (c : CertCase) : Bool :=
  let facts : CertificateFacts :=
    { sealOk := c.sealOk, level := c.level, programLevel := c.programLevel,
      programDigestOk := c.programDigestOk, beforeDigestOk := c.beforeDigestOk,
      afterDigestOk := c.afterDigestOk, forwardBefore := c.forwardBefore,
      forwardAfter := c.forwardAfter, lossBefore := c.lossBefore,
      lossAfter := c.lossAfter, forwardEqual := c.forwardEqual, lossEqual := c.lossEqual, lossDeclined := c.lossDeclined }
  decide (verifyReason facts = c.reason)

def certCases : List CertCase := [
  { name := "gauge_exact_no_probe", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "gauge_exact_with_probe", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := true, forwardAfter := true, lossBefore := true, lossAfter := true, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "readout_local_no_probe", sealOk := true, level := CertificateLevel.local, programLevel := CertificateLevel.local, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "readout_local_probe_nonregression", sealOk := true, level := CertificateLevel.local, programLevel := CertificateLevel.local, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := true, forwardAfter := true, lossBefore := true, lossAfter := true, forwardEqual := false, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "gate_empirical_improves", sealOk := true, level := CertificateLevel.empirical, programLevel := CertificateLevel.empirical, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := true, forwardAfter := true, lossBefore := true, lossAfter := true, forwardEqual := false, lossEqual := false, lossDeclined := true, reason := VerifyReason.ok },
  { name := "seal_mismatch", sealOk := false, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := false, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.sealMismatch },
  { name := "level_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.local, programDigestOk := false, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.levelMismatch },
  { name := "program_digest_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := false, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.programDigestMismatch },
  { name := "before_digest_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := false, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.beforeDigestMismatch },
  { name := "after_digest_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := true, afterDigestOk := false, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.afterDigestMismatch }
]

theorem certificate_verify_agree : certCases.all CertCase.agree = true := by decide

end WeightProgramCertVectors

section WeightProgramEditVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

def layerRowsAt (net : WLayers) (i : Nat) : Nat :=
  match net[i]? with | some L => L.rows | none => 0

def layerColsAt (net : WLayers) (i : Nat) : Nat :=
  match net[i]? with | some L => L.cols | none => 0

def layerWAt (net : WLayers) (i : Nat) : List WTrit :=
  match net[i]? with | some L => L.w | none => []

def readoutFixture : WLayers := [
  { rows := 2, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero],
    b := [WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000] },
  { rows := 2, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.pos],
    b := [WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000] }
]

structure ReadoutCase where
  name : String
  cls : Nat
  feat : Nat
  to : WTrit
  ok : Bool
  rows0 : Nat
  cols0 : Nat
  w0 : List WTrit
  rows1 : Nat
  cols1 : Nat
  w1 : List WTrit
  deriving DecidableEq

def ReadoutCase.agree (c : ReadoutCase) : Bool :=
  match applyReadout readoutFixture c.cls c.feat c.to with
  | none => !c.ok
  | some net' =>
      c.ok && decide (net'.length = 2) &&
        decide (layerRowsAt net' 0 = c.rows0) &&
        decide (layerColsAt net' 0 = c.cols0) &&
        decide (layerWAt net' 0 = c.w0) &&
        decide (layerRowsAt net' 1 = c.rows1) &&
        decide (layerColsAt net' 1 = c.cols1) &&
        decide (layerWAt net' 1 = c.w1)

def readoutCases : List ReadoutCase := [
  { name := "readout_in_bounds_0", cls := 0, feat := 0, to := WTrit.neg, ok := true, rows0 := 2, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero], rows1 := 2, cols1 := 2, w1 := [WTrit.neg, WTrit.zero, WTrit.neg, WTrit.pos] },
  { name := "readout_in_bounds_1", cls := 1, feat := 1, to := WTrit.pos, ok := true, rows0 := 2, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero], rows1 := 2, cols1 := 2, w1 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.pos] },
  { name := "readout_in_bounds_2", cls := 1, feat := 0, to := WTrit.zero, ok := true, rows0 := 2, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero], rows1 := 2, cols1 := 2, w1 := [WTrit.pos, WTrit.zero, WTrit.zero, WTrit.pos] },
  { name := "readout_class_oob", cls := 2, feat := 0, to := WTrit.neg, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "readout_feature_oob", cls := 0, feat := 2, to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] }
]

theorem readout_edit_agree : readoutCases.all ReadoutCase.agree = true := by decide

def gateFixture : WLayers := [
  { rows := 3, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero, WTrit.zero, WTrit.pos],
    b := [WTrit.zero, WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000, 0x3F800000] },
  { rows := 1, cols := 3, w := [WTrit.pos, WTrit.zero, WTrit.neg],
    b := [WTrit.zero], scales := [0x3F800000] }
]

structure GateCase where
  name : String
  layer : Nat
  rows : List Nat
  cols : List Nat
  to : WTrit
  ok : Bool
  rows0 : Nat
  cols0 : Nat
  w0 : List WTrit
  rows1 : Nat
  cols1 : Nat
  w1 : List WTrit
  deriving DecidableEq

def GateCase.agree (c : GateCase) : Bool :=
  match applyGate gateFixture c.layer c.rows c.cols c.to with
  | none => !c.ok
  | some net' =>
      c.ok && decide (net'.length = 2) &&
        decide (layerRowsAt net' 0 = c.rows0) &&
        decide (layerColsAt net' 0 = c.cols0) &&
        decide (layerWAt net' 0 = c.w0) &&
        decide (layerRowsAt net' 1 = c.rows1) &&
        decide (layerColsAt net' 1 = c.cols1) &&
        decide (layerWAt net' 1 = c.w1)

def gateCases : List GateCase := [
  { name := "gate_rows_0_2_cols_0_1", layer := 0, rows := [0, 2], cols := [0, 1], to := WTrit.neg, ok := true, rows0 := 3, cols0 := 2, w0 := [WTrit.neg, WTrit.neg, WTrit.neg, WTrit.zero, WTrit.neg, WTrit.neg], rows1 := 1, cols1 := 3, w1 := [WTrit.pos, WTrit.zero, WTrit.neg] },
  { name := "gate_duplicate_rows_cols", layer := 0, rows := [0, 0, 2], cols := [1, 1], to := WTrit.pos, ok := true, rows0 := 3, cols0 := 2, w0 := [WTrit.pos, WTrit.pos, WTrit.neg, WTrit.zero, WTrit.zero, WTrit.pos], rows1 := 1, cols1 := 3, w1 := [WTrit.pos, WTrit.zero, WTrit.neg] },
  { name := "gate_output_layer", layer := 1, rows := [0], cols := [1, 2], to := WTrit.neg, ok := true, rows0 := 3, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero, WTrit.zero, WTrit.pos], rows1 := 1, cols1 := 3, w1 := [WTrit.pos, WTrit.neg, WTrit.neg] },
  { name := "gate_empty_rows", layer := 0, rows := [], cols := [0], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_empty_cols", layer := 0, rows := [0], cols := [], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_row_oob", layer := 0, rows := [3], cols := [0], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_col_oob", layer := 0, rows := [0], cols := [2], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_layer_oob", layer := 2, rows := [0], cols := [0], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] }
]

theorem gate_edit_agree : gateCases.all GateCase.agree = true := by decide

end WeightProgramEditVectors

end WspVectors
