//! 生成 `WSPProgram` 的对拍向量：`Program::run` 的前置/后置/回滚/错误结果，以及
//! `Script::run` 的原子/非原子序列、条件分支、嵌套与错误传播。

use trit_wspace::codec::checksum;
use trit_wspace::{Behavior, Edit, Layer, Net, Oracle, Patch, Program, Script, ScriptReport, Trit};

#[derive(Clone, Debug)]
struct Facts {
    read_before: bool,
    before_ok: bool,
    apply_ok: bool,
    after_ok: bool,
    changed_sig: u64,
}

impl Facts {
    fn dummy() -> Self {
        Self {
            read_before: false,
            before_ok: false,
            apply_ok: false,
            after_ok: false,
            changed_sig: 0,
        }
    }
}

fn program_facts(net: &Net, program: &Program, oracle: &Oracle) -> Facts {
    let before_behavior = Behavior::of(net, oracle).ok();
    let read_before = before_behavior.is_some();
    let before_ok = match (&before_behavior, program.before()) {
        (Some(actual), Some(want)) => actual == want,
        (Some(_), None) => true,
        _ => false,
    };
    let mut apply_ok = false;
    let mut after_ok = false;
    let mut changed_sig = 0;
    if read_before && before_ok {
        apply_ok = program.patch().validate(net).is_ok();
        if apply_ok {
            let mut changed = net.clone();
            program
                .patch()
                .apply(&mut changed)
                .expect("validated patch applies");
            if let Ok(behavior) = Behavior::of(&changed, oracle) {
                changed_sig = behavior.signature();
                after_ok = program.after().is_none_or(|want| want == &behavior);
            }
        }
    }
    Facts {
        read_before,
        before_ok,
        apply_ok,
        after_ok,
        changed_sig,
    }
}

fn render_facts(facts: &Facts) -> String {
    format!(
        "{{ readBefore := {}, beforeOk := {}, applyOk := {}, afterOk := {}, \
         changedSignature := {} }}",
        facts.read_before, facts.before_ok, facts.apply_ok, facts.after_ok, facts.changed_sig
    )
}

fn render_report(report: &trit_wspace::Report) -> String {
    format!(
        "{{ applied := {}, rolledBack := {}, beforeOk := {}, afterOk := {}, \
         beforeSignature := {}, changedSignature := {}, finalSignature := {} }}",
        report.applied,
        report.rolled_back,
        report.before_ok,
        report.after_ok,
        report.before_signature,
        report.changed_signature,
        report.final_signature,
    )
}

fn behavior_signature(net: &Net, oracle: &Oracle) -> u64 {
    Behavior::of(net, oracle)
        .map(|behavior| behavior.signature())
        .unwrap_or(0)
}

fn program_outcome(net: &Net, program: &Program, oracle: &Oracle) -> String {
    let mut work = net.clone();
    match program.run(&mut work, oracle) {
        Ok(report) => {
            if let Ok(behavior) = Behavior::of(&work, oracle) {
                assert_eq!(behavior.signature(), report.final_signature);
            }
            format!(
                "ProgramRun.ok ({}) {{ signature := {} }}",
                render_report(&report),
                report.final_signature
            )
        }
        Err(_) => {
            assert_eq!(
                checksum(&work),
                checksum(net),
                "program error must leave the net unchanged"
            );
            format!(
                "ProgramRun.error {{ signature := {} }}",
                behavior_signature(&work, oracle)
            )
        }
    }
}

fn program_case(name: &str, net: &Net, program: &Program, oracle: &Oracle) -> String {
    let facts = program_facts(net, program, oracle);
    let initial_sig = behavior_signature(net, oracle);
    format!(
        "  {{ name := \"{}\", initialSig := {}, readBefore := {}, beforeOk := {}, \
         applyOk := {}, afterOk := {}, changedSig := {}, outcome := {} }}",
        name,
        initial_sig,
        facts.read_before,
        facts.before_ok,
        facts.apply_ok,
        facts.after_ok,
        facts.changed_sig,
        program_outcome(net, program, oracle),
    )
}

#[derive(Clone)]
enum ScriptSpec {
    Step(Program),
    Sequence {
        atomic: bool,
        steps: Vec<ScriptSpec>,
    },
    When {
        expected: Behavior,
        then_spec: Box<ScriptSpec>,
        otherwise: Option<Box<ScriptSpec>>,
    },
}

#[derive(Clone)]
enum ModelScript {
    Step(Facts),
    Sequence {
        atomic: bool,
        steps: Vec<ModelScript>,
    },
    When {
        read_ok: bool,
        matched: bool,
        then_script: Box<ModelScript>,
        otherwise: Option<Box<ModelScript>>,
    },
}

struct ModelOutcome {
    model: ModelScript,
    is_error: bool,
    report_failed: bool,
}

