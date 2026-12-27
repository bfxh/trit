/-
trit-formal / WSPProgram.lean

`trit-wspace::program` 的控制流模型：单步 `Program::run` 的前置检查 / 补丁应用 /
后置检查与回滚，以及 `Script::run` 的序列原子回滚、条件分支和错误传播。

模型聚焦控制流与报告字段：`readBefore` / `applyOk` 代表探针前向读取与补丁事务应用
是否成功；`beforeOk` / `afterOk` 代表前置与后置行为条件是否成立；行为指纹作为
`Nat` 传入而不在 Lean 内计算 FNV-1a。回滚把状态恢复为执行前状态，对应 Rust
`Journal::undo` 的逐位还原（由 WspJournal / WspNetJournal 覆盖）。
-/
import Init.Data.Repr
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace ProgramModel

/-- `Program::run` 返回的 `Report` 字段（不含 name 与 cost）。 -/
structure ReportModel where
  /-- 补丁是否被应用过（前置不成立时为 `false`）。 -/
  applied : Bool
  /-- 后置不成立而回滚。 -/
  rolledBack : Bool
  /-- 前置条件是否成立。 -/
  beforeOk : Bool
  /-- 应用后的行为是否满足后置条件。 -/
  afterOk : Bool
  /-- 执行前行为指纹。 -/
  beforeSignature : Nat
  /-- 补丁应用后、回滚前的行为指纹。 -/
  changedSignature : Nat
  /-- 最终行为指纹。 -/
  finalSignature : Nat
  deriving DecidableEq, Repr

/-- `Report::failed`：未应用或发生回滚才算失败。 -/
def ReportModel.failed (report : ReportModel) : Bool :=
  !report.applied || report.rolledBack

/-- 单步执行的抽象输入事实（由 Rust 实跑结果抽取）。 -/
structure ProgramFacts where
  /-- `Behavior::of` 在补丁前成功。 -/
  readBefore : Bool
  /-- 前置行为条件成立（无前置条件时为 `true`）。 -/
  beforeOk : Bool
  /-- `Patch::apply` 事务成功。 -/
  applyOk : Bool
  /-- 后置行为条件成立（无后置条件时为 `true`）。 -/
  afterOk : Bool
  /-- 补丁应用后的行为指纹。 -/
  changedSignature : Nat
  deriving DecidableEq, Repr

/-- 抽象网络状态：只保留行为指纹；回滚恢复原状态。 -/
structure State where
  /-- 当前网络在探针上的行为指纹。 -/
  signature : Nat
  deriving DecidableEq, Repr

/-- 单步执行结果：`error` 对应 Rust `Err`，`ok` 携带报告与终态。 -/
inductive ProgramRun where
  /-- 行为读取或补丁应用失败；网络保持原样。 -/
  | error (state : State)
  /-- 执行结束并生成报告。 -/
  | ok (report : ReportModel) (state : State)
  deriving DecidableEq, Repr

/-- `Program::run` 的控制流模型。 -/
def runProgram (state : State) (facts : ProgramFacts) : ProgramRun :=
  if !facts.readBefore then
    .error state
  else if !facts.beforeOk then
    .ok
      { applied := false
        rolledBack := false
        beforeOk := false
        afterOk := false
        beforeSignature := state.signature
        changedSignature := state.signature
        finalSignature := state.signature }
      state
  else if !facts.applyOk then
    .error state
  else if !facts.afterOk then
    .ok
      { applied := true
        rolledBack := true
        beforeOk := true
        afterOk := false
        beforeSignature := state.signature
        changedSignature := facts.changedSignature
        finalSignature := state.signature }
      state
  else
    .ok
      { applied := true
        rolledBack := false
        beforeOk := true
        afterOk := true
        beforeSignature := state.signature
        changedSignature := facts.changedSignature
        finalSignature := facts.changedSignature }
      { signature := facts.changedSignature }

