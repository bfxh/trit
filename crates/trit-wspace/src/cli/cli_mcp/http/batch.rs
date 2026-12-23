//! JSON-RPC 批次条目上限与解析前预检入口。
mod guard;
pub(super) use guard::{error_if_large, precheck};
pub(super) const MAX_BATCH: usize = 64;
/// 单个 HTTP JSON 请求允许的最大节点数：短元素数组会把 32 MiB 文本放大成数百 MiB 的 `Value`。
pub(super) const MAX_JSON_NODES: usize = 1_000_000;
