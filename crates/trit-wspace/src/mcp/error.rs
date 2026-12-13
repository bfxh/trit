//! MCP 工具错误：机器可读 `code` + 给模型看的 `hint`。
//!
//! 旧协议把失败塞成一整段中文；模型只能靠关键词猜怎么修。这里统一成
//! `{"error":{"code","message","hint","retryable","details"}}`，模型按 `code`
//! 分支，按 `hint` 修参数。

use serde_json::{Value, json};

/// 结构化工具错误。
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct ToolError {
    /// 稳定错误码（见 `docs/research/MCP-HARDENING.md`）。
    pub code: &'static str,
    /// 原始错误消息（保留中文，兼容旧调用方）。
    pub message: String,
    /// 下一步动作建议。
    pub hint: String,
    /// 同一次调用是否可在修正参数后立即重试。
    pub retryable: bool,
    /// 可选的违规明细（参数路径、期望类型、实际值）。
    pub details: Option<Value>,
}

impl ToolError {
    /// 构造错误。
    pub(crate) fn new(
        code: &'static str,
        message: impl Into<String>,
        hint: impl Into<String>,
        retryable: bool,
    ) -> Self {
        Self {
            code,
            message: message.into(),
            hint: hint.into(),
            retryable,
            details: None,
        }
    }

    /// 追加违规明细。
    #[must_use]
    pub(crate) fn with_details(mut self, details: Value) -> Self {
        self.details = Some(details);
        self
    }

    /// 线格式：错误对象本身。
    pub(crate) fn to_value(&self) -> Value {
        let mut value = json!({
            "error": {
                "code": self.code,
                "message": self.message,
                "hint": self.hint,
                "retryable": self.retryable,
            }
        });
        if let Some(details) = &self.details {
            value["error"]["details"] = details.clone();
        }
        value
    }
}

/// 把历史沿用的 `String` 错误映射到稳定错误码。
///
/// 只做关键词分类；映射不到时落到 `tool_failed`，不篡改原始消息。
pub(crate) fn classify(message: impl Into<String>) -> ToolError {
    let message = message.into();
    let (code, hint, retryable) = if message.starts_with("未知工具") {
        (
            "unknown_tool",
            "先从 tools/list 选工具；不要臆造工具名。",
            false,
        )
    } else if message.contains("artifact_ref") {
        (
            "unknown_ref",
            "引用可能已过期（服务重启/缓存淘汰）；改传 WSP1 文本或文件路径。",
            true,
        )
    } else if message.starts_with("需要 ") || message.contains("需要 oracle") {
        (
            "missing_argument",
            "补齐提示里的必填参数；oracle 可用 inputs/outputs 或 domain/vars/table。",
            true,
        )
    } else if message.contains("越界") || message.contains("超出") {
        (
            "out_of_range",
            "把数值收进提示的范围；limit/top 可用 0 表示不截断。",
            true,
        )
    } else if message.contains("形状") || message.contains("shape") || message.contains("维度")
    {
        (
            "shape_mismatch",
            "确认工件 arch 与 oracle 输入/输出维度一致（先 wsp_read 看 summary.arch）。",
            true,
        )
    } else if message.contains("过大") || message.contains("上限") {
        (
            "too_large",
            "缩小输入或改用 path/artifact_ref；单次输入上限 32 MiB。",
            false,
        )
    } else if message.contains("路径") || message.contains("工作区") {
        (
            "path_denied",
            "把文件放进 `mcp --root` 指定的工作区，并传相对路径。",
            false,
        )
    } else if message.contains("不支持") || message.contains("只支持") {
        (
            "unsupported",
            "改用文档列出的取值；不要传实验性或未实现的选项。",
            false,
        )
    } else if message.contains("expect_state") {
        (
            "state_mismatch",
            "重新 wsp_read 取当前 state，再按新工件重新生成补丁。",
            true,
        )
    } else if message.contains("冲突") {
        (
            "conflict",
            "先 wsp_read 取最新 state，再重新生成补丁或 rebase。",
            false,
        )
    } else {
        (
            "tool_failed",
            "读 error.message 定位；必要时先 wsp_read 复读工件。",
            false,
        )
    };
    ToolError::new(code, message, hint, retryable)
}
