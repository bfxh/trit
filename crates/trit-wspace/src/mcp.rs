//! MCP 工具面：stdio JSON-RPC 2.0，二十一个数据处理工具 + 一个指标工具。
//!
//! 设计目标是让默认模型**一次调用拿到结构化结论**，并且每次写入都带可复核的
//! 验证块。调用方可以只传 `artifact_ref` / `oracle_ref`，不必每步重贴整段文本；
//! 解析结果在进程内 LRU 缓存。所有会产出新工件的工具统一走 `verify`：结构检查
//! （WSP1 往返 / arch / state / 回滚）常开，行为检查由 oracle 与 `verify` 策略决定。

use std::sync::{Arc, Mutex};
use std::time::Instant;

use serde_json::{Value, json};

use crate::codec::{from_wsp, to_wsp};
use crate::wire;
mod cache;
mod checkpoint_guard;
mod error;
mod exact;
pub(crate) mod load;
#[rustfmt::skip] mod mcp_core;mod mcp_dare;
mod mcp_edit;
mod mcp_task;
mod metrics;
mod server;
mod validate;
mod verify;

pub use crate::mcp_tools::tools;
use crate::mcp_tools::{tool_count, tool_schema, tools_json};
use error::ToolError;
use load::{err, flag, load_key_text, load_text, opt_u64, opt_usize, read_log};
pub use server::{serve, serve_concurrent};
use verify::VerifyPolicy;

/// MCP 协议版本（默认应答；客户端请求受支持版本时按请求协商）。
pub const PROTOCOL_VERSION: &str = "2024-11-05";

/// 受支持的协议版本。
pub const PROTOCOL_VERSIONS: [&str; 2] = ["2024-11-05", "2025-06-18"];

/// 给模型的操作说明（initialize 结果里返回一次，省掉每轮重复提示）。
const INSTRUCTIONS: &str = "\
先读后改：wsp_read 返回 summary.state 与 artifact_ref；后续把 artifact_ref 传进 artifact 字段即可，不要重复粘贴整段 WSP1。
oracle 同样可复用：首次传 oracle 对象，响应会带 oracle_ref；后续放到 oracle_ref 字段，省 token 也省解析。
改之前用 expect_state 钉住旧 state，防止把补丁打到已经前进的工件上。
任何写工具都返回 verification；没有 oracle 时只有结构验证，必须补 wsp_verify/wsp_propose 做行为验证。verify=strict 会强制要求 oracle 且 exact。
token 预算：limit/top 默认已截断；artifact 超过内联上限会自动省略并给 artifact_ref；wsp_stats 看延迟/错误/缓存。
错误是 JSON：按 error.code 分支（invalid_arguments 看 details.violations，state_mismatch 重新 wsp_read，unknown_ref 改传文本）。";

/// 粗估 token：ASCII 4 字符 / 1 token，非 ASCII 1 字符 / 1 token。
#[must_use]
pub fn estimate_tokens(text: &str) -> u64 {
    let mut scaled = 0u64;
    for ch in text.chars() {
        scaled += if ch.is_ascii() { 1 } else { 4 };
    }
    scaled.div_ceil(4)
}

struct Inner {
    cache: Mutex<cache::ArtifactCache>,
    oracles: Mutex<cache::OracleCache>,
    metrics: metrics::Metrics,
}

/// MCP 服务：可克隆、可跨线程共享；缓存与指标挂在共享内核上。
#[derive(Clone)]
pub struct Mcp {
    inner: Arc<Inner>,
}

impl Default for Mcp {
    fn default() -> Self {
        Self::new()
    }
}

impl Mcp {
    /// 新建（缓存条数读 `TRIT_MCP_CACHE`，字节上限读 `TRIT_MCP_CACHE_BYTES`）。
    #[must_use]
    pub fn new() -> Self {
        Self::with_caches(
            cache::ArtifactCache::from_env("w"),
            cache::OracleCache::from_env("o"),
        )
    }

    /// 指定缓存容量新建；0 表示只生成引用、不缓存。
    #[must_use]
    pub fn with_cache_capacity(capacity: usize) -> Self {
        Self::with_caches(
            cache::ArtifactCache::new("w", capacity),
            cache::OracleCache::new("o", capacity),
        )
    }

