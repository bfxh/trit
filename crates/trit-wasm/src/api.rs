//! WASM 绑定的纯 Rust 实现；JS 导出与原生 oracle 共用这里的逻辑与错误文案。

use serde_json::{Map, Value, json};

use trit_circuit::netlist::parse_netlist;
use trit_core::limits::{Limits, check_expr};
use trit_core::parser::Parser;
use trit_eval::eval::{decode_assignment, equivalent_within, eval_within, truth_table_within};

use crate::js_args::{assignment_json, parse_algebra, parse_assignment, parse_b4_assignment};

/// 单点求值，返回 `0` / `1` / `X`。
pub fn eval_expr(expr: &str, assign: &str, algebra: &str) -> Result<String, String> {
    let parsed = Parser::parse(expr).map_err(|e| format!("解析失败：{e}"))?;
    let assignment = parse_assignment(assign)?;
    let alg = parse_algebra(algebra)?;
    let value =
        eval_within(&parsed, &assignment, alg, Limits::default()).map_err(|e| format!("{e}"))?;
    Ok(value.as_char().to_string())
}

/// 三值真值表，返回 `{ variables: [...], rows: [{ assignment, value }] }`。
pub fn truth_table(expr: &str, algebra: &str) -> Result<String, String> {
    let parsed = Parser::parse(expr).map_err(|e| format!("解析失败：{e}"))?;
    let alg = parse_algebra(algebra)?;
    let table = truth_table_within(
        &parsed,
        alg,
        Limits {
            max_vars: 10,
            ..Limits::default()
        },
    )
    .map_err(|e| format!("{e}"))?;
    let vars = table.variables.clone();
    let rows: Vec<Value> = table
        .values
        .iter()
        .enumerate()
        .map(|(index, value)| {
            let assignment = decode_assignment(index as u64, &vars);
            json!({
                "assignment": assignment_json(&assignment, &vars),
                "value": value.as_char().to_string(),
            })
        })
        .collect();
    Ok(json!({ "variables": vars, "rows": rows }).to_string())
}

/// 等价判定，返回 `{ equivalent, variable_count, counterexample }`。
pub fn equivalent(left: &str, right: &str, algebra: &str) -> Result<String, String> {
    let l = Parser::parse(left).map_err(|e| format!("左式解析失败：{e}"))?;
    let r = Parser::parse(right).map_err(|e| format!("右式解析失败：{e}"))?;
    let alg = parse_algebra(algebra)?;
    let verdict = equivalent_within(&l, &r, alg, Limits::default()).map_err(|e| format!("{e}"))?;
    let counterexample = verdict
        .counterexample_assignment
        .as_ref()
        .map(|assignment| {
            let vars = assignment.variables();
            assignment_json(assignment, &vars)
        });
    Ok(json!({
        "equivalent": verdict.equivalent,
        "variable_count": verdict.variable_count,
        "counterexample": counterexample,
    })
    .to_string())
}

/// Belnap 四值单点求值，返回 `T` / `F` / `B` / `N`。
pub fn belnap_eval(expr: &str, assign: &str) -> Result<String, String> {
    let parsed = Parser::parse(expr).map_err(|e| format!("解析失败：{e}"))?;
    check_expr(&parsed, Limits::default()).map_err(|e| format!("{e}"))?;
    let assignment = parse_b4_assignment(assign)?;
    Ok(trit_belnap::eval(&parsed, &assignment)
        .as_char()
        .to_string())
}

/// Belnap 四值真值表（最多 6 个变量）。
pub fn belnap_table(expr: &str) -> Result<String, String> {
    let parsed = Parser::parse(expr).map_err(|e| format!("解析失败：{e}"))?;
    check_expr(&parsed, Limits::default()).map_err(|e| format!("{e}"))?;
    let vars = parsed.variables();
    if vars.len() > 6 {
        return Err("四值真值表最多 6 个变量".to_string());
    }
    let table = trit_belnap::table(&parsed).map_err(|e| format!("{e}"))?;
    let rows: Vec<Value> = table
        .rows
        .iter()
        .map(|row| {
            json!({
                "assignment": table
                    .vars
                    .iter()
                    .zip(row.values.iter())
                    .map(|(name, value)| (name.clone(), Value::String(value.as_char().to_string())))
                    .collect::<Map<String, Value>>(),
                "value": row.value.as_char().to_string(),
            })
        })
        .collect();
    Ok(json!({ "variables": table.vars, "rows": rows }).to_string())
}

