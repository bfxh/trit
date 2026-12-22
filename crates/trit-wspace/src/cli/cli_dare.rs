//! CLI `dare-drop`：参数、oracle 与门禁校验先于工件装载。

use serde_json::json;

use crate::{ops, to_wsp, wire};

use super::{
    emit, err, load_net, load_oracle, no_double_stdin, one, opt_u64, parse, req_f32, req_usize,
    sources_with_oracle, value, write_out,
};

pub(super) fn dare_drop(args: &[String]) -> Result<(), String> {
    let parsed = parse(
        args,
        &["require-before", "require-after", "by-row", "by-layer"],
    )?;
    let path = one(
        &parsed,
        "dare-drop <base|-> --tuned <tuned|-> --rate R [--seed N] [--by-row|--by-layer|--block N] [--oracle <json|->] [--require-after] [--out <path>]",
    )?;
    let tuned_path = value(&parsed, "tuned")?;
    let rate = req_f32(&parsed, "rate")?;
    crate::dare::check_rate(rate).map_err(err)?;
    let seed = opt_u64(&parsed, "seed", 0)?;
    let oracle_path = parsed.values.get("oracle").map(String::as_str);
    let by_row = parsed.switches.contains("by-row");
    let by_layer = parsed.switches.contains("by-layer");
    let block = if parsed.values.contains_key("block") {
        Some(req_usize(&parsed, "block")?)
    } else {
        None
    };
    if usize::from(by_row) + usize::from(by_layer) + usize::from(block.is_some()) > 1 {
        return Err("--by-row / --by-layer / --block 只能给一个".into());
    }
    if let Some(block) = block {
        crate::dare::check_block(block).map_err(err)?;
    }
    let require_before = parsed.switches.contains("require-before");
    let require_after = parsed.switches.contains("require-after");
    if (require_before || require_after) && oracle_path.is_none() {
        return Err("require_before/require_after 需要 oracle".into());
    }
    no_double_stdin(&sources_with_oracle(vec![path, tuned_path], oracle_path))?;
    let oracle = oracle_path.map(load_oracle).transpose()?;
    let base = load_net(path)?;
    let tuned = load_net(tuned_path)?;
    let outcome = if by_layer {
        crate::dare::dare_drop_layers(&base, &tuned, rate, seed).map_err(err)?
    } else if by_row {
        crate::dare::dare_drop_rows(&base, &tuned, rate, seed).map_err(err)?
    } else if let Some(block) = block {
        crate::dare::dare_drop_blocks(&base, &tuned, rate, seed, block).map_err(err)?
    } else {
        crate::dare::dare_drop(&base, &tuned, rate, seed).map_err(err)?
    };
    let cost = outcome.patch.cost(&base);
    let applied = ops::apply_patch_ref(
        &base,
        &outcome.patch,
        oracle.as_ref(),
        require_before,
        require_after,
    )
    .map_err(err)?;
    write_out(&parsed, &applied.net)?;
    let mut output = json!({
        "rate": rate,
        "seed": seed,
        "by_row": by_row,
        "by_layer": by_layer,
        "block": block,
        "kept": outcome.kept,
        "dropped": outcome.dropped,
        "rescaled_rows": outcome.rescaled_rows,
        "patch": wire::patch_to_value(&outcome.patch),
        "cost": wire::cost_to_value(&cost),
        "applied": applied.applied,
        "rolled_back": applied.rolled_back,
        "summary": wire::net_summary(&applied.net),
        "artifact": to_wsp(&applied.net),
    });
    if let Some(oracle) = &oracle {
        output["verify"] = json!({
            "exact": oracle.exact(&applied.net).map_err(err)?,
            "loss": oracle.loss(&applied.net).map_err(err)?,
        });
    }
    emit(&output)
}
