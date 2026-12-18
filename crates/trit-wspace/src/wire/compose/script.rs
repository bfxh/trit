//! 脚本与脚本报告的 JSON 线格式（从 `compose.rs` 拆出，迭代序列化 + 深度守卫）。

use serde_json::{Value, json};

use crate::error::Result;
use crate::oracle::Behavior;
use crate::program::{Kind, Program, Script, ScriptReport, traits::MAX_SCRIPT_DEPTH};

use super::super::{patch_from_value, patch_to_value, report_to_value, wire};
use super::behavior_to_value;

/// 脚本 → JSON（type = step / sequence / when）。
#[must_use]
pub fn script_to_value(script: &Script) -> Value {
    enum Task<'a> {
        Visit(&'a Script),
        FinishSequence {
            name: String,
            atomic: bool,
            count: usize,
        },
        FinishWhen {
            name: String,
            expected: Behavior,
            has_otherwise: bool,
        },
    }
    let mut tasks = vec![Task::Visit(script)];
    let mut built = Vec::new();
    while let Some(task) = tasks.pop() {
        match task {
            Task::Visit(current) => match &current.kind {
                Kind::Step(program) => {
                    let mut value = json!({
                        "type": "step",
                        "name": program.name(),
                        "patch": patch_to_value(program.patch()),
                    });
                    if let Some(before) = program.before() {
                        value["before"] = behavior_to_value(before);
                    }
                    if let Some(after) = program.after() {
                        value["after"] = behavior_to_value(after);
                    }
                    built.push(value);
                }
                Kind::Sequence {
                    name,
                    atomic,
                    steps,
                } => {
                    tasks.push(Task::FinishSequence {
                        name: name.clone(),
                        atomic: *atomic,
                        count: steps.len(),
                    });
                    for step in steps.iter().rev() {
                        tasks.push(Task::Visit(step));
                    }
                }
                Kind::When {
                    name,
                    expected,
                    then,
                    otherwise,
                } => {
                    tasks.push(Task::FinishWhen {
                        name: name.clone(),
                        expected: expected.clone(),
                        has_otherwise: otherwise.is_some(),
                    });
                    if let Some(other) = otherwise {
                        tasks.push(Task::Visit(other));
                    }
                    tasks.push(Task::Visit(then));
                }
            },
            Task::FinishSequence {
                name,
                atomic,
                count,
            } => {
                let start = built.len().checked_sub(count).expect("sequence values");
                let steps: Vec<Value> = built.drain(start..).collect();
                built.push(json!({
                    "type": "sequence",
                    "name": name,
                    "atomic": atomic,
                    "steps": steps,
                }));
            }
            Task::FinishWhen {
                name,
                expected,
                has_otherwise,
            } => {
                let otherwise = has_otherwise.then(|| built.pop().expect("otherwise value"));
                let then = built.pop().expect("then value");
                built.push(json!({
                    "type": "when",
                    "name": name,
                    "when": behavior_to_value(&expected),
                    "then": then,
                    "otherwise": otherwise,
                }));
            }
        }
    }
    built.pop().expect("script value")
}

/// JSON → 脚本。
pub fn script_from_value(value: &Value) -> Result<Script> {
    script_from_value_at(value, 0)
}

