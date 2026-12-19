//! trit 的 WASM 绑定：给 `playground/` 用的最小 API。
//!
//! JS 导出只是 [api] 的薄封装；所有解析、求值与 JSON 编码在纯 Rust 层完成，
//! 错误用 `JsValue` 抛出，页面上直接显示消息。

#![forbid(unsafe_code)]

use wasm_bindgen::prelude::*;

pub mod api;
mod js_args;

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
    api::belnap_eval(expr, assign).map_err(js_err)
}

/// Belnap 四值真值表（最多 6 个变量）。
#[wasm_bindgen(js_name = belnapTable)]
pub fn belnap_table_js(expr: &str) -> Result<String, JsValue> {
    api::belnap_table(expr).map_err(js_err)
}

/// 对网表做 ATPG，返回覆盖率、测试向量与不可测故障数（JSON 字符串）。
#[wasm_bindgen]
pub fn atpg_js(netlist: &str, algebra: &str) -> Result<String, JsValue> {
    api::atpg(netlist, algebra).map_err(js_err)
}