    fn with_caches(cache: cache::ArtifactCache, oracles: cache::OracleCache) -> Self {
        Self {
            inner: Arc::new(Inner {
                cache: Mutex::new(cache),
                oracles: Mutex::new(oracles),
                metrics: metrics::Metrics::new(),
            }),
        }
    }

    /// 处理一条 JSON-RPC；通知返回 `None`。
    pub fn dispatch(&self, request: &Value) -> Option<Value> {
        let Some(id) = request.get("id").cloned() else {
            self.inner.metrics.note_notification();
            return None;
        };
        self.inner.metrics.note_request();
        let method = request.get("method").and_then(Value::as_str).unwrap_or("");
        let empty = json!({});
        let params = request.get("params").unwrap_or(&empty);
        match method {
            "initialize" => {
                let requested = params
                    .get("protocolVersion")
                    .and_then(Value::as_str)
                    .unwrap_or(PROTOCOL_VERSION);
                let negotiated = if PROTOCOL_VERSIONS.contains(&requested) {
                    requested
                } else {
                    PROTOCOL_VERSION
                };
                Some(json!({
                    "jsonrpc": "2.0", "id": id,
                    "result": {
                        "protocolVersion": negotiated,
                        "capabilities": {"tools": {"listChanged": false}},
                        "serverInfo": {
                            "name": "trit-wspace",
                            "title": "trit-wspace 权重空间",
                            "version": env!("CARGO_PKG_VERSION"),
                        },
                        "instructions": INSTRUCTIONS,
                    }
                }))
            }
            "ping" => Some(json!({"jsonrpc": "2.0", "id": id, "result": {}})),
            "tools/list" => {
                let tools = tools();
                static USAGE: std::sync::OnceLock<(usize, u64)> = std::sync::OnceLock::new();
                let (bytes, tokens) = *USAGE.get_or_init(|| {
                    let text = tools_json();
                    (text.len(), estimate_tokens(text))
                });
                let count = tools.len();
                Some(json!({
                    "jsonrpc": "2.0", "id": id,
                    "result": {
                        "tools": tools,
                        "_meta": {
                            "usage": {"bytes": bytes, "tokens_est": tokens},
                            "count": count,
                        },
                    }
                }))
            }
            "tools/call" => {
                let Some(name) = params.get("name").and_then(Value::as_str) else {
                    return Some(json!({
                        "jsonrpc": "2.0", "id": id,
                        "error": {"code": -32602, "message": "tools/call 需要字符串 name"}
                    }));
                };
                Some(json!({
                    "jsonrpc": "2.0", "id": id,
                    "result": self.tools_call(name, params),
                }))
            }
            other => Some(json!({
                "jsonrpc": "2.0", "id": id,
                "error": {"code": -32601, "message": format!("未知方法：{other}")}
            })),
        }
    }

