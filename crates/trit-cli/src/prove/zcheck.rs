//! `--check` 的 `Z` 分支：重算两侧（同样先交叉相乘），逐项比对证书里的展开表。

mod recompute;
mod refuted;
mod vars;

use anyhow::{Result, bail};
use serde_json::Value;

use super::int::terms_from_json;
use super::report::{Note, report};

pub(crate) fn check_z(value: &Value, lhs_src: &str, rhs_src: &str, verdict: &str) -> Result<Note> {
    let (raw_lhs, raw_rhs, lhs, rhs) = recompute::both(lhs_src, rhs_src)?;
    let checked: Result<&'static str> = match verdict {
        "proven" => {
            let certificate = &value["certificate"];
            if certificate["kind"].as_str() != Some("expansion") {
                bail!(
                    "证书种类应为 expansion，收到 {:?}",
                    certificate["kind"].as_str()
                );
            }
            vars::check(value, &raw_lhs, &raw_rhs)?;
            let recorded_lhs = terms_from_json(&certificate["lhs"])?;
            let recorded_rhs = terms_from_json(&certificate["rhs"])?;
            if lhs != recorded_lhs {
                bail!("证书里的左侧展开表与复算结果不一致");
            }
            if rhs != recorded_rhs {
                bail!("证书里的右侧展开表与复算结果不一致");
            }
            if lhs != rhs {
                bail!("证书声称证成，但两侧展开并不相等");
            }
            Ok("proven")
        }
        "refuted" => {
            vars::check(value, &raw_lhs, &raw_rhs)?;
            refuted::check(value, &lhs, &rhs)
        }
        other => bail!("证书结论 {other:?} 没有可复核的证明或反例"),
    };
    report(checked, "z", None)
}
