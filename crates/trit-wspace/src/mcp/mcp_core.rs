//! MCP 工具分发（从 `mcp.rs` 拆出，控制单文件行数）。
//!
//! 这里只做参数 → 库调用的翻译；验证、缓存、指标统一由父模块的后处理负责。

use crate::analyze;
use crate::audit::AuditLog;
use crate::codec::to_wsp;
use crate::edit::Patch;
use crate::eval;
use crate::manifest::ShardManifest;
use crate::merge::{merge_aligned, merge_vote};
use crate::ops;
use crate::repair::RepairOptions;
use crate::shard::{ShardReplay, ShardedLog};
use crate::wire;
use serde_json::{Value, json};

#[rustfmt::skip] use super::{Mcp, checkpoint_guard, err, flag, mcp_dare, mcp_task, opt_u64, opt_usize, read_log, verify};

impl Mcp {
    #[rustfmt::skip]    pub(super) fn invoke(&self, name: &str, args: &Value) -> Result<Value, String> {
        match name {
            "wsp_read" => {
                let net = self.load(args)?;
                let text = to_wsp(&net);
                let reference = self.cache_text(text.clone(), &net);
                let mut value = json!({
                    "summary": wire::net_summary(&net),
                    "wsp1": text,
                    "artifact_ref": reference,
                    "verification": verify::read_integrity(&net),
                });
                self.shape_field(&mut value, "wsp1", args);
                Ok(value)
            }
            "wsp_verify" => {
                let net = self.load(args)?;
                let oracle = self.required_oracle(args)?;
                let limit = opt_usize(args, "limit", 32);
                let evaluation = eval::evaluate(&net, &oracle).map_err(err)?;
                let audit = eval::audit(&oracle, Some(&evaluation));
                let verification = eval::behavioral_verification(&evaluation, &audit, false);
                Ok(json!({
                    "exact": evaluation.exact(),
                    "loss": evaluation.loss,
                    "accuracy": evaluation.accuracy,
                    "samples": evaluation.samples(),
                    "signature": format!("{:016x}", evaluation.signature),
                    "summary": wire::net_summary(&net),
                    "mismatches": evaluation.mismatches_value(&oracle, limit),
                    "classification": evaluation.classification.to_value(),
                    "oracle": audit.to_value(),
                    "verification": verification,
                }))
            }
            "wsp_patch" => {
                let net = self.load(args)?;
                let patch_value = args.get("patch").ok_or_else(|| "需要 patch".to_string())?;
                let patch = wire::patch_from_value(patch_value).map_err(err)?;
                let oracle = self.optional_oracle(args)?;
                let require_before = flag(args, "require_before");
                let require_after = flag(args, "require_after");
                if (require_before || require_after) && oracle.is_none() {
                    return Err("require_before/require_after 需要 oracle".into());
                }
                let outcome =
                    ops::apply_patch(&net, patch, oracle.as_ref(), require_before, require_after)
                        .map_err(err)?;
                let work = outcome.net;
                Ok(json!({
                    "report": outcome.report,
                    "applied": outcome.applied,
                    "rolled_back": outcome.rolled_back,
                    "summary": wire::net_summary(&work),
                    "artifact": to_wsp(&work),
                }))
            }
            "wsp_apply_candidate" => {
                let net = self.load(args)?;
                let candidate = args.get("candidate").ok_or("需要 candidate")?;
                let patch = wire::patch_from_candidate(candidate).map_err(err)?;
                let patch_for_log = patch.clone();
                let oracle = self.optional_oracle(args)?;
                let require_after = flag(args, "require_after");
                if require_after && oracle.is_none() {
                    return Err("require_after 需要 oracle".into());
                }
                let outcome = ops::apply_patch(&net, patch, oracle.as_ref(), false, require_after)
                    .map_err(err)?;
                let work = outcome.net;
                let mut value = json!({
                    "report": outcome.report,
                    "applied": outcome.applied,
                    "rolled_back": outcome.rolled_back,
                    "summary": wire::net_summary(&work),
                    "artifact": to_wsp(&work),
                });
                if let Some(raw) = args.get("log").and_then(Value::as_str) {
                    let text = read_log(raw)?;
                    let mut log = AuditLog::from_jsonl(&text).map_err(err)?;
                    log.verify_chain().map_err(err)?;
                    log.record_with_oracle(
                        "mcp-apply-candidate",
                        &net,
                        &work,
                        patch_for_log,
                        outcome.applied,
                        outcome.rolled_back,
                        oracle.as_ref(),
                    )
                    .map_err(err)?;
                    value["log"] = json!(log.to_jsonl());
                }
                Ok(value)
            }
            "wsp_repair" => {
                let net = self.load(args)?;
                let oracle = self.required_oracle(args)?;
                let options = RepairOptions {
                    max_edits: opt_usize(args, "max_edits", 8),
                    beam_width: opt_usize(args, "beam_width", 64),
                    exhaustive_states: opt_u64(args, "exhaustive_states", 200_000),
                    ..RepairOptions::default()
                };
                match ops::repair_net(&net, &oracle, &options).map_err(err)? {
                    Some((found, work)) => Ok(json!({
                        "found": true,
                        "repair": wire::repair_to_value(&found),
                        "summary": wire::net_summary(&work),
                        "artifact": to_wsp(&work),
                    })),
                    None => Ok(json!({
                        "found": false,
                        "before_loss": oracle.loss(&net).map_err(err)?,
                    })),
                }
            }
            "wsp_propose" => {
                let net = self.load(args)?;
                let oracle = self.required_oracle(args)?;
                let limit = opt_usize(args, "limit", 16);
                let depth = args.get("depth").and_then(Value::as_u64).map_or_else(
                    || {
                        if flag(args, "pairs") { 2 } else { 1 }
                    },
                    |value| value as usize,
                );
                match depth {
                    1 => {
                        let analysis = analyze::analyze(&net, &oracle, limit).map_err(err)?;
                        Ok(wire::analysis_to_value(&analysis))
                    }
                    2 => {
                        let max_pairs = opt_usize(args, "max_pairs", 20_000);
                        let analysis =
                            analyze::analyze_pairs(&net, &oracle, limit, max_pairs).map_err(err)?;
                        Ok(wire::pair_analysis_to_value(&analysis))
                    }
                    3 => {
                        let max_triples = opt_usize(args, "max_triples", 20_000);
                        let analysis = analyze::analyze_triples(&net, &oracle, limit, max_triples)
                            .map_err(err)?;
                        Ok(wire::triple_analysis_to_value(&analysis))
                    }
                    other => Err(format!("depth 只支持 1/2/3，得到 {other}")),
                }
            }
            "wsp_explain" => {
                let net = self.load(args)?;
                let oracle = self.required_oracle(args)?;
                let sample = args
                    .get("sample")
                    .and_then(Value::as_u64)
                    .ok_or("需要 sample（非负整数）")? as usize;
                let top = opt_usize(args, "top", 16);
                let explanation =
                    crate::explain::explain_sample(&net, &oracle, sample, top).map_err(err)?;
                Ok(wire::sample_explanation_to_value(&explanation))
            }
            "wsp_probe" => {
                let net = self.load(args)?;
                let oracle = self.required_oracle(args)?;
                let budget = opt_usize(args, "budget", 0);
                let top = opt_usize(args, "top", 16);
                let report = if flag(args, "adaptive") {
                    crate::probe::probe_rows_adaptive(&net, &oracle, budget, top).map_err(err)?
                } else {
                    crate::probe::probe_rows(&net, &oracle, budget, top).map_err(err)?
                };
                Ok(wire::probe_report_to_value(&report))
            }
            "wsp_localize" => {
                let net = self.load(args)?;
                let oracle = self.required_oracle(args)?;
                let rows = opt_usize(args, "rows", 3);
                let row_budget = opt_usize(args, "row_budget", 0);
                let max_trits = opt_usize(args, "max_trits", 64);
                let top_trits = opt_usize(args, "top_trits", 8);
                let report = crate::localize::localize(
                    &net, &oracle, row_budget, rows, max_trits, top_trits,
                )
                .map_err(err)?;
                Ok(wire::localize_report_to_value(&report))
            }
            "wsp_task_merge" => mcp_task::task_merge(self, args),
            "wsp_task_scale" => mcp_task::task_scale(self, args),
            "wsp_task_combine" => mcp_task::task_combine(self, args),
            "wsp_rebase" => {
                let target = self.load(args)?;
                let base = self.load_key(args, "base")?;
                let patch =
                    wire::patch_from_value(args.get("patch").ok_or("需要 patch")?).map_err(err)?;
                let report =
                    crate::rebase::rebase(&base, &target, &patch, flag(args, "skip_conflicts"))
                        .map_err(err)?;
                let mut value = wire::rebase_to_value(&report);
                if report.rejected {
                    value["summary"] = wire::net_summary(&target);
                    value["artifact"] = json!(to_wsp(&target));
                    return Ok(value);
                }
                let oracle = self.optional_oracle(args)?;
                let outcome = ops::apply_patch(
                    &target,
                    report.clean.clone(),
                    oracle.as_ref(),
                    flag(args, "require_before"),
                    flag(args, "require_after"),
                )
                .map_err(err)?;
                value["applied"] = json!(outcome.applied);
                value["rolled_back"] = json!(outcome.rolled_back);
                value["cost"] = wire::cost_to_value(&report.clean.cost(&target));
                value["summary"] = wire::net_summary(&outcome.net);
                value["artifact"] = json!(to_wsp(&outcome.net));
                Ok(value)
            }
            "wsp_transplant" => {
                let dest = self.load(args)?;
                let source = self.load_key(args, "source")?;
                let layer = args
                    .get("layer")
                    .and_then(Value::as_u64)
                    .ok_or("需要 layer（非负整数）")?;
                let layer = usize::try_from(layer).map_err(|_| "layer 超出 usize")?;
                let raws = args
                    .get("rows")
                    .and_then(Value::as_array)
                    .ok_or("需要 rows 数组")?;
                let mut rows = Vec::with_capacity(raws.len());
                for raw in raws {
                    let row = raw.as_u64().ok_or("rows 必须是非负整数数组")?;
                    rows.push(usize::try_from(row).map_err(|_| "row 超出 usize")?);
                }
                let patch = crate::transplant::transplant_units(&source, &dest, layer, &rows)
                    .map_err(err)?;
                let oracle = self.optional_oracle(args)?;
                let outcome = ops::apply_patch(
                    &dest,
                    patch.clone(),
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
                    "artifact": to_wsp(&outcome.net),
                }))
            }
            "wsp_dare_drop" => mcp_dare::dare_drop(self, args),
            "wsp_run_script" => {
                let net = self.load(args)?;
                let script = wire::script_from_value(args.get("script").ok_or("需要 script")?)
                    .map_err(err)?;
                let oracle = self.required_oracle(args)?;
                let mut work = net;
                let report = script.run(&mut work, &oracle).map_err(err)?;
                Ok(json!({
                    "report": wire::script_report_to_value(&report),
                    "summary": wire::net_summary(&work),
                    "artifact": to_wsp(&work),
                }))
            }
            "wsp_shard" => {
                let raw = args.get("log").and_then(Value::as_str).ok_or("需要 log")?;
                let size = args
                    .get("size")
                    .and_then(Value::as_u64)
                    .ok_or("需要 size")?;
                let size = usize::try_from(size).map_err(|_| "size 超出 usize")?;
                let text = read_log(raw)?;
                let log = match AuditLog::from_jsonl(&text) {
                    Ok(log) => log,
                    Err(error) => {
                        return Ok(json!({"valid": false, "error": error.to_string()}));
                    }
                };
                let shards = match log.into_shards(size) {
                    Ok(shards) => shards,
                    Err(error) => {
                        return Ok(json!({"valid": false, "error": error.to_string()}));
                    }
                };
                if let Err(error) = shards.verify_chain() {
                    return Ok(json!({"valid": false, "error": error.to_string()}));
                }
                let texts = shards.to_texts();
                let total = texts.len();
                let start = opt_usize(args, "start", 0);
                if start > total {
                    return Err(format!("start={start} 超过分片数 {total}"));
                }
                let limit = opt_usize(args, "limit", 0);
                let end = if limit == 0 {
                    total
                } else {
                    start.saturating_add(limit).min(total)
                };
                let manifest = ShardManifest::of(&shards).to_value();
                Ok(json!({
                    "valid": true,
                    "total": total,
                    "start": start,
                    "next": (end < total).then_some(end),
                    "shards": texts[start..end],
                    "manifest": manifest,
                    "entries": shards.len(),
                    "head": format!("{:016x}", shards.head()),
                }))
            }
            "wsp_audit_shards" => {
                let texts: Vec<String> = args
                    .get("shards")
                    .and_then(Value::as_array)
                    .ok_or("需要 shards 数组")?
                    .iter()
                    .map(|value| {
                        value
                            .as_str()
                            .map(str::to_string)
                            .ok_or_else(|| "shards 必须是字符串数组".to_string())
                    })
                    .collect::<Result<_, _>>()?;
                let manifest = args.get("manifest");
                let checkpoint = args
                    .get("checkpoint")
                    .map(wire::checkpoint_from_value)
                    .transpose()
                    .map_err(err)?;
                if manifest.is_some() && checkpoint.is_some() {
                    return Err("manifest 与 checkpoint 不能同时用".into());
                }
                if checkpoint.is_some()
                    && (args.get("artifact").is_some() || args.get("path").is_some())
                {
                    return Err("checkpoint 与 artifact/path 不能同时用".into());
                }
                if let Some(value) = manifest {
                    let manifest = match ShardManifest::from_value(value) {
                        Ok(manifest) => manifest,
                        Err(error) => {
                            return Ok(json!({"valid": false, "error": error.to_string()}));
                        }
                    };
                    if let Err(error) = manifest.verify_texts(&texts) {
                        return Ok(json!({"valid": false, "error": error.to_string()}));
                    }
                }
                let shards = match ShardedLog::from_texts(&texts) {
                    Ok(shards) => shards,
                    Err(error) => {
                        return Ok(json!({"valid": false, "error": error.to_string()}));
                    }
                };
                let checkpoint_every = opt_usize(args, "checkpoint_every", 0);
                let initial = if checkpoint.is_none() {
                    self.load_optional(args)?
                } else {
                    None
                };
                let replay = if let Some(checkpoint) = &checkpoint {
                    Some(ShardReplay::resume(checkpoint).map_err(err)?)
                } else if checkpoint_every > 0 || initial.is_some() {
                    let net =
                        initial.ok_or_else(|| "checkpoint_every 需要 artifact".to_string())?;
                    Some(ShardReplay::new(&net))
                } else {
                    None
                };
                if checkpoint.is_some() && let Err(error) = shards.verify_chain() {
                    return Ok(json!({"valid": false, "error": error.to_string()}));
                }
                if let Some(cp) = &checkpoint && let Err(error) = checkpoint_guard::verify(&texts, cp) {
                    return Ok(json!({"valid": false, "error": error}));
                }
                if let Some(mut replay) = replay {
                    let start = checkpoint.as_ref().map_or(0, |checkpoint| checkpoint.shard);
                    let mut checkpoints: Vec<Value> = Vec::new();
                    for (index, text) in texts.iter().enumerate() {
                        if index < start {
                            continue;
                        }
                        if let Err(error) = replay.push(text) {
                            return Ok(json!({"valid": false, "error": error.to_string()}));
                        }
                        let count = replay.shard_count();
                        if checkpoint_every > 0 && count % checkpoint_every == 0 {
                            checkpoints.push(wire::checkpoint_to_value(&replay.checkpoint()));
                        }
                    }
                    let total_shards = shards.shard_count();
                    let (report, _) = replay.finish();
                    let mut value = json!({
                        "valid": true,
                        "shards": total_shards,
                        "entries": report.entries,
                        "head": format!("{:016x}", report.final_checksum),
                        "resumed": checkpoint.is_some(),
                        "replay": {
                            "entries": report.entries,
                            "applied": report.applied,
                            "rolled_back": report.rolled_back,
                            "skipped": report.skipped,
                            "behavior_checked": report.behavior_checked,
                            "final_checksum": format!("{:016x}", report.final_checksum),
                        },
                    });
                    if checkpoint_every > 0 {
                        value["checkpoints"] = json!(checkpoints);
                    }
                    Ok(value)
                } else {
                    if let Err(error) = shards.verify_chain() {
                        return Ok(json!({"valid": false, "error": error.to_string()}));
                    }
                    Ok(json!({
                        "valid": true,
                        "shards": shards.shard_count(),
                        "entries": shards.len(),
                        "head": format!("{:016x}", shards.head()),
                        "resumed": false,
                    }))
                }
            }
            "wsp_audit" => {
                let raw = args.get("log").and_then(Value::as_str).ok_or("需要 log")?;
                let text = read_log(raw)?;
                let log = match AuditLog::from_jsonl(&text) {
                    Ok(log) => log,
                    Err(error) => {
                        return Ok(json!({"valid": false, "error": error.to_string()}));
                    }
                };
                if let Err(error) = log.verify_chain() {
                    return Ok(json!({"valid": false, "error": error.to_string()}));
                }
                let mut value = json!({
                    "valid": true,
                    "entries": log.len(),
                    "head": format!("{:016x}", log.head()),
                });
                if let Some(net) = self.load_optional(args)? {
                    match log.replay(&net) {
                        Ok(report) => {
                            value["replay"] = json!({
                                "entries": report.entries,
                                "applied": report.applied,
                                "rolled_back": report.rolled_back,
                                "skipped": report.skipped,
                                "behavior_checked": report.behavior_checked,
                                "final_checksum": format!("{:016x}", report.final_checksum),
                            });
                        }
                        Err(error) => {
                            value["valid"] = json!(false);
                            value["error"] = json!(error.to_string());
                        }
                    }
                }
                Ok(value)
            }
            "wsp_diff" => {
                let a = self.load_key(args, "a")?;
                let b = self.load_key(args, "b")?;
                let patch = Patch::diff(&a, &b).map_err(err)?;
                Ok(json!({
                    "patch": wire::patch_to_value(&patch),
                    "cost": wire::cost_to_value(&patch.cost(&a)),
                }))
            }
            "wsp_merge" => {
                let a = self.load_key(args, "a")?;
                let b = self.load_key(args, "b")?;
                let merged = if flag(args, "aligned") {
                    merge_aligned(&a, &b).map_err(err)?
                } else {
                    merge_vote(&a, &b).map_err(err)?
                };
                Ok(json!({
                    "summary": wire::net_summary(&merged),
                    "artifact": to_wsp(&merged),
                }))
            }
            "wsp_stats" => Ok(self.stats()),
            other => Err(format!("未知工具：{other}")),
        }
    }
}
