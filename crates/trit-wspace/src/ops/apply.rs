//! 补丁应用：有验证集时走 `Program`（可带前后置条件），没有时先校验再事务式应用。
use serde_json::json;

use crate::edit::Patch;
use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;
use crate::program::Program;
use crate::wire;

/// 应用补丁的结果。
#[derive(Clone, Debug, PartialEq)]
pub struct PatchOutcome {
    /// 报告 JSON（`Program` 报告或直接应用的报告）。
    pub report: serde_json::Value,
    /// 最终网络（回滚时与输入逐位相同）。
    pub net: Net,
    /// 补丁是否被应用过。
    pub applied: bool,
    /// 是否因后置失败而回滚。
    pub rolled_back: bool,
}

fn precheck(
    net: &Net,
    patch: &Patch,
    oracle: Option<&Oracle>,
    require_before: bool,
    require_after: bool,
) -> Result<()> {
    if (require_before || require_after) && oracle.is_none() {
        return Err(Error::Audit(
            "require_before/require_after 需要 oracle".into(),
        ));
    }
    if oracle.is_none() || !require_before {
        patch.validate(net)?;
    }
    Ok(())
}

fn with_oracle(
    net: &Net,
    patch: Patch,
    oracle: &Oracle,
    require_before: bool,
    require_after: bool,
) -> Result<PatchOutcome> {
    let mut program = Program::new("tool", patch);
    if require_before {
        program = program.require_before(oracle.behavior());
    }
    if require_after {
        program = program.require_after(oracle.behavior());
    }
    let mut work = net.clone();
    let report = program.run(&mut work, oracle)?;
    Ok(PatchOutcome {
        report: wire::report_to_value(&report),
        net: work,
        applied: report.applied,
        rolled_back: report.rolled_back,
    })
}

fn direct(net: &Net, patch: &Patch) -> Result<PatchOutcome> {
    let cost = patch.cost(net);
    let mut work = net.clone();
    patch.apply_validated(&mut work);
    Ok(PatchOutcome {
        report: json!({ "applied": true, "rolled_back": false, "cost": wire::cost_to_value(&cost) }),
        net: work,
        applied: true,
        rolled_back: false,
    })
}

/// 应用补丁：校验参数与补丁形状后才克隆整网。
#[rustfmt::skip]
pub fn apply_patch(
    net: &Net,
    patch: Patch,
    oracle: Option<&Oracle>,
    require_before: bool,
    require_after: bool,
) -> Result<PatchOutcome> {
    precheck(net, &patch, oracle, require_before, require_after)?;
    if let Some(oracle) = oracle {
        with_oracle(net, patch, oracle, require_before, require_after)
    } else {
        direct(net, &patch)
    }
}

/// 借用补丁的应用入口：调用方需要保留补丁时避免无条件克隆。
#[rustfmt::skip]
pub(crate) fn apply_patch_ref(
    net: &Net,
    patch: &Patch,
    oracle: Option<&Oracle>,
    require_before: bool,
    require_after: bool,
) -> Result<PatchOutcome> {
    precheck(net, patch, oracle, require_before, require_after)?;
    if let Some(oracle) = oracle {
        with_oracle(net, patch.clone(), oracle, require_before, require_after)
    } else {
        direct(net, patch)
    }
}
