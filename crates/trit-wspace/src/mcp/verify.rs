//! 统一验证块：所有会产出新工件的工具都走同一条结构/行为检查。
//!
//! 结构检查不依赖 oracle：WSP1 往返、arch 保持、state 变化、回滚一致性。
//! 行为检查才需要 oracle；`verify=strict|behavioral` 时缺 oracle 直接拒绝，
//! 不再允许“改了但没验”静默通过。

use serde_json::{Value, json};

use crate::codec::{from_wsp, to_wsp};
use crate::eval;
use crate::net::Net;
use crate::oracle::Oracle;

use super::error::ToolError;

/// 验证策略。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum VerifyPolicy {
    /// 有 oracle 就做行为验证，否则结构验证 + 警告。
    Auto,
    /// 只做结构验证（即使给了 oracle 也跳过行为检查）。
    Structural,
    /// 必须做行为验证；缺 oracle 报错。
    Behavioral,
    /// 必须行为验证且要求 exact（等价于 `require_after`）。
    Strict,
}

impl VerifyPolicy {
    /// 从参数 `verify` 读，缺省读环境变量 `TRIT_MCP_VERIFY`，再缺省 `auto`。
    pub(crate) fn parse(args: &Value) -> Result<Self, String> {
        let raw = args
            .get("verify")
            .and_then(Value::as_str)
            .map(str::to_string)
            .or_else(|| std::env::var("TRIT_MCP_VERIFY").ok())
            .unwrap_or_else(|| "auto".to_string());
        match raw.as_str() {
            "auto" => Ok(Self::Auto),
            "structural" => Ok(Self::Structural),
            "behavioral" => Ok(Self::Behavioral),
            "strict" => Ok(Self::Strict),
            other => Err(format!(
                "verify 只支持 auto / structural / behavioral / strict，得到 `{other}`"
            )),
        }
    }

    /// 该策略是否强制要求 oracle。
    #[must_use]
    pub(crate) fn requires_oracle(self) -> bool {
        matches!(self, Self::Behavioral | Self::Strict)
    }

    /// 该策略是否要求结果与 oracle 完全一致。
    #[must_use]
    pub(crate) fn requires_exact(self) -> bool {
        matches!(self, Self::Strict)
    }

    fn label(self) -> &'static str {
        match self {
            Self::Auto => "auto",
            Self::Structural => "structural",
            Self::Behavioral => "behavioral",
            Self::Strict => "strict",
        }
    }
}

/// 乐观并发检查：`expect_state` 与当前工件不符时拒绝继续，避免把补丁打到旧工件上。
pub(crate) fn check_expect(args: &Value, net: &Net) -> Result<(), String> {
    let Some(expected) = args.get("expect_state").and_then(Value::as_str) else {
        return Ok(());
    };
    let actual = format!("{:016x}", net.state_hash());
    if expected.trim().eq_ignore_ascii_case(&actual) {
        return Ok(());
    }
    Err(format!(
        "expect_state 不匹配：期望 {}，当前 {actual}；先 wsp_read 取最新 state 再重试",
        expected.trim()
    ))
}