fn dummy_model(spec: &ScriptSpec) -> ModelScript {
    match spec {
        ScriptSpec::Step(_) => ModelScript::Step(Facts::dummy()),
        ScriptSpec::Sequence { atomic, steps } => ModelScript::Sequence {
            atomic: *atomic,
            steps: steps.iter().map(dummy_model).collect(),
        },
        ScriptSpec::When {
            then_spec,
            otherwise,
            ..
        } => ModelScript::When {
            read_ok: false,
            matched: false,
            then_script: Box::new(dummy_model(then_spec)),
            otherwise: otherwise.as_ref().map(|other| Box::new(dummy_model(other))),
        },
    }
}

fn model_run(spec: &ScriptSpec, net: &mut Net, oracle: &Oracle) -> ModelOutcome {
    match spec {
        ScriptSpec::Step(program) => {
            let facts = program_facts(net, program, oracle);
            let mut work = net.clone();
            match program.run(&mut work, oracle) {
                Ok(report) => {
                    *net = work;
                    ModelOutcome {
                        model: ModelScript::Step(facts),
                        is_error: false,
                        report_failed: !report.applied || report.rolled_back,
                    }
                }
                Err(_) => {
                    assert_eq!(checksum(&work), checksum(net));
                    ModelOutcome {
                        model: ModelScript::Step(facts),
                        is_error: true,
                        report_failed: false,
                    }
                }
            }
        }
        ScriptSpec::Sequence { atomic, steps } => {
            let snapshot = atomic.then(|| net.clone());
            let mut models = Vec::with_capacity(steps.len());
            let mut failed = false;
            let mut errored = false;
            for step in steps {
                if failed || errored {
                    models.push(dummy_model(step));
                    continue;
                }
                let outcome = model_run(step, net, oracle);
                models.push(outcome.model);
                if outcome.is_error {
                    errored = true;
                } else if outcome.report_failed {
                    failed = true;
                }
            }
            let rolled_back = failed && *atomic;
            if rolled_back {
                *net = snapshot.expect("atomic snapshot");
            }
            ModelOutcome {
                model: ModelScript::Sequence {
                    atomic: *atomic,
                    steps: models,
                },
                is_error: errored,
                report_failed: rolled_back,
            }
        }
        ScriptSpec::When {
            expected,
            then_spec,
            otherwise,
        } => match Behavior::of(net, oracle) {
            Err(_) => ModelOutcome {
                model: ModelScript::When {
                    read_ok: false,
                    matched: false,
                    then_script: Box::new(dummy_model(then_spec)),
                    otherwise: otherwise.as_ref().map(|other| Box::new(dummy_model(other))),
                },
                is_error: true,
                report_failed: false,
            },
            Ok(behavior) => {
                let matched = &behavior == expected;
                if matched {
                    let outcome = model_run(then_spec, net, oracle);
                    ModelOutcome {
                        model: ModelScript::When {
                            read_ok: true,
                            matched: true,
                            then_script: Box::new(outcome.model),
                            otherwise: otherwise.as_ref().map(|other| Box::new(dummy_model(other))),
                        },
                        is_error: outcome.is_error,
                        report_failed: outcome.report_failed,
                    }
                } else if let Some(other) = otherwise {
                    let outcome = model_run(other, net, oracle);
                    ModelOutcome {
                        model: ModelScript::When {
                            read_ok: true,
                            matched: false,
                            then_script: Box::new(dummy_model(then_spec)),
                            otherwise: Some(Box::new(outcome.model)),
                        },
                        is_error: outcome.is_error,
                        report_failed: outcome.report_failed,
                    }
                } else {
                    ModelOutcome {
                        model: ModelScript::When {
                            read_ok: true,
                            matched: false,
                            then_script: Box::new(dummy_model(then_spec)),
                            otherwise: None,
                        },
                        is_error: false,
                        report_failed: false,
                    }
                }
            }
        },
    }
}

fn render_model_script(model: &ModelScript) -> String {
    match model {
        ModelScript::Step(facts) => format!("(ScriptModel.step {})", render_facts(facts)),
        ModelScript::Sequence { atomic, steps } => format!(
            "(ScriptModel.sequence {} [{}])",
            atomic,
            steps
                .iter()
                .map(render_model_script)
                .collect::<Vec<_>>()
                .join(", ")
        ),
        ModelScript::When {
            read_ok,
            matched,
            then_script,
            otherwise,
        } => format!(
            "(ScriptModel.when {} {} {} {})",
            read_ok,
            matched,
            render_model_script(then_script),
            match otherwise {
                Some(other) => format!("(some {})", render_model_script(other)),
                None => "none".to_owned(),
            }
        ),
    }
}

