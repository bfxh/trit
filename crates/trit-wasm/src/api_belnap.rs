//! Belnap 四值纯 Rust API：求值、真值表与等价判定；不依赖 JsValue，WASM 与原生 oracle 共用。

use serde_json::{Map, Value, json};

use trit_core::limits::{Limits, check_expr};
use trit_core::parser::Parser;

use crate::js_args::parse_b4_assignment;

/// 四值真值表的变量数上限；与 CLI 的真值表口径一致。
const MAX_TABLE_VARS: usize = 6;
/// 四值等价判定的变量数上限；与 CLI 的 `trit belnap equiv` 口径一致。
const MAX_EQUIV_VARS: usize = 8;

/// Belnap 四值单点求值，返回 `T` / `F` / `B` / `N`。
pub fn eval(expr: &str, assign: &str) -> Result<String, String> {
    let parsed = Parser::parse(expr).map_err(|e| format!("解析失败：{e}"))?;
    check_expr(&parsed, Limits::default()).map_err(|e| format!("{e}"))?;
    let assignment = parse_b4_assignment(assign)?;
    Ok(trit_belnap::eval(&parsed, &assignment)
        .as_char()
        .to_string())
}

/// Belnap 四值真值表（最多 6 个变量）。
pub fn table(expr: &str) -> Result<String, String> {
    let parsed = Parser::parse(expr).map_err(|e| format!("解析失败：{e}"))?;
    check_expr(&parsed, Limits::default()).map_err(|e| format!("{e}"))?;
    if parsed.variables().len() > MAX_TABLE_VARS {
        return Err("四值真值表最多 6 个变量".to_string());
    }
    let table = trit_belnap::table(&parsed).map_err(|e| format!("{e}"))?;
    let rows: Vec<Value> = table
        .rows
        .iter()
        .map(|row| {
            let assignment: Map<String, Value> = table
                .vars
                .iter()
                .zip(row.values.iter())
                .map(|(name, value)| (name.clone(), Value::String(value.as_char().to_string())))
                .collect();
            json!({ "assignment": assignment, "value": row.value.as_char().to_string() })
        })
        .collect();
    Ok(json!({ "variables": table.vars, "rows": rows }).to_string())
}

/// Belnap 四值等价判定；反例按变量名排序，JSON 形状与三值 `api::equivalent` 一致。
pub fn equivalent(left: &str, right: &str) -> Result<String, String> {
    let l = Parser::parse(left).map_err(|e| format!("左式解析失败：{e}"))?;
    let r = Parser::parse(right).map_err(|e| format!("右式解析失败：{e}"))?;
    check_expr(&l, Limits::default()).map_err(|e| format!("{e}"))?;
    check_expr(&r, Limits::default()).map_err(|e| format!("{e}"))?;
    let mut vars = l.variables();
    for var in r.variables() {
        if !vars.contains(&var) {
            vars.push(var);
        }
    }
    if vars.len() > MAX_EQUIV_VARS {
        return Err(format!(
            "Belnap 等价最多 8 个变量（4^9 = 262144 组），当前 {}",
            vars.len()
        ));
    }
    let limits = Limits {
        max_vars: MAX_EQUIV_VARS,
        ..Limits::default()
    };
    let verdict = trit_belnap::equivalent_within(&l, &r, limits).map_err(|e| format!("{e}"))?;
    let counterexample: Option<Map<String, Value>> = verdict.map(|assignment| {
        assignment
            .into_iter()
            .map(|(name, value)| (name, Value::String(value.as_char().to_string())))
            .collect()
    });
    Ok(json!({
        "equivalent": counterexample.is_none(),
        "variable_count": vars.len(),
        "counterexample": counterexample,
    })
    .to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn belnap_conflict_is_false() {
        assert_eq!(eval("a & b", "a=N,b=B").unwrap(), "F");
        let raw = table("a | !a").unwrap();
        let value: Value = serde_json::from_str(&raw).unwrap();
        assert_eq!(value["rows"].as_array().unwrap().len(), 4);
    }

    #[test]
    fn belnap_equivalence_reports_counterexample() {
        let raw = equivalent("!(a & b)", "!a | !b").unwrap();
        let value: Value = serde_json::from_str(&raw).unwrap();
        assert_eq!(value["equivalent"], json!(true));
        assert_eq!(value["variable_count"], json!(2));
        assert_eq!(value["counterexample"], Value::Null);

        let raw = equivalent("a & b", "a | b").unwrap();
        let value: Value = serde_json::from_str(&raw).unwrap();
        assert_eq!(value["equivalent"], json!(false));
        assert_eq!(value["variable_count"], json!(2));
        assert_eq!(value["counterexample"], json!({ "a": "F", "b": "N" }));
    }

    #[test]
    fn belnap_errors_keep_plain_string_messages_for_native_oracle() {
        assert_eq!(
            table("a & b & c & d & e & f & g").unwrap_err(),
            "四值真值表最多 6 个变量"
        );
        assert_eq!(
            equivalent("a & b & c & d & e & f & g & h & i", "0").unwrap_err(),
            "Belnap 等价最多 8 个变量（4^9 = 262144 组），当前 9"
        );
        assert!(
            equivalent("a &", "a")
                .unwrap_err()
                .starts_with("左式解析失败：")
        );
        assert!(
            equivalent("a", "a &")
                .unwrap_err()
                .starts_with("右式解析失败：")
        );
    }
}