/-- 组合脚本树：单步、序列或条件分支（对应 Rust `Script` / `Kind`）。 -/
inductive ScriptModel where
  /-- 单步程序。 -/
  | step (facts : ProgramFacts)
  /-- 序列；`atomic = true` 时失败整体回滚。 -/
  | sequence (atomic : Bool) (steps : List ScriptModel)
  /-- 条件分支；`readOk` 为行为读取成功，`matched` 为当前行为等于期望。 -/
  | when (readOk matched : Bool) (thenScript : ScriptModel)
      (otherwise : Option ScriptModel)
  deriving Repr

/-- 脚本报告的抽象视图（不含 name）。 -/
inductive ScriptReportModel where
  /-- 单步报告。 -/
  | step (report : ReportModel)
  /-- 序列报告。 -/
  | sequence (atomic : Bool) (steps : List ScriptReportModel)
      (rolledBack : Bool) (finalSignature : Nat)
  /-- 条件分支报告。 -/
  | when (matched : Bool) (chosen : Option ScriptReportModel)
      (finalSignature : Nat)
  deriving Repr

/-- `ScriptReport::failed`：单步失败、原子序列回滚或选中分支失败。 -/
def ScriptReportModel.failed : ScriptReportModel → Bool
  | .step report => report.failed
  | .sequence _ _ rolledBack _ => rolledBack
  | .when _ (some report) _ => report.failed
  | .when _ none _ => false

/-- 序列循环的中间结果：出错时保持出错子步骤留下的状态。 -/
inductive SeqLoopResult where
  /-- 某个子步骤返回错误。 -/
  | error (state : State)
  /-- 循环结束（或提前因失败停止）。 -/
  | done (reports : List ScriptReportModel) (failed : Bool) (state : State)
  deriving Repr

/-- 脚本执行结果：`error` 对应 Rust `Err`，`ok` 携带报告与终态。 -/
inductive ScriptRun where
  /-- 任一子步骤返回错误。 -/
  | error (state : State)
  /-- 执行结束并生成树形报告。 -/
  | ok (report : ScriptReportModel) (state : State)
  deriving Repr

mutual
/-- 脚本树的布尔相等判定（Lean 4.37 的 `deriving DecidableEq` 拒绝嵌套递归字段）。 -/
def decEqScriptModel : (a b : ScriptModel) → Decidable (a = b)
  | .step f1, .step f2 =>
      if h : f1 = f2 then isTrue (by rw [h])
      else isFalse (by intro hx; injection hx with h'; exact h h')
  | .step _, .sequence _ _ => isFalse (by intro h; cases h)
  | .step _, .when _ _ _ _ => isFalse (by intro h; cases h)
  | .sequence _ _, .step _ => isFalse (by intro h; cases h)
  | .sequence a1 s1, .sequence a2 s2 =>
      if ha : a1 = a2 then
        match decEqScriptModelList s1 s2 with
        | isTrue hs => isTrue (by rw [ha, hs])
        | isFalse hs => isFalse (by intro h; injection h with _ hs'; exact hs hs')
      else isFalse (by intro h; injection h with ha' _; exact ha ha')
  | .sequence _ _, .when _ _ _ _ => isFalse (by intro h; cases h)
  | .when _ _ _ _, .step _ => isFalse (by intro h; cases h)
  | .when _ _ _ _, .sequence _ _ => isFalse (by intro h; cases h)
  | .when r1 m1 t1 o1, .when r2 m2 t2 o2 =>
      if hr : r1 = r2 then
        if hm : m1 = m2 then
          match decEqScriptModel t1 t2 with
          | isFalse ht => isFalse (by intro h; injection h with _ _ ht' _; exact ht ht')
          | isTrue ht =>
              match o1, o2 with
              | none, none => isTrue (by rw [hr, hm, ht])
              | some a, some b =>
                  match decEqScriptModel a b with
                  | isTrue hb => isTrue (by rw [hr, hm, ht, hb])
                  | isFalse hb =>
                      isFalse (by
                        intro h
                        injection h with _ _ _ ho
                        injection ho with hab
                        exact hb hab)
              | none, some _ => isFalse (by
                  intro h; injection h with _ _ _ ho; cases ho)
              | some _, none => isFalse (by
                  intro h; injection h with _ _ _ ho; cases ho)
        else isFalse (by intro h; injection h with _ hm' _ _; exact hm hm')
      else isFalse (by intro h; injection h with hr' _ _ _; exact hr hr')