    /// 校验 + 执行 + 后处理 + 计时/指标；工具错误以 `isError` 结果返回。
    fn tools_call(&self, name: &str, params: &Value) -> Value {
        let started = Instant::now();
        let empty = json!({});
        let original = params.get("arguments").unwrap_or(&empty);
        let Some(schema) = tool_schema(name) else {
            return self.finish_err(
                name,
                ToolError::new(
                    "unknown_tool",
                    format!("未知工具：{name}"),
                    "先从 tools/list 选工具；不要臆造工具名。",
                    false,
                ),
                started,
            );
        };
        if !original.is_object() {
            return self.finish_err(
                name,
                ToolError::new(
                    "invalid_arguments",
                    "arguments 必须是对象",
                    "把参数放进 arguments: {...}",
                    true,
                ),
                started,
            );
        }
        if let Err(error) = validate::validate(&schema["inputSchema"], original) {
            return self.finish_err(name, error, started);
        }
        let policy = match VerifyPolicy::parse(original) {
            Ok(policy) => policy,
            Err(message) => return self.finish_err(name, error::classify(message), started),
        };
        let injected = exact::inject(original, policy);
        let args = injected.as_ref().unwrap_or(original);
        if Self::is_mutation(name) {
            if args.get("expect_state").is_some() {
                let net = match self.mutation_input(name, args) {
                    Ok(net) => net,
                    Err(message) => {
                        return self.finish_err(name, error::classify(message), started);
                    }
                };
                if let Err(message) = verify::check_expect(args, &net) {
                    return self.finish_err(name, error::classify(message), started);
                }
            }
            let has_oracle = args.get("oracle").is_some() || args.get("oracle_ref").is_some();
            if policy.requires_oracle() && !has_oracle {
                return self.finish_err(
                    name,
                    ToolError::new(
                        "missing_oracle",
                        format!("verify={} 需要 oracle", policy_label(policy)),
                        "补 oracle，或显式改用 verify=structural。",
                        true,
                    ),
                    started,
                );
            }
        }
        let _flight = self.inner.metrics.guard();
        let mut value = match self.call(name, args) {
            Ok(value) => value,
            Err(message) => return self.finish_err(name, error::classify(message), started),
        };
        let before = if Self::is_mutation(name) {
            self.mutation_input(name, args).ok()
        } else {
            None
        };
        if let Err(error) = self.postprocess(name, args, before.as_ref(), policy, &mut value) {
            return self.finish_err(name, error, started);
        }
        self.finish_ok(name, value, started)
    }

    fn finish_ok(&self, tool: &str, value: Value, started: Instant) -> Value {
        let text = serde_json::to_string(&value).unwrap_or_else(|_| "{}".to_string());
        let bytes = text.len() as u64;
        let tokens = estimate_tokens(&text);
        self.inner
            .metrics
            .record(tool, true, started.elapsed(), bytes, tokens);
        json!({
            "content": [{"type": "text", "text": text}],
            "isError": false,
            "_meta": {
                "usage": {"bytes": bytes, "tokens_est": tokens},
                "ms": started.elapsed().as_secs_f64() * 1000.0,
            },
        })
    }

    fn finish_err(&self, tool: &str, error: ToolError, started: Instant) -> Value {
        let payload = error.to_value();
        let text = serde_json::to_string(&payload).unwrap_or_else(|_| "{}".to_string());
        let bytes = text.len() as u64;
        let tokens = estimate_tokens(&text);
        self.inner
            .metrics
            .record(tool, false, started.elapsed(), bytes, tokens);
        json!({
            "content": [{"type": "text", "text": text}],
            "isError": true,
            "_meta": {
                "usage": {"bytes": bytes, "tokens_est": tokens},
                "ms": started.elapsed().as_secs_f64() * 1000.0,
            },
        })
    }

    /// 工件装载：先查 `w:` 引用，再按文本查缓存，最后 parse 并回填。
    pub(crate) fn parse_text(&self, raw: &str) -> Result<crate::Net, String> {
        if cache::is_reference("w", raw) {
            if let Ok(mut cache) = self.inner.cache.lock()
                && let Some(net) = cache.get(raw)
            {
                return Ok((*net).clone());
            }
            return Err(format!(
                "artifact_ref 失效或不存在：{raw}；请改传 WSP1 文本或文件路径重建引用"
            ));
        }
        if let Ok(mut cache) = self.inner.cache.lock()
            && let Some(net) = cache.get_text(raw)
        {
            return Ok((*net).clone());
        }
        let net = from_wsp(raw).map_err(|error| error.to_string())?;
        let canonical = to_wsp(&net);
        if let Ok(mut cache) = self.inner.cache.lock() {
            cache.put(canonical, net.clone());
        }
        Ok(net)
    }

    fn load(&self, args: &Value) -> Result<crate::Net, String> {
        self.parse_text(&load_text(args)?)
    }

    fn load_key(&self, args: &Value, key: &str) -> Result<crate::Net, String> {
        self.parse_text(&load_key_text(args, key)?)
    }

    fn load_optional(&self, args: &Value) -> Result<Option<crate::Net>, String> {
        if args.get("artifact").is_some() || args.get("path").is_some() {
            self.load(args).map(Some)
        } else {
            Ok(None)
        }
    }

