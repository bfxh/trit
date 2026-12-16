//! `--mod-n` 证成时的渲染：展开表、强度说明与证书。

use anyhow::{Context, Result};
use serde_json::{Value, json};

use super::super::{ProveArgs, base_json};
use super::ModJudged;

pub(super) fn render(
    left: &str,
    right: &str,
    judged: &ModJudged,
    opts: &ProveArgs,
) -> Result<(Value, String)> {
    let lhs = judged.lhs.as_ref().context("证成时缺少展开式")?;
    let form = ["模展开", "有理式（交叉相乘）"][judged.rational as usize];
    let backend = format!("{} {form}", judged.ring);
    let bound = judged.wide;
    let mut json = base_json("modn", left, right, None);
    json["field"] = json!({
        "ring": format!("Z/{}Z", judged.modulus),
        "modulus": judged.modulus,
        "vars": &judged.vars,
    });
    json["degree_bound"] = json!(judged.need);
    json["verdict"] = json!("proven");
    json["strength"] = json!(if bound.is_some() { "integer" } else { "modn" });
    let form = if judged.rational { "cross" } else { "direct" };
    json["certificate"] =
        super::cert_build::expansion(judged.modulus, form, lhs, None, opts.cert_digest);
    json["certificate"]["integer_bound"] = json!(bound);
    let text = super::proven_text::body(left, right, &backend, lhs, judged);
    Ok((json, text))
}