/-- 脚本列表逐项相等判定。 -/
def decEqScriptModelList : (xs ys : List ScriptModel) → Decidable (xs = ys)
  | [], [] => isTrue rfl
  | [], _ :: _ => isFalse (by intro h; cases h)
  | _ :: _, [] => isFalse (by intro h; cases h)
  | x :: xs, y :: ys =>
      match decEqScriptModel x y, decEqScriptModelList xs ys with
      | isTrue hx, isTrue hxs => isTrue (by rw [hx, hxs])
      | isFalse hx, _ => isFalse (by intro h; injection h with h1 h2; exact hx h1)
      | _, isFalse hxs => isFalse (by intro h; injection h with h1 h2; exact hxs h2)
end

instance : DecidableEq ScriptModel := decEqScriptModel

mutual
/-- 脚本报告树的相等判定。 -/
def decEqScriptReportModel : (a b : ScriptReportModel) → Decidable (a = b)
  | .step r1, .step r2 =>
      if h : r1 = r2 then isTrue (by rw [h])
      else isFalse (by intro hx; injection hx with h'; exact h h')
  | .step _, .sequence _ _ _ _ => isFalse (by intro h; cases h)
  | .step _, .when _ _ _ => isFalse (by intro h; cases h)
  | .sequence _ _ _ _, .step _ => isFalse (by intro h; cases h)
  | .sequence a1 s1 rb1 f1, .sequence a2 s2 rb2 f2 =>
      if ha : a1 = a2 then
        if hrb : rb1 = rb2 then
          if hf : f1 = f2 then
            match decEqScriptReportModelList s1 s2 with
            | isTrue hs => isTrue (by rw [ha, hrb, hf, hs])
            | isFalse hs => isFalse (by
                intro h; injection h with _ hs' _ _; exact hs hs')
          else isFalse (by intro h; injection h with _ _ _ hf'; exact hf hf')
        else isFalse (by intro h; injection h with _ _ hrb' _; exact hrb hrb')
      else isFalse (by intro h; injection h with ha' _ _ _; exact ha ha')
  | .sequence _ _ _ _, .when _ _ _ => isFalse (by intro h; cases h)
  | .when _ _ _, .step _ => isFalse (by intro h; cases h)
  | .when _ _ _, .sequence _ _ _ _ => isFalse (by intro h; cases h)
  | .when m1 c1 f1, .when m2 c2 f2 =>
      if hm : m1 = m2 then
        if hf : f1 = f2 then
          match c1, c2 with
          | none, none => isTrue (by rw [hm, hf])
          | some a, some b =>
              match decEqScriptReportModel a b with
              | isTrue hb => isTrue (by rw [hm, hf, hb])
              | isFalse hb =>
                  isFalse (by
                    intro h
                    injection h with _ hc _
                    injection hc with hab
                    exact hb hab)
          | none, some _ => isFalse (by
              intro h; injection h with _ hc _; cases hc)
          | some _, none => isFalse (by
              intro h; injection h with _ hc _; cases hc)
        else isFalse (by intro h; injection h with _ _ hf'; exact hf hf')
      else isFalse (by intro h; injection h with hm' _ _; exact hm hm')

/-- 报告列表逐项相等判定。 -/
def decEqScriptReportModelList :
    (xs ys : List ScriptReportModel) → Decidable (xs = ys)
  | [], [] => isTrue rfl
  | [], _ :: _ => isFalse (by intro h; cases h)
  | _ :: _, [] => isFalse (by intro h; cases h)
  | x :: xs, y :: ys =>
      match decEqScriptReportModel x y, decEqScriptReportModelList xs ys with
      | isTrue hx, isTrue hxs => isTrue (by rw [hx, hxs])
      | isFalse hx, _ => isFalse (by intro h; injection h with h1 h2; exact hx h1)
      | _, isFalse hxs => isFalse (by intro h; injection h with h1 h2; exact hxs h2)