fn build_script(spec: &ScriptSpec) -> Script {
    match spec {
        ScriptSpec::Step(program) => Script::step(program.clone()),
        ScriptSpec::Sequence { atomic, steps } => {
            Script::sequence("seq", steps.iter().map(build_script).collect()).atomic(*atomic)
        }
        ScriptSpec::When {
            expected,
            then_spec,
            otherwise,
        } => Script::when(
            "when",
            expected.clone(),
            build_script(then_spec),
            otherwise.as_ref().map(|other| build_script(other)),
        ),
    }
}

fn render_script_report(report: &ScriptReport) -> String {
    match report {
        ScriptReport::Step(report) => {
            format!("(ScriptReportModel.step {})", render_report(report))
        }
        ScriptReport::Sequence {
            atomic,
            steps,
            rolled_back,
            final_signature,
            ..
        } => format!(
            "(ScriptReportModel.sequence {} [{}] {} {})",
            atomic,
            steps
                .iter()
                .map(render_script_report)
                .collect::<Vec<_>>()
                .join(", "),
            rolled_back,
            final_signature
        ),
        ScriptReport::When {
            matched,
            chosen,
            final_signature,
            ..
        } => format!(
            "(ScriptReportModel.when {} {} {})",
            matched,
            match chosen {
                Some(report) => format!("(some {})", render_script_report(report)),
                None => "none".to_owned(),
            },
            final_signature
        ),
    }
}

fn observed_script_run(spec: &ScriptSpec, net: &Net, oracle: &Oracle) -> String {
    let mut work = net.clone();
    let script = build_script(spec);
    match script.run(&mut work, oracle) {
        Ok(report) => {
            let final_sig = report.final_signature();
            if let Ok(behavior) = Behavior::of(&work, oracle) {
                assert_eq!(behavior.signature(), final_sig);
            }
            format!(
                "ScriptRun.ok {} {{ signature := {} }}",
                render_script_report(&report),
                final_sig
            )
        }
        Err(_) => format!(
            "ScriptRun.error {{ signature := {} }}",
            behavior_signature(&work, oracle)
        ),
    }
}

fn script_case(name: &str, net: &Net, spec: &ScriptSpec, oracle: &Oracle) -> String {
    let initial_sig = behavior_signature(net, oracle);
    let mut model_net = net.clone();
    let outcome = model_run(spec, &mut model_net, oracle);
    format!(
        "  {{ name := \"{}\", initialSig := {}, script := {}, outcome := {} }}",
        name,
        initial_sig,
        render_model_script(&outcome.model),
        observed_script_run(spec, net, oracle),
    )
}

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
        Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
    ])
    .expect("xor net")
}

fn xor_oracle() -> Oracle {
    Oracle::boolean(2, |bits| bits[0] != bits[1]).expect("oracle")
}

fn break_patch() -> Patch {
    Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Zero,
    }])
}

fn fix_patch() -> Patch {
    Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Neg,
    }])
}

fn invalid_patch() -> Patch {
    Patch::new(vec![Edit::SetTrit {
        layer: 9,
        row: 0,
        col: 0,
        to: Trit::Zero,
    }])
}

fn zero_behavior() -> Behavior {
    Behavior::from_outputs(vec![vec![Trit::Zero]; 4])
}

fn broken_net() -> Net {
    let mut net = xor_net();
    break_patch().apply(&mut net).expect("break");
    net
}

fn behavior_of(net: &Net, oracle: &Oracle) -> Behavior {
    Behavior::of(net, oracle).expect("behavior")
}

fn program_rows() -> String {
    let oracle = xor_oracle();
    let net = xor_net();
    let broken = behavior_of(&broken_net(), &oracle);
    let safe = behavior_of(&net, &oracle);
    let cases = [
        (
            "program_before_blocked",
            net.clone(),
            Program::new("blocked", break_patch()).require_before(zero_behavior()),
            oracle.clone(),
        ),
        (
            "program_apply_error",
            net.clone(),
            Program::new("bad", invalid_patch()),
            oracle.clone(),
        ),
        (
            "program_after_failed_rollback",
            net.clone(),
            Program::new("rollback", break_patch()).require_after(zero_behavior()),
            oracle.clone(),
        ),
        (
            "program_after_success",
            net.clone(),
            Program::new("break", break_patch()).require_after(broken.clone()),
            oracle.clone(),
        ),
        (
            "program_no_conditions",
            net.clone(),
            Program::new("break", break_patch()),
            oracle.clone(),
        ),
        (
            "program_before_and_after_success",
            broken_net(),
            Program::new("fix", fix_patch())
                .require_before(broken)
                .require_after(safe),
            oracle.clone(),
        ),
        (
            "program_read_error",
            net.clone(),
            Program::new("shape", break_patch()),
            Oracle::boolean(3, |bits| bits[0]).expect("3-var oracle"),
        ),
    ];
    cases
        .iter()
        .map(|(name, net, program, oracle)| program_case(name, net, program, oracle))
        .collect::<Vec<_>>()
        .join(",\n")
}

