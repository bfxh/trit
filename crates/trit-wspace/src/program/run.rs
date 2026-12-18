//! `Script::run` 的控制流与事务回滚（从 `program.rs` 拆出，控制单文件行数）。

use crate::error::Result;
use crate::net::Net;
use crate::oracle::{Behavior, Oracle};
use crate::program::{Kind, Script, ScriptReport};

pub(crate) fn run(script: &Script, net: &mut Net, oracle: &Oracle) -> Result<ScriptReport> {
    match &script.kind {
        Kind::Step(program) => Ok(ScriptReport::Step(program.run(net, oracle)?)),
        Kind::Sequence {
            name,
            atomic,
            steps,
        } => {
            let snapshot = atomic.then(|| net.clone());
            let mut reports = Vec::with_capacity(steps.len());
            let mut failed = false;
            for step in steps {
                let report = match step.run(net, oracle) {
                    Ok(report) => report,
                    Err(error) => {
                        if let Some(snapshot) = snapshot {
                            *net = snapshot;
                        }
                        return Err(error);
                    }
                };
                failed = report.failed();
                reports.push(report);
                if failed {
                    break;
                }
            }
            let rolled_back = failed && *atomic;
            if let (true, Some(snapshot)) = (rolled_back, snapshot) {
                *net = snapshot;
            }
            Ok(ScriptReport::Sequence {
                name: name.clone(),
                atomic: *atomic,
                steps: reports,
                rolled_back,
                final_signature: Behavior::of(net, oracle)?.signature(),
            })
        }
        Kind::When {
            name,
            expected,
            then,
            otherwise,
        } => {
            let matched = &Behavior::of(net, oracle)? == expected;
            let chosen = if matched {
                Some(Box::new(then.run(net, oracle)?))
            } else if let Some(otherwise) = otherwise {
                Some(Box::new(otherwise.run(net, oracle)?))
            } else {
                None
            };
            Ok(ScriptReport::When {
                name: name.clone(),
                matched,
                chosen,
                final_signature: Behavior::of(net, oracle)?.signature(),
            })
        }
    }
}
