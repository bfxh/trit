//! `#[wasm_bindgen]` 薄封装：只把纯 Rust API 的结果或错误转成 `JsValue`。
//!
//! 解析、求值与 JSON 编码都在 [`crate::api`] / [`crate::api_belnap`]；
//! 这里不另写语义，保证原生 oracle 与浏览器 WASM 共享同一份行为。

use wasm_bindgen::prelude::*;

use crate::{api, api_belnap};

fn js_err(message: String) -> JsValue {
    JsValue::from_str(&message)
}

/// 单点求值，返回 `0` / `1` / `X`。
#[wasm_bindgen(js_name = evalExpr)]
pub fn eval_expr_js(expr: &str, assign: &str, algebra: &str) -> Result<String, JsValue> {
    api::eval_expr(expr, assign, algebra).map_err(js_err)
}

/// 三值真值表，返回 `{ variables: [...], rows: [{ assignment, value }] }`。
#[wasm_bindgen(js_name = truthTable)]
pub fn truth_table_js(expr: &str, algebra: &str) -> Result<String, JsValue> {
    api::truth_table(expr, algebra).map_err(js_err)
}

/// 等价判定，返回 `{ equivalent, variable_count, counterexample }`。
#[wasm_bindgen(js_name = equivalent)]
pub fn equivalent_js(left: &str, right: &str, algebra: &str) -> Result<String, JsValue> {
    api::equivalent(left, right, algebra).map_err(js_err)
}

/// Belnap 四值单点求值，返回 `T` / `F` / `B` / `N`。
#[wasm_bindgen(js_name = belnapEval)]
pub fn belnap_eval_js(expr: &str, assign: &str) -> Result<String, JsValue> {
    api_belnap::eval(expr, assign).map_err(js_err)
}

/// Belnap 四值真值表（最多 6 个变量）。
#[wasm_bindgen(js_name = belnapTable)]
pub fn belnap_table_js(expr: &str) -> Result<String, JsValue> {
    api_belnap::table(expr).map_err(js_err)
}

/// Belnap 四值等价判定，返回 `{ equivalent, variable_count, counterexample }`。
#[wasm_bindgen(js_name = belnapEquiv)]
pub fn belnap_equiv_js(left: &str, right: &str) -> Result<String, JsValue> {
    api_belnap::equivalent(left, right).map_err(js_err)
}

/// 对网表做 ATPG，返回覆盖率、测试向量与不可测故障数（JSON 字符串）。
#[wasm_bindgen]
pub fn atpg_js(netlist: &str, algebra: &str) -> Result<String, JsValue> {
    api::atpg(netlist, algebra).map_err(js_err)
}
