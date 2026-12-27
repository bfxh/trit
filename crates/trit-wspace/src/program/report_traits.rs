//! `ScriptReport` 的深树安全 trait（拆自 `program.rs`，避免派生递归吃栈）。

use std::fmt;

use super::ScriptReport;
use super::traits::MAX_SCRIPT_DEPTH;

impl Clone for ScriptReport {
    fn clone(&self) -> Self {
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
        let mut tasks = vec![Task::Visit(self)];
        let mut built = Vec::new();
        while let Some(task) = tasks.pop() {
            match task {
                Task::Visit(report) => match report {
                    ScriptReport::Step(step) => {
                        built.push(ScriptReport::Step(step.clone()));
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
                    let start = built.len().checked_sub(count).expect("report children");
                    let steps: Vec<ScriptReport> = built.drain(start..).collect();
                    built.push(ScriptReport::Sequence {
                        name,
                        atomic,
                        steps,
                        rolled_back,
                        final_signature,
                    });
                }
                Task::FinishWhen {
                    name,
                    matched,
                    final_signature,
                    has_chosen,
                } => {
                    let chosen = has_chosen.then(|| Box::new(built.pop().expect("report chosen")));
                    built.push(ScriptReport::When {
                        name,
                        matched,
                        chosen,
                        final_signature,
                    });
                }
            }
        }
        built.pop().expect("report clone")
    }
}

impl PartialEq for ScriptReport {
    fn eq(&self, other: &Self) -> bool {
        let mut stack = vec![(self, other)];
        while let Some((left, right)) = stack.pop() {
            match (left, right) {
                (Self::Step(a), Self::Step(b)) => {
                    if a != b {
                        return false;
                    }
                }
                (
                    Self::Sequence {
                        name: n1,
                        atomic: a1,
                        steps: s1,
                        rolled_back: r1,
                        final_signature: f1,
                    },
                    Self::Sequence {
                        name: n2,
                        atomic: a2,
                        steps: s2,
                        rolled_back: r2,
                        final_signature: f2,
                    },
                ) => {
                    if n1 != n2 || a1 != a2 || r1 != r2 || f1 != f2 || s1.len() != s2.len() {
                        return false;
                    }
                    for (x, y) in s1.iter().zip(s2) {
                        stack.push((x, y));
                    }
                }
                (
                    Self::When {
                        name: n1,
                        matched: m1,
                        chosen: c1,
                        final_signature: f1,
                    },
                    Self::When {
                        name: n2,
                        matched: m2,
                        chosen: c2,
                        final_signature: f2,
                    },
                ) => {
                    if n1 != n2 || m1 != m2 || f1 != f2 {
                        return false;
                    }
                    match (c1, c2) {
                        (Some(a), Some(b)) => stack.push((a, b)),
                        (None, None) => {}
                        _ => return false,
                    }
                }
                _ => return false,
            }
        }
        true
    }
}

impl fmt::Debug for ScriptReport {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        fmt_report(self, f, 0)
    }
}

fn fmt_report(report: &ScriptReport, f: &mut fmt::Formatter<'_>, depth: usize) -> fmt::Result {
    if depth > MAX_SCRIPT_DEPTH {
        return f.write_str("<嵌套超过上限>");
    }
    match report {
        ScriptReport::Step(step) => write!(f, "Step({step:?})"),
        ScriptReport::Sequence {
            name,
            atomic,
            steps,
            rolled_back,
            final_signature,
        } => {
            write!(f, "Sequence {{ name: {name:?}, atomic: {atomic}, steps: [")?;
            for (index, step) in steps.iter().enumerate() {
                if index > 0 {
                    f.write_str(", ")?;
                }
                fmt_report(step, f, depth + 1)?;
            }
            write!(
                f,
                "], rolled_back: {rolled_back}, final_signature: {final_signature} }}"
            )
        }
        ScriptReport::When {
            name,
            matched,
            chosen,
            final_signature,
        } => {
            write!(f, "When {{ name: {name:?}, matched: {matched}, chosen: ")?;
            match chosen {
                Some(chosen) => {
                    f.write_str("Some(")?;
                    fmt_report(chosen, f, depth + 1)?;
                    f.write_str(")")?;
                }
                None => f.write_str("None")?,
            }
            write!(f, ", final_signature: {final_signature} }}")
        }
    }
}

impl Drop for ScriptReport {
    fn drop(&mut self) {
        let mut stack = Vec::new();
        detach(self, &mut stack);
        while let Some(mut child) = stack.pop() {
            detach(&mut child, &mut stack);
        }
    }
}

fn detach(report: &mut ScriptReport, stack: &mut Vec<ScriptReport>) {
    match report {
        ScriptReport::Step(_) => {}
        ScriptReport::Sequence { steps, .. } => stack.append(&mut std::mem::take(steps)),
        ScriptReport::When { chosen, .. } => {
            if let Some(child) = std::mem::take(chosen) {
                stack.push(*child);
            }
        }
    }
}