end

instance : DecidableEq ScriptReportModel := decEqScriptReportModel
deriving instance DecidableEq for SeqLoopResult
deriving instance DecidableEq for ScriptRun

mutual
/-- `Script::run` 的控制流模型。 -/
def runScript : ScriptModel → State → ScriptRun
  | .step facts, state =>
      match runProgram state facts with
      | .error next => .error next
      | .ok report next => .ok (.step report) next
  | .sequence atomic steps, state =>
      match runSequenceLoop steps state with
      | .error next => .error (if atomic then state else next)
      | .done reports failed finalState =>
          let rolledBack := failed && atomic
          let endState := if rolledBack then state else finalState
          .ok (.sequence atomic reports rolledBack endState.signature) endState
  | .when readOk matched thenScript otherwise, state =>
      if !readOk then
        .error state
      else if matched then
        match runScript thenScript state with
        | .error next => .error next
        | .ok report next =>
            .ok (.when true (some report) next.signature) next
      else
        match otherwise with
        | none => .ok (.when false none state.signature) state
        | some other =>
            match runScript other state with
            | .error next => .error next
            | .ok report next =>
                .ok (.when false (some report) next.signature) next


/-- 从左到右执行序列，遇到失败立即停止；错误携带出错子步骤留下的状态，由外层
`sequence` 按 `atomic` 决定是否恢复入口快照。 -/
def runSequenceLoop : List ScriptModel → State → SeqLoopResult
  | [], state => .done [] false state
  | script :: rest, state =>
      match runScript script state with
      | .error next => .error next
      | .ok report next =>
          if report.failed then
            .done [report] true next
          else
            match runSequenceLoop rest next with
            | .error finalState => .error finalState
            | .done reports failed finalState =>
                .done (report :: reports) failed finalState
end

/-! ### 单步程序性质 -/

theorem runProgram_read_error (state : State) (facts : ProgramFacts)
    (h : facts.readBefore = false) :
    runProgram state facts = .error state := by
  simp [runProgram, h]

theorem runProgram_before_blocked (state : State) (facts : ProgramFacts)
    (hr : facts.readBefore = true) (hb : facts.beforeOk = false) :
    runProgram state facts =
      .ok
        { applied := false
          rolledBack := false
          beforeOk := false
          afterOk := false
          beforeSignature := state.signature
          changedSignature := state.signature
          finalSignature := state.signature }
        state := by
  simp [runProgram, hr, hb]

theorem runProgram_apply_error (state : State) (facts : ProgramFacts)
    (hr : facts.readBefore = true) (hb : facts.beforeOk = true)
    (ha : facts.applyOk = false) :
    runProgram state facts = .error state := by
  simp [runProgram, hr, hb, ha]

theorem runProgram_after_failed_rolls_back (state : State) (facts : ProgramFacts)
    (hr : facts.readBefore = true) (hb : facts.beforeOk = true)
    (ha : facts.applyOk = true) (hf : facts.afterOk = false) :
    runProgram state facts =
      .ok
        { applied := true
          rolledBack := true
          beforeOk := true
          afterOk := false
          beforeSignature := state.signature
          changedSignature := facts.changedSignature
          finalSignature := state.signature }
        state := by
  simp [runProgram, hr, hb, ha, hf]

theorem runProgram_success_commits (state : State) (facts : ProgramFacts)
    (hr : facts.readBefore = true) (hb : facts.beforeOk = true)
    (ha : facts.applyOk = true) (hf : facts.afterOk = true) :
    runProgram state facts =
      .ok
        { applied := true
          rolledBack := false
          beforeOk := true
          afterOk := true
          beforeSignature := state.signature
          changedSignature := facts.changedSignature
          finalSignature := facts.changedSignature }
        { signature := facts.changedSignature } := by
  simp [runProgram, hr, hb, ha, hf]