/// 对网表做 ATPG，返回覆盖率、测试向量与不可测故障数（JSON 字符串）。
pub fn atpg(netlist: &str, algebra: &str) -> Result<String, String> {
    let alg = parse_algebra(algebra)?;
    let circuit = parse_netlist(netlist).map_err(|e| format!("{e}"))?;
    if circuit.input_count() > 10 {
        return Err("ATPG 最多 10 个主输入".to_string());
    }
    let report = trit_circuit::generate_tests(&circuit, alg).map_err(|e| format!("{e}"))?;
    let patterns: Vec<Value> = report
        .patterns
        .iter()
        .map(|pattern| {
            let inputs: Map<String, Value> = pattern
                .inputs
                .iter()
                .map(|(name, value)| (name.clone(), Value::String(value.as_char().to_string())))
                .collect();
            json!({
                "inputs": inputs,
                "covers": pattern.covers,
                "dont_care": pattern.dont_care,
            })
        })
        .collect();
    Ok(json!({
        "coverage": report.coverage,
        "testable": report.testable,
        "total": report.faults.len(),
        "optimal": report.optimal,
        "exhaustive": report.exhaustive,
        "x_coverage": report.x_coverage,
        "merged": report.merged,
        "dont_care_bits": report.dont_care_bits,
        "patterns": patterns,
        "untestable": report.untestable.len(),
    })
    .to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use trit_eval::eval::Assignment;

    #[test]
    fn eval_expr_works_on_host() {
        assert_eq!(eval_expr("a & b", "a=1", "kleene").unwrap(), "X");
        assert_eq!(eval_expr("a & b", "a=1,b=0", "kleene").unwrap(), "0");
    }

    #[test]
    fn truth_table_has_three_to_the_n_rows() {
        let raw = truth_table("a & b", "kleene").unwrap();
        let value: Value = serde_json::from_str(&raw).unwrap();
        assert_eq!(value["variables"].as_array().unwrap().len(), 2);
        assert_eq!(value["rows"].as_array().unwrap().len(), 9);
    }

    #[test]
    fn de_morgan_is_equivalent() {
        let raw = equivalent("!(a & b)", "!a | !b", "kleene").unwrap();
        let value: Value = serde_json::from_str(&raw).unwrap();
        assert_eq!(value["equivalent"], json!(true));
    }

    #[test]
    fn belnap_conflict_is_false() {
        assert_eq!(belnap_eval("a & b", "a=N,b=B").unwrap(), "F");
        let raw = belnap_table("a | !a").unwrap();
        let value: Value = serde_json::from_str(&raw).unwrap();
        assert_eq!(value["rows"].as_array().unwrap().len(), 4);
    }

    #[test]
    fn assignment_json_marks_variables_without_a_value_as_x() {
        // 出口契约：没赋值的变量要显式印成 `X`（页面看得见"这格没值"），
        // 不能省略键，也不能被读成别的意思。
        let assignment = Assignment::new();
        let vars = ["a".to_string(), "b".to_string()];
        let map = assignment_json(&assignment, &vars);
        assert_eq!(map.get("a"), Some(&json!("X")), "缺值必须印 X：{map:?}");
        assert_eq!(map.get("b"), Some(&json!("X")));

        let mut with_a = Assignment::new();
        with_a.set("a", trit_core::value::Ternary::True);
        let map = assignment_json(&with_a, &vars);
        assert_eq!(map.get("a"), Some(&json!("1")), "有值按 as_char 印出");
        assert_eq!(map.get("b"), Some(&json!("X")), "另一格仍按缺值处理");
    }

    #[test]
    fn errors_keep_plain_string_messages_for_native_oracle() {
        assert!(
            eval_expr("a &", "a=1", "kleene")
                .unwrap_err()
                .starts_with("解析失败：")
        );
        assert!(
            eval_expr("a", "a=1", "nope")
                .unwrap_err()
                .contains("未知语义")
        );
        assert_eq!(
            belnap_table("a & b & c & d & e & f & g").unwrap_err(),
            "四值真值表最多 6 个变量"
        );
    }
}
