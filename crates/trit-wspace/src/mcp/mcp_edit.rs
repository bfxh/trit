//! MCP 写工具：先在装载大工件前校验补丁/脚本/层级等请求载荷。

use super::{Mcp, err, flag};

mod rows;
use crate::ops;
use crate::wire;
use serde_json::{Value, json};

pub(super) fn patch(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let patch_value = args.get("patch").ok_or_else(|| "需要 patch".to_string())?;
    let patch = wire::patch_from_value(patch_value).map_err(err)?;
    let oracle = mc.optional_oracle(args)?;
    let require_before = flag(args, "require_before");
    let require_after = flag(args, "require_after");
    if (require_before || require_after) && oracle.is_none() {
        return Err("require_before/require_after 需要 oracle".into());
    }
    let net = mc.load(args)?;
    let outcome = ops::apply_patch(&net, patch, oracle.as_ref(), require_before, require_after)
        .map_err(err)?;
    let work = outcome.net;
    Ok(json!({
        "report": outcome.report,
        "applied": outcome.applied,
        "rolled_back": outcome.rolled_back,
        "summary": wire::net_summary(&work),
        "artifact": crate::codec::to_wsp(&work),
    }))
}

pub(super) fn apply_candidate(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let candidate = args.get("candidate").ok_or("需要 candidate")?;
    let patch = wire::patch_from_candidate(candidate).map_err(err)?;
    let oracle = mc.optional_oracle(args)?;
    let require_after = flag(args, "require_after");
    if require_after && oracle.is_none() {
        return Err("require_after 需要 oracle".into());
    }
    let net = mc.load(args)?;
    let outcome =
        ops::apply_patch_ref(&net, &patch, oracle.as_ref(), false, require_after).map_err(err)?;
    let work = outcome.net;
    let mut value = json!({
        "report": outcome.report,
        "applied": outcome.applied,
        "rolled_back": outcome.rolled_back,
        "summary": wire::net_summary(&work),
        "artifact": crate::codec::to_wsp(&work),
    });
    if let Some(raw) = args.get("log").and_then(Value::as_str) {
        let text = crate::mcp::read_log(raw)?;
        let mut log = crate::audit::AuditLog::from_jsonl(&text).map_err(err)?;
        log.verify_chain().map_err(err)?;
        log.record_with_oracle(
            "mcp-apply-candidate",
            &net,
            &work,
            patch,
            outcome.applied,
            outcome.rolled_back,
            oracle.as_ref(),
        )
        .map_err(err)?;
        value["log"] = json!(log.to_jsonl());
    }
    Ok(value)
}

pub(super) fn rebase(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let patch = wire::patch_from_value(args.get("patch").ok_or("需要 patch")?).map_err(err)?;
    let target = mc.load(args)?;
    let base = mc.load_key(args, "base")?;
    let report =
        crate::rebase::rebase(&base, &target, &patch, flag(args, "skip_conflicts")).map_err(err)?;
    let mut value = wire::rebase_to_value(&report);
    if report.rejected {
        value["summary"] = wire::net_summary(&target);
        value["artifact"] = json!(crate::codec::to_wsp(&target));
        return Ok(value);
    }
    let oracle = mc.optional_oracle(args)?;
    let outcome = ops::apply_patch_ref(
        &target,
        &report.clean,
        oracle.as_ref(),
        flag(args, "require_before"),
        flag(args, "require_after"),
    )
    .map_err(err)?;
    value["applied"] = json!(outcome.applied);
    value["rolled_back"] = json!(outcome.rolled_back);
    value["cost"] = wire::cost_to_value(&report.clean.cost(&target));
    value["summary"] = wire::net_summary(&outcome.net);
    value["artifact"] = json!(crate::codec::to_wsp(&outcome.net));
    Ok(value)
}

pub(super) fn transplant(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let layer = args
        .get("layer")
        .and_then(Value::as_u64)
        .ok_or("需要 layer（非负整数）")?;
    let layer = usize::try_from(layer).map_err(|_| "layer 超出 usize")?;
    let rows = rows::parse(args)?;
    let dest = mc.load(args)?;
    let source = mc.load_key(args, "source")?;
    let patch = crate::transplant::transplant_units(&source, &dest, layer, &rows).map_err(err)?;
    let oracle = mc.optional_oracle(args)?;
    let outcome = ops::apply_patch_ref(
        &dest,
        &patch,
        oracle.as_ref(),
        flag(args, "require_before"),
        flag(args, "require_after"),
    )
    .map_err(err)?;
    Ok(json!({
        "layer": layer,
        "rows": rows,
        "patch": wire::patch_to_value(&patch),
        "cost": wire::cost_to_value(&patch.cost(&dest)),
        "applied": outcome.applied,
        "rolled_back": outcome.rolled_back,
        "summary": wire::net_summary(&outcome.net),
        "artifact": crate::codec::to_wsp(&outcome.net),
    }))
}

pub(super) fn run_script(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let script = wire::script_from_value(args.get("script").ok_or("需要 script")?).map_err(err)?;
    let oracle = mc.required_oracle(args)?;
    let net = mc.load(args)?;
    let mut work = net;
    let report = script.run(&mut work, &oracle).map_err(err)?;
    Ok(json!({
        "report": wire::script_report_to_value(&report),
        "summary": wire::net_summary(&work),
        "artifact": crate::codec::to_wsp(&work),
    }))
}