/// 生成统一 `verification` 块。
///
/// `before` 是补丁前工件，`after` 是工具返回工件；`require_after` 表示调用方
/// 要求行为完全一致。`VerifyPolicy::Structural` 下即使有 oracle 也不跑行为。
pub(crate) fn mutation(
    before: &Net,
    after: &Net,
    oracle: Option<&Oracle>,
    require_after: bool,
    policy: VerifyPolicy,
    applied: bool,
    rolled_back: bool,
) -> Result<Value, String> {
    if policy.requires_oracle() && oracle.is_none() {
        return Err(format!(
            "verify={} 需要 oracle；补一个 oracle，或显式改用 verify=structural",
            policy.label()
        ));
    }
    let roundtrip_ok = from_wsp(&to_wsp(after))
        .map(|parsed| parsed.state_hash() == after.state_hash())
        .unwrap_or(false);
    let arch_ok = before.arch() == after.arch();
    let changed_ok = if applied {
        before.state_hash() != after.state_hash()
    } else {
        true
    };
    let rollback_ok = if rolled_back {
        before.state_hash() == after.state_hash()
    } else {
        true
    };
    let structural_ok = roundtrip_ok && arch_ok && changed_ok && rollback_ok;
    let structural = json!({
        "roundtrip": roundtrip_ok,
        "arch_preserved": arch_ok,
        "state_changed": changed_ok,
        "rollback_consistent": rollback_ok,
        "before_state": format!("{:016x}", before.state_hash()),
        "after_state": format!("{:016x}", after.state_hash()),
        "arch": after.arch(),
    });
    let mut checks = vec![
        json!({"name": "wsp_roundtrip", "ok": roundtrip_ok, "detail": "to_wsp/from_wsp state hash"}),
        json!({"name": "arch_preserved", "ok": arch_ok, "detail": format!("{:?}", after.arch())}),
        json!({"name": "state_changed", "ok": changed_ok,
               "detail": format!("{} applied", applied)}),
        json!({"name": "rollback_consistent", "ok": rollback_ok,
               "detail": format!("{} rolled_back", rolled_back)}),
    ];

    let behavioral = match (policy, oracle) {
        (VerifyPolicy::Structural, _) => None,
        (_, None) => None,
        (_, Some(oracle)) => {
            let evaluation = eval::evaluate(after, oracle).map_err(|error| error.to_string())?;
            let audit = eval::audit(oracle, Some(&evaluation));
            let required = require_after || policy.requires_exact();
            let mut value = eval::behavioral_verification(&evaluation, &audit, required);
            value["metrics"] = evaluation.metrics_value();
            checks.extend(value["checks"].as_array().cloned().unwrap_or_default());
            Some(value)
        }
    };

    let ok = structural_ok
        && behavioral
            .as_ref()
            .is_none_or(|value| value["ok"].as_bool().unwrap_or(false));
    let mut warnings = Vec::new();
    if oracle.is_none() {
        warnings.push("行为验证跳过：没有 oracle；结构验证不等于行为正确".to_string());
    }
    if policy == VerifyPolicy::Structural && oracle.is_some() {
        warnings.push("verify=structural 跳过了行为检查".to_string());
    }
    Ok(json!({
        "policy": policy.label(),
        "level": if behavioral.is_some() { "behavioral" } else { "structural" },
        "ok": ok,
        "checks": checks,
        "structural": structural,
        "metrics": behavioral.as_ref().and_then(|value| value.get("metrics")).cloned(),
        "oracle": behavioral.as_ref().and_then(|value| value.get("oracle")).cloned(),
        "warnings": warnings,
    }))
}

/// `verify=strict` 的最后一道门：`ok=false` 不能作为成功响应返回。
pub(crate) fn strict_gate(policy: VerifyPolicy, verification: &Value) -> Result<(), ToolError> {
    if policy != VerifyPolicy::Strict || verification["ok"].as_bool() == Some(true) {
        return Ok(());
    }
    Err(ToolError::new(
        "verification_failed",
        "verify=strict 未通过：结果没有满足全部结构/行为约束",
        "看 details.checks 哪一项为 false；补 oracle、增加样本或改用 verify=behavioral/auto 只拿报告。",
        true,
    )
    .with_details(verification.clone()))
}

/// 只读结果的状态一致性检查（例如 `wsp_read` 没有 oracle，但也可以自证往返）。
#[must_use]
pub(crate) fn read_integrity(net: &Net) -> Value {
    let roundtrip = from_wsp(&to_wsp(net))
        .map(|parsed| parsed.state_hash() == net.state_hash())
        .unwrap_or(false);
    json!({
        "level": "structural",
        "ok": roundtrip,
        "checks": [{"name": "wsp_roundtrip", "ok": roundtrip,
                    "detail": "to_wsp/from_wsp state hash"}],
    })
}
