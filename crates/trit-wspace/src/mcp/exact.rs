//! `verify=exact` 参数注入（从 `mcp.rs` 拆出，避免每次请求深拷贝参数）。

use serde_json::{Value, json};

use super::verify::VerifyPolicy;

pub(super) fn inject(args: &Value, policy: VerifyPolicy) -> Option<Value> {
    policy.requires_exact().then(|| {
        let mut owned = args.clone();
        owned["require_after"] = json!(true);
        owned
    })
}
