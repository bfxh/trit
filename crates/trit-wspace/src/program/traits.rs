//! `Script` 的深树安全 trait 与嵌套守卫（拆自 `program.rs`，避免递归吃栈）。

use std::fmt;

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::{Behavior, Oracle};

use super::{Kind, Script, ScriptReport};
pub(crate) const MAX_SCRIPT_DEPTH: usize = 128;

pub(crate) fn run(script: &Script, net: &mut Net, oracle: &Oracle) -> Result<ScriptReport> {
    check_depth(script)?;
    super::work::check_work(script, net, oracle)?;
    super::run::run(script, net, oracle)
}

pub(crate) fn check_depth(script: &Script) -> Result<()> {
    let mut stack = vec![(script, 0usize)];
    while let Some((node, depth)) = stack.pop() {
        if depth > MAX_SCRIPT_DEPTH {
            return Err(Error::Wire(format!("脚本嵌套超过上限 {MAX_SCRIPT_DEPTH}")));
        }
        match &node.kind {
            Kind::Step(_) => {}
            Kind::Sequence { steps, .. } => {
                for step in steps {
                    stack.push((step, depth + 1));
                }
            }
            Kind::When {
                then, otherwise, ..
            } => {
                if let Some(other) = otherwise {
                    stack.push((other, depth + 1));
                }
                stack.push((then, depth + 1));
            }
        }
    }
    Ok(())
}

impl Clone for Script {
    fn clone(&self) -> Self {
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
        let mut tasks = vec![Task::Visit(self)];
        let mut built = Vec::new();
        while let Some(task) = tasks.pop() {
            match task {
                Task::Visit(script) => match &script.kind {
                    Kind::Step(program) => built.push(Script {
                        kind: Kind::Step(program.clone()),
                    }),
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
                    let start = built.len().checked_sub(count).expect("sequence children");
                    let steps: Vec<Script> = built.drain(start..).collect();
                    built.push(Script {
                        kind: Kind::Sequence {
                            name,
                            atomic,
                            steps,
                        },
                    });
                }
                Task::FinishWhen {
                    name,
                    expected,
                    has_otherwise,
                } => {
                    let otherwise =
                        has_otherwise.then(|| Box::new(built.pop().expect("otherwise")));
                    let then = Box::new(built.pop().expect("then"));
                    built.push(Script {
                        kind: Kind::When {
                            name,
                            expected,
                            then,
                            otherwise,
                        },
                    });
                }
            }
        }
        built.pop().expect("script clone")
    }
}

impl PartialEq for Script {
    fn eq(&self, other: &Self) -> bool {
        let mut stack = vec![(self, other)];
        while let Some((left, right)) = stack.pop() {
            match (&left.kind, &right.kind) {
                (Kind::Step(a), Kind::Step(b)) => {
                    if a != b {
                        return false;
                    }
                }
                (
                    Kind::Sequence {
                        name: n1,
                        atomic: a1,
                        steps: s1,
                    },
                    Kind::Sequence {
                        name: n2,
                        atomic: a2,
                        steps: s2,
                    },
                ) => {
                    if n1 != n2 || a1 != a2 || s1.len() != s2.len() {
                        return false;
                    }
                    for (x, y) in s1.iter().zip(s2) {
                        stack.push((x, y));
                    }
                }
                (
                    Kind::When {
                        name: n1,
                        expected: e1,
                        then: t1,
                        otherwise: o1,
                    },
                    Kind::When {
                        name: n2,
                        expected: e2,
                        then: t2,
                        otherwise: o2,
                    },
                ) => {
                    if n1 != n2 || e1 != e2 {
                        return false;
                    }
                    match (o1, o2) {
                        (Some(a), Some(b)) => stack.push((a, b)),
                        (None, None) => {}
                        _ => return false,
                    }
                    stack.push((t1, t2));
                }
                _ => return false,
            }
        }
        true
    }
}

impl fmt::Debug for Script {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        fmt_debug(self, f, 0)
    }
}

fn fmt_debug(script: &Script, f: &mut fmt::Formatter<'_>, depth: usize) -> fmt::Result {
    if depth > MAX_SCRIPT_DEPTH {
        return f.write_str("Script { kind: <嵌套超过上限> }");
    }
    match &script.kind {
        Kind::Step(program) => write!(f, "Script {{ kind: Step({program:?}) }}"),
        Kind::Sequence {
            name,
            atomic,
            steps,
        } => {
            write!(
                f,
                "Script {{ kind: Sequence {{ name: {name:?}, atomic: {atomic}, steps: ["
            )?;
            for (index, step) in steps.iter().enumerate() {
                if index > 0 {
                    f.write_str(", ")?;
                }
                fmt_debug(step, f, depth + 1)?;
            }
            f.write_str("] } }")
        }
        Kind::When {
            name,
            expected,
            then,
            otherwise,
        } => {
            write!(
                f,
                "Script {{ kind: When {{ name: {name:?}, expected: {expected:?}, then: "
            )?;
            fmt_debug(then, f, depth + 1)?;
            f.write_str(", otherwise: ")?;
            match otherwise {
                Some(other) => fmt_debug(other, f, depth + 1)?,
                None => f.write_str("None")?,
            }
            f.write_str(" } }")
        }
    }
}

impl Drop for Script {
    fn drop(&mut self) {
        let mut stack = Vec::new();
        detach(self, &mut stack);
        while let Some(mut child) = stack.pop() {
            detach(&mut child, &mut stack);
        }
    }
}

fn detach(script: &mut Script, stack: &mut Vec<Script>) {
    let kind = std::mem::replace(
        &mut script.kind,
        Kind::Sequence {
            name: String::new(),
            atomic: false,
            steps: Vec::new(),
        },
    );
    match kind {
        Kind::Step(_) => {}
        Kind::Sequence { steps, .. } => stack.extend(steps),
        Kind::When {
            then, otherwise, ..
        } => {
            stack.push(*then);
            if let Some(other) = otherwise {
                stack.push(*other);
            }
        }
    }
}

impl ScriptReport {
    /// 是否失败（单步未应用/回滚，或原子序列回滚，或选中分支失败）。
    #[must_use]
    pub fn failed(&self) -> bool {
        let mut stack = vec![self];
        while let Some(report) = stack.pop() {
            match report {
                Self::Step(step) => {
                    if !step.applied || step.rolled_back {
                        return true;
                    }
                }
                Self::Sequence { rolled_back, .. } => {
                    if *rolled_back {
                        return true;
                    }
                }
                Self::When { chosen, .. } => {
                    if let Some(chosen) = chosen {
                        stack.push(chosen);
                    }
                }
            }
        }
        false
    }
}
