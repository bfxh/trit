//! trit 的 WASM 绑定：给 `playground/` 用的最小 API。
//!
//! `exports.rs` 的 `#[wasm_bindgen]` 只是纯 Rust API 的薄封装；所有解析、
//! 求值与 JSON 编码在 `api` / `api_belnap`，错误用 `JsValue` 抛出。

#![forbid(unsafe_code)]

pub mod api;
pub mod api_belnap;
mod exports;
mod js_args;

pub use exports::*;
