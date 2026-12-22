//! MCP `wsp_dare_drop`：坐标级 / 行级 DARE 丢弃（从 `mcp.rs` 拆出，控制单文件行数）。

use serde_json::{Value, json};

use crate::{ops, to_wsp, wire};

use super::{Mcp, err, flag, opt_u64};

pub(super) fn dare_drop(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let rate = args
        .get("rate")
        .and_then(Value::as_f64)
        .ok_or("需要 rate（[0, 1) 内的数字）")?;
    let rate = rate as f32;
    let seed = opt_u64(args, "seed", 0);
    let by_row = flag(args, "by_row");
    let by_layer = flag(args, "by_layer");
    let block = args.get("block").and_then(Value::as_u64);
    let block = block.map(|v| v as usize);
    if usize::from(by_row) + usize::from(by_layer) + usize::from(block.is_some()) > 1 {
        return Err("by_row / by_layer / block 只能给一个".into());
    }
    let oracle = mc.optional_oracle(args)?;
    if oracle.is_none() && (flag(args, "require_before") || flag(args, "require_after")) {
        return Err("require_before/require_after 需要 oracle".into());
    }
    let base = mc.load(args)?;
    let tuned = mc.load_key(args, "tuned")?;
    let outcome = if by_layer {
        crate::dare::dare_drop_layers(&base, &tuned, rate, seed).map_err(err)?
    } else if by_row {
        crate::dare::dare_drop_rows(&base, &tuned, rate, seed).map_err(err)?
    } else if let Some(block) = block {
        crate::dare::dare_drop_blocks(&base, &tuned, rate, seed, block).map_err(err)?
    } else {
        crate::dare::dare_drop(&base, &tuned, rate, seed).map_err(err)?
    };
    let applied = ops::apply_patch(
        &base,
        outcome.patch.clone(),
        oracle.as_ref(),
        flag(args, "require_before"),
        flag(args, "require_after"),
    )
    .map_err(err)?;
    Ok(json!({
        "rate": rate,
        "seed": seed,
        "by_row": by_row,
        "by_layer": by_layer,
        "block": block,
        "kept": outcome.kept,
        "dropped": outcome.dropped,
        "rescaled_rows": outcome.rescaled_rows,
        "patch": wire::patch_to_value(&outcome.patch),
        "cost": wire::cost_to_value(&outcome.patch.cost(&base)),
        "applied": applied.applied,
        "rolled_back": applied.rolled_back,
        "summary": wire::net_summary(&applied.net),
        "artifact": to_wsp(&applied.net),
    }))
}