    /// 装载 oracle：`oracle_ref` 命中缓存则免解析，否则解析对象并回填引用。
    fn load_oracle(&self, args: &Value, required: bool) -> Result<Option<crate::Oracle>, String> {
        if let Some(raw) = args.get("oracle_ref").and_then(Value::as_str) {
            if let Ok(mut cache) = self.inner.oracles.lock()
                && let Some(oracle) = cache.get(raw)
            {
                return Ok(Some((*oracle).clone()));
            }
            return Err(format!(
                "oracle_ref 失效或不存在：{raw}；改传 oracle 对象重建引用"
            ));
        }
        let Some(value) = args.get("oracle") else {
            if required {
                return Err("需要 oracle：传 oracle 对象或 oracle_ref".to_string());
            }
            return Ok(None);
        };
        let text = value.to_string();
        if let Ok(mut cache) = self.inner.oracles.lock()
            && let Some(oracle) = cache.get_text(&text)
        {
            return Ok(Some((*oracle).clone()));
        }
        let oracle = wire::oracle_from_value(value).map_err(err)?;
        if let Ok(mut cache) = self.inner.oracles.lock() {
            cache.put(text, oracle.clone());
        }
        Ok(Some(oracle))
    }

    fn required_oracle(&self, args: &Value) -> Result<crate::Oracle, String> {
        self.load_oracle(args, true)?
            .ok_or_else(|| "需要 oracle".to_string())
    }

    fn optional_oracle(&self, args: &Value) -> Result<Option<crate::Oracle>, String> {
        self.load_oracle(args, false)
    }

    /// 本次调用可复用的 oracle 引用（输入已是引用则回显）。
    fn oracle_reference(&self, args: &Value) -> Option<String> {
        if let Some(raw) = args.get("oracle_ref").and_then(Value::as_str) {
            return Some(raw.to_string());
        }
        let text = args.get("oracle")?.to_string();
        let reference = cache::reference("o", &text);
        self.inner
            .oracles
            .lock()
            .ok()
            .filter(|cache| cache.contains(&reference))
            .map(|_| reference)
    }

    fn mutation_input(&self, name: &str, args: &Value) -> Result<crate::Net, String> {
        match name {
            "wsp_task_merge" | "wsp_task_scale" | "wsp_task_combine" => self.load_key(args, "base"),
            _ => self.load(args),
        }
    }

    fn cache_text(&self, text: String, net: &crate::Net) -> String {
        let reference = cache::reference("w", &text);
        if let Ok(mut cache) = self.inner.cache.lock() {
            cache.put(text, net.clone());
        }
        reference
    }

    fn max_inline_bytes(&self) -> usize {
        std::env::var("TRIT_MCP_MAX_INLINE_BYTES")
            .ok()
            .and_then(|raw| raw.trim().parse::<usize>().ok())
            .unwrap_or(256 * 1024)
    }

    fn shape_field(&self, value: &mut Value, field: &str, args: &Value) {
        let Some(text) = value.get(field).and_then(Value::as_str) else {
            return;
        };
        let bytes = text.len();
        value["artifact_bytes"] = json!(bytes);
        let inline = args
            .get("inline_artifact")
            .and_then(Value::as_bool)
            .unwrap_or(true);
        if inline && bytes <= self.max_inline_bytes() {
            return;
        }
        if let Some(object) = value.as_object_mut() {
            object.remove(field);
        }
        value["artifact_omitted"] = json!(true);
        value["hint"] =
            json!("artifact 超过内联上限；用 artifact_ref 继续，或提高 TRIT_MCP_MAX_INLINE_BYTES");
    }