theorem runProgram_success_report_failed_false (state : State)
    (facts : ProgramFacts)
    (hr : facts.readBefore = true) (hb : facts.beforeOk = true)
    (ha : facts.applyOk = true) (hf : facts.afterOk = true) :
    ∃ report : ReportModel,
      runProgram state facts = .ok report { signature := facts.changedSignature } ∧
        report.failed = false := by
  refine ⟨{
    applied := true
    rolledBack := false
    beforeOk := true
    afterOk := true
    beforeSignature := state.signature
    changedSignature := facts.changedSignature
    finalSignature := facts.changedSignature }, ?_, rfl⟩
  rw [runProgram_success_commits state facts hr hb ha hf]

theorem runProgram_after_failed_report_failed (state : State) (facts : ProgramFacts)
    (hr : facts.readBefore = true) (hb : facts.beforeOk = true)
    (ha : facts.applyOk = true) (hf : facts.afterOk = false) :
    ∃ report : ReportModel,
      runProgram state facts = .ok report state ∧
        report.failed = true ∧ report.finalSignature = state.signature := by
  refine ⟨{
    applied := true
    rolledBack := true
    beforeOk := true
    afterOk := false
    beforeSignature := state.signature
    changedSignature := facts.changedSignature
    finalSignature := state.signature }, ?_, rfl, rfl⟩
  rw [runProgram_after_failed_rolls_back state facts hr hb ha hf]

theorem runProgram_before_blocked_report_failed (state : State) (facts : ProgramFacts)
    (hr : facts.readBefore = true) (hb : facts.beforeOk = false) :
    ∃ report : ReportModel,
      runProgram state facts = .ok report state ∧
        report.failed = true ∧ report.finalSignature = state.signature := by
  refine ⟨{
    applied := false
    rolledBack := false
    beforeOk := false
    afterOk := false
    beforeSignature := state.signature
    changedSignature := state.signature
    finalSignature := state.signature }, ?_, rfl, rfl⟩
  rw [runProgram_before_blocked state facts hr hb]

/-! ### 脚本性质 -/

/-- 单步脚本原样透传单步结果。 -/
theorem runScript_step_eq (facts : ProgramFacts) (state : State) :
    runScript (.step facts) state =
      match runProgram state facts with
      | .error next => .error next
      | .ok report next => .ok (.step report) next := by
  unfold runScript; simp

/-- 原子序列遇到子步骤 `Err` 时恢复入口快照，只把错误传出。 -/
theorem runScript_sequence_atomic_error_rolls_back (steps : List ScriptModel)
    (state : State) (next : State)
    (h : runSequenceLoop steps state = .error next) :
    runScript (.sequence true steps) state = .error state := by
  unfold runScript; simp [h]

/-- 非原子序列遇到子步骤 `Err` 时保留出错子步骤留下的状态原样传出。 -/
theorem runScript_sequence_non_atomic_error_keeps (steps : List ScriptModel)
    (state : State) (next : State)
    (h : runSequenceLoop steps state = .error next) :
    runScript (.sequence false steps) state = .error next := by
  unfold runScript; simp [h]

/-- 原子序列因失败而回滚时，终态回到入口状态。 -/
theorem runScript_sequence_atomic_rolls_back (steps : List ScriptModel) (state : State)
    (reports : List ScriptReportModel) (finalState : State)
    (h : runSequenceLoop steps state =
      .done reports true finalState) :
    runScript (.sequence true steps) state =
      .ok (.sequence true reports true state.signature) state := by
  unfold runScript; simp [h]

