//! 三值权重网络的模型错误。

/// 模型错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum ModelError {
    /// 没有层。
    #[error("模型没有任何层")]
    Empty,
    /// 形状不合法。
    #[error("第 {layer} 层形状不合法：{message}")]
    Shape {
        /// 层下标。
        layer: usize,
        /// 说明。
        message: String,
    },
    /// 权重或偏置超出 `{-1,0,1}`。
    #[error("权重/偏置只能是 -1/0/1，实际 {0}")]
    Value(i8),
    /// JSON 解析失败。
    #[error("模型 JSON 解析失败：{0}")]
    Json(String),
    /// 前向输入含未知值 `X`；需要精确解析请用 `analyze`。
    #[error("输入第 {0} 项是未知值 X；forward 只接受完整赋值，请用 analyze")]
    UnknownInput(usize),
}