fn script_rows() -> String {
    let oracle = xor_oracle();
    let net = xor_net();
    let broken_behavior = behavior_of(&broken_net(), &oracle);
    let safe_behavior = behavior_of(&net, &oracle);
    let break_step = || ScriptSpec::Step(Program::new("break", break_patch()));
    let fix_step = || ScriptSpec::Step(Program::new("fix", fix_patch()));
    let bad_fix =
        || ScriptSpec::Step(Program::new("bad-fix", fix_patch()).require_after(zero_behavior()));
    let bad_patch = || ScriptSpec::Step(Program::new("bad", invalid_patch()));

    let atomic_fail = ScriptSpec::Sequence {
        atomic: true,
        steps: vec![break_step(), bad_fix()],
    };
    let non_atomic_fail = ScriptSpec::Sequence {
        atomic: false,
        steps: vec![break_step(), bad_fix()],
    };
    let nested_non_atomic = ScriptSpec::Sequence {
        atomic: true,
        steps: vec![non_atomic_fail.clone(), fix_step()],
    };
    let atomic_error = ScriptSpec::Sequence {
        atomic: true,
        steps: vec![break_step(), bad_patch(), fix_step()],
    };
    let when_matched = ScriptSpec::When {
        expected: broken_behavior.clone(),
        then_spec: Box::new(fix_step()),
        otherwise: Some(Box::new(break_step())),
    };
    let when_otherwise = ScriptSpec::When {
        expected: broken_behavior.clone(),
        then_spec: Box::new(fix_step()),
        otherwise: Some(Box::new(break_step())),
    };
    let when_none = ScriptSpec::When {
        expected: safe_behavior.clone(),
        then_spec: Box::new(fix_step()),
        otherwise: None,
    };
    let when_then_error = ScriptSpec::When {
        expected: safe_behavior,
        then_spec: Box::new(bad_patch()),
        otherwise: None,
    };

    let cases = [
        ("script_step_success", net.clone(), break_step()),
        (
            "script_sequence_atomic_success",
            net.clone(),
            ScriptSpec::Sequence {
                atomic: true,
                steps: vec![break_step(), fix_step()],
            },
        ),
        (
            "script_sequence_atomic_rollback",
            net.clone(),
            atomic_fail.clone(),
        ),
        (
            "script_sequence_non_atomic_keeps",
            net.clone(),
            non_atomic_fail.clone(),
        ),
        (
            "script_outer_continues_after_inner_non_atomic_failure",
            net.clone(),
            nested_non_atomic,
        ),
        ("script_when_matched", broken_net(), when_matched),
        ("script_when_otherwise", net.clone(), when_otherwise),
        ("script_when_unmatched_none", broken_net(), when_none),
        (
            "script_sequence_atomic_error_no_rollback",
            net.clone(),
            atomic_error,
        ),
        ("script_when_then_error", net.clone(), when_then_error),
    ];
    cases
        .iter()
        .map(|(name, net, spec)| script_case(name, net, spec, &oracle))
        .collect::<Vec<_>>()
        .join(",\n")
}

/// 生成程序/脚本控制流向量的 Lean 段。
pub fn render() -> String {
    format!(
        "\nsection ProgramVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.ProgramModel\n\n\
         structure ProgramRunCase where\n  name : String\n  initialSig : Nat\n  readBefore : Bool\n  beforeOk : Bool\n  applyOk : Bool\n  afterOk : Bool\n  changedSig : Nat\n  outcome : ProgramRun\n  deriving DecidableEq\n\n\
         def ProgramRunCase.agree (c : ProgramRunCase) : Bool :=\n  \
         decide (runProgram {{ signature := c.initialSig }}\n    \
         {{ readBefore := c.readBefore, beforeOk := c.beforeOk, applyOk := c.applyOk,\n      \
         afterOk := c.afterOk, changedSignature := c.changedSig }} = c.outcome)\n\n\
         def programRunCases : List ProgramRunCase := [\n{}\n]\n\n\
         theorem program_run_agree : programRunCases.all ProgramRunCase.agree = true := by decide\n\n\
         structure ScriptRunCase where\n  name : String\n  initialSig : Nat\n  script : ScriptModel\n  outcome : ScriptRun\n  deriving DecidableEq\n\n\
         def ScriptRunCase.agree (c : ScriptRunCase) : Bool :=\n  \
         decide (runScript c.script {{ signature := c.initialSig }} = c.outcome)\n\n\
         def scriptRunCases : List ScriptRunCase := [\n{}\n]\n\n\
         theorem script_run_agree : scriptRunCases.all ScriptRunCase.agree = true := by decide\n\n\
         end ProgramVectors\n",
        program_rows(),
        script_rows(),
    )
}