/-- 非原子序列失败时保留循环结束时的状态，不回滚。 -/
theorem runScript_sequence_non_atomic_keeps_state (steps : List ScriptModel)
    (state : State) (reports : List ScriptReportModel) (finalState : State)
    (h : runSequenceLoop steps state =
      .done reports true finalState) :
    runScript (.sequence false steps) state =
      .ok (.sequence false reports false finalState.signature) finalState := by
  unfold runScript; simp [h]

/-- 序列全部成功时，原子与非原子都不回滚。 -/
theorem runScript_sequence_success (steps : List ScriptModel) (state : State)
    (atomic : Bool) (reports : List ScriptReportModel) (finalState : State)
    (h : runSequenceLoop steps state =
      .done reports false finalState) :
    runScript (.sequence atomic steps) state =
      .ok (.sequence atomic reports false finalState.signature) finalState := by
  unfold runScript; simp [h]

/-- 条件分支行为读取失败时返回错误且状态不变。 -/
theorem runScript_when_read_error (state : State) (matched : Bool)
    (thenScript : ScriptModel) (otherwise : Option ScriptModel) :
    runScript (.when false matched thenScript otherwise) state = .error state := by
  unfold runScript; simp

/-- 条件成立时执行 `then` 分支；报告携带子报告与该分支的终态指纹。 -/
theorem runScript_when_matched (state : State) (thenScript : ScriptModel)
    (otherwise : Option ScriptModel) (report : ScriptReportModel) (next : State)
    (h : runScript thenScript state = .ok report next) :
    runScript (.when true true thenScript otherwise) state =
      .ok (.when true (some report) next.signature) next := by
  unfold runScript; simp [h]

/-- 条件不成立且无 `otherwise` 时不执行分支，状态不变。 -/
theorem runScript_when_unmatched_none (state : State) (thenScript : ScriptModel) :
    runScript (.when true false thenScript none) state =
      .ok (.when false none state.signature) state := by
  unfold runScript; simp

/-- 条件不成立时执行 `otherwise`；报告携带子报告与该分支的终态指纹。 -/
theorem runScript_when_unmatched_otherwise (state : State)
    (thenScript otherScript : ScriptModel) (report : ScriptReportModel)
    (next : State) (h : runScript otherScript state = .ok report next) :
    runScript (.when true false thenScript (some otherScript)) state =
      .ok (.when false (some report) next.signature) next := by
  unfold runScript; simp [h]

/-- 条件成立但 `then` 分支出错时，错误状态原样传出。 -/
theorem runScript_when_then_error (state : State) (thenScript : ScriptModel)
    (otherwise : Option ScriptModel) (next : State)
    (h : runScript thenScript state = .error next) :
    runScript (.when true true thenScript otherwise) state = .error next := by
  unfold runScript; simp [h]

/-- 条件不成立且 `otherwise` 出错时，错误状态原样传出。 -/
theorem runScript_when_otherwise_error (state : State) (thenScript otherScript : ScriptModel)
    (next : State) (h : runScript otherScript state = .error next) :
    runScript (.when true false thenScript (some otherScript)) state = .error next := by
  unfold runScript; simp [h]

/-- 序列报告的 `failed` 只看是否回滚，不看非原子序列里的步骤失败。 -/
theorem scriptReport_sequence_failed_iff (atomic : Bool)
    (reports : List ScriptReportModel) (rolledBack : Bool) (finalSignature : Nat) :
    (ScriptReportModel.sequence atomic reports rolledBack finalSignature).failed =
      rolledBack := by
  rfl

/-- 条件分支报告的 `failed` 只由选中分支决定；未选中分支时为 `false`。 -/
theorem scriptReport_when_failed (matched : Bool)
    (chosen : Option ScriptReportModel) (finalSignature : Nat) :
    (ScriptReportModel.when matched chosen finalSignature).failed =
      match chosen with
      | some report => report.failed
      | none => false := by
  cases chosen <;> rfl

end ProgramModel
end WSP
-- @proof-triple positive: runProgram_success_commits
-- @proof-triple negative: runProgram_after_failed_report_failed
-- @proof-triple hardened: runScript_sequence_atomic_rolls_back

end TritFormal