    /// 结果后处理：缓存工件、生成引用、跑统一验证块、按预算省略内联文本。
    fn postprocess(
        &self,
        name: &str,
        args: &Value,
        before: Option<&crate::Net>,
        policy: VerifyPolicy,
        value: &mut Value,
    ) -> Result<(), ToolError> {
        if let Some(reference) = self.oracle_reference(args) {
            value["oracle_ref"] = json!(reference);
        }
        if name == "wsp_repair" && value.get("found") == Some(&json!(false)) {
            value["verification"] = json!({
                "level": "behavioral",
                "ok": false,
                "found": false,
                "warnings": ["没有找到精确补丁；不要把它当成已验证修复"],
            });
            verify::strict_gate(policy, &value["verification"])?;
            return Ok(());
        }
        if name == "wsp_rebase" && value.get("rejected") == Some(&json!(true)) {
            value["verification"] = json!({
                "level": "structural",
                "ok": true,
                "rejected": true,
                "warnings": ["冲突导致整体放弃；target 未改变"],
            });
            return Ok(());
        }
        let Some(text) = value
            .get("artifact")
            .and_then(Value::as_str)
            .map(str::to_string)
        else {
            return Ok(());
        };
        let net = from_wsp(&text).map_err(|error| {
            ToolError::new(
                "verification_failed",
                format!("工具产出的工件无法重新解析：{error}"),
                "这是服务端 bug；请报告输入与工具名。",
                false,
            )
        })?;
        let reference = self.cache_text(text.clone(), &net);
        value["artifact_ref"] = json!(reference);
        self.shape_field(value, "artifact", args);

        if Self::is_mutation(name) {
            let Some(before) = before else {
                return Err(ToolError::new(
                    "verification_failed",
                    "缺少补丁前工件，无法做结构验证",
                    "重试并传 artifact/path（或 base）。",
                    true,
                ));
            };
            let oracle = self
                .optional_oracle(args)
                .map_err(|error| error::classify(error.to_string()))?;
            let require_after = flag(args, "require_after");
            let applied = value
                .get("applied")
                .and_then(Value::as_bool)
                .unwrap_or(true);
            let rolled_back = value
                .get("rolled_back")
                .and_then(Value::as_bool)
                .unwrap_or(false);
            let verification = verify::mutation(
                before,
                &net,
                oracle.as_ref(),
                require_after,
                policy,
                applied,
                rolled_back,
            )
            .map_err(error::classify)?;
            if let (None, Some(metrics)) = (value.get("verify"), verification.get("metrics")) {
                value["verify"] = metrics.clone();
            }
            value["verification"] = verification;
            verify::strict_gate(policy, &value["verification"])?;
        } else {
            value["verification"] = verify::read_integrity(&net);
        }
        Ok(())
    }

    fn is_mutation(name: &str) -> bool {
        matches!(
            name,
            "wsp_patch"
                | "wsp_apply_candidate"
                | "wsp_repair"
                | "wsp_rebase"
                | "wsp_transplant"
                | "wsp_dare_drop"
                | "wsp_run_script"
                | "wsp_task_merge"
                | "wsp_task_scale"
                | "wsp_task_combine"
        )
    }

    /// 记录一次 JSON 解析失败（stdio 循环用）。
    pub(crate) fn note_parse_error(&self) {
        self.inner.metrics.note_parse_error();
    }

    /// 服务指标（`wsp_stats`）：调用/错误/延迟分桶/缓存命中/并发峰值。
    #[must_use]
    pub fn stats(&self) -> Value {
        let cache = self
            .inner
            .cache
            .lock()
            .map_or_else(|_| json!(null), |cache| cache.stats());
        let oracles = self
            .inner
            .oracles
            .lock()
            .map_or_else(|_| json!(null), |cache| cache.stats());
        json!({
            "server": "trit-wspace",
            "protocol": PROTOCOL_VERSION,
            "protocol_versions": PROTOCOL_VERSIONS,
            "tools": tool_count(),
            "metrics": self.inner.metrics.snapshot(),
            "cache": cache,
            "oracle_cache": oracles,
            "config": {
                "max_inline_bytes": self.max_inline_bytes(),
                "cache": std::env::var("TRIT_MCP_CACHE").unwrap_or_else(|_| "32".to_string()),
                "verify": std::env::var("TRIT_MCP_VERIFY").unwrap_or_else(|_| "auto".to_string()),
            },
        })
    }

    fn call(&self, name: &str, args: &Value) -> Result<Value, String> {
        self.invoke(name, args)
    }
}

fn policy_label(policy: VerifyPolicy) -> &'static str {
    match policy {
        VerifyPolicy::Auto => "auto",
        VerifyPolicy::Structural => "structural",
        VerifyPolicy::Behavioral => "behavioral",
        VerifyPolicy::Strict => "strict",
    }
}
