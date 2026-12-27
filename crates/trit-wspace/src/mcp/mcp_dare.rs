//! MCP `wsp_dare_drop`：坐标级 / 行级 DARE 丢弃（从 `mcp.rs` 拆出，控制单文件行数）。

use super::{Mcp, err, flag};
use crate::{ops, to_wsp, wire};
use serde_json::{Value, json};

mod options;

pub(super) fn dare_drop(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let options = options::parse(args)?;
    let oracle = mc.optional_oracle(args)?;
    if oracle.is_none() && (flag(args, "require_before") || flag(args, "require_after")) {
        return Err("require_before/require_after 需要 oracle".into());
    }
    let base = mc.load(args)?;
    let tuned = mc.load_key(args, "tuned")?;
    let outcome = if options.by_layer {
        crate::dare::dare_drop_layers(&base, &tuned, options.rate, options.seed).map_err(err)?
    } else if options.by_row {
        crate::dare::dare_drop_rows(&base, &tuned, options.rate, options.seed).map_err(err)?
    } else if let Some(block) = options.block {
        crate::dare::dare_drop_blocks(&base, &tuned, options.rate, options.seed, block)
            .map_err(err)?
    } else {
        crate::dare::dare_drop(&base, &tuned, options.rate, options.seed).map_err(err)?
    };
    let applied = ops::apply_patch_ref(
        &base,
        &outcome.patch,
        oracle.as_ref(),
        flag(args, "require_before"),
        flag(args, "require_after"),
    )
    .map_err(err)?;
    Ok(json!({
        "rate": options.rate,
        "seed": options.seed,
        "by_row": options.by_row,
        "by_layer": options.by_layer,
        "block": options.block,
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
#[cfg(test)]
mod options_tests;