fn script_from_value_at(value: &Value, depth: usize) -> Result<Script> {
    if depth > MAX_SCRIPT_DEPTH {
        return Err(wire(format!("脚本嵌套超过上限 {MAX_SCRIPT_DEPTH}")));
    }
    let kind = value
        .get("type")
        .and_then(Value::as_str)
        .ok_or_else(|| wire("脚本缺少 type（step/sequence/when）"))?;
    let name = value
        .get("name")
        .and_then(Value::as_str)
        .unwrap_or("script");
    let kind = match kind {
        "step" => {
            let patch =
                patch_from_value(value.get("patch").ok_or_else(|| wire("step 缺少 patch"))?)?;
            let mut program = Program::new(name, patch);
            if let Some(before) = value.get("before") {
                program = program.require_before(super::super::behavior_from_value(before)?);
            }
            if let Some(after) = value.get("after") {
                program = program.require_after(super::super::behavior_from_value(after)?);
            }
            Kind::Step(program)
        }
        "sequence" => {
            let atomic = value.get("atomic").and_then(Value::as_bool).unwrap_or(true);
            let raw = value
                .get("steps")
                .and_then(Value::as_array)
                .ok_or_else(|| wire("sequence 缺少 steps 数组"))?;
            let steps = raw
                .iter()
                .map(|step| script_from_value_at(step, depth + 1))
                .collect::<Result<Vec<_>>>()?;
            Kind::Sequence {
                name: name.to_string(),
                atomic,
                steps,
            }
        }
        "when" => {
            let expected = super::super::behavior_from_value(
                value
                    .get("when")
                    .ok_or_else(|| wire("when 缺少 when（行为）"))?,
            )?;
            let then = Box::new(script_from_value_at(
                value.get("then").ok_or_else(|| wire("when 缺少 then"))?,
                depth + 1,
            )?);
            let otherwise = value
                .get("otherwise")
                .filter(|value| !value.is_null())
                .map(|other| script_from_value_at(other, depth + 1))
                .transpose()?
                .map(Box::new);
            Kind::When {
                name: name.to_string(),
                expected,
                then,
                otherwise,
            }
        }
        other => return Err(wire(format!("未知脚本 type `{other}`"))),
    };
    Ok(Script { kind })
}

/// 脚本执行报告 → JSON（树形）。
#[must_use]
pub fn script_report_to_value(report: &ScriptReport) -> Value {
    enum Task<'a> {
        Visit(&'a ScriptReport),
        FinishSequence {
            name: String,
            atomic: bool,
            rolled_back: bool,
            final_signature: u64,
            count: usize,
        },
        FinishWhen {
            name: String,
            matched: bool,
            final_signature: u64,
            has_chosen: bool,
        },
    }
    let mut tasks = vec![Task::Visit(report)];
    let mut built = Vec::new();
    while let Some(task) = tasks.pop() {
        match task {
            Task::Visit(current) => match current {
                ScriptReport::Step(step) => {
                    let mut value = report_to_value(step);
                    value["type"] = json!("step");
                    built.push(value);
                }
                ScriptReport::Sequence {
                    name,
                    atomic,
                    steps,
                    rolled_back,
                    final_signature,
                } => {
                    tasks.push(Task::FinishSequence {
                        name: name.clone(),
                        atomic: *atomic,
                        rolled_back: *rolled_back,
                        final_signature: *final_signature,
                        count: steps.len(),
                    });
                    for step in steps.iter().rev() {
                        tasks.push(Task::Visit(step));
                    }
                }
                ScriptReport::When {
                    name,
                    matched,
                    chosen,
                    final_signature,
                } => {
                    tasks.push(Task::FinishWhen {
                        name: name.clone(),
                        matched: *matched,
                        final_signature: *final_signature,
                        has_chosen: chosen.is_some(),
                    });
                    if let Some(chosen) = chosen {
                        tasks.push(Task::Visit(chosen));
                    }
                }
            },
            Task::FinishSequence {
                name,
                atomic,
                rolled_back,
                final_signature,
                count,
            } => {
                let start = built.len().checked_sub(count).expect("report values");
                let steps: Vec<Value> = built.drain(start..).collect();
                built.push(json!({
                    "type": "sequence",
                    "name": name,
                    "atomic": atomic,
                    "steps": steps,
                    "rolled_back": rolled_back,
                    "final_signature": format!("{final_signature:016x}"),
                }));
            }
            Task::FinishWhen {
                name,
                matched,
                final_signature,
                has_chosen,
            } => {
                let chosen = has_chosen.then(|| built.pop().expect("chosen value"));
                built.push(json!({
                    "type": "when",
                    "name": name,
                    "matched": matched,
                    "chosen": chosen,
                    "final_signature": format!("{final_signature:016x}"),
                }));
            }
        }
    }
    built.pop().expect("report value")
}
