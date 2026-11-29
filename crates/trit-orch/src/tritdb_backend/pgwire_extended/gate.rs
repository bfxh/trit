//! 扩展查询与简单查询共用的只读闸门（#781）。

/// 与简单查询路径一致的拒绝消息。
pub(super) const MESSAGE: &str = "only read-only SELECT statements are supported";

/// 返回 `None` 表示可执行；`Some` 是应当回给客户端的错误消息。
pub(super) fn check(columns: usize) -> Option<&'static str> {
    (columns == 0).then_some(MESSAGE)
}

#[cfg(test)]
mod tests {
    use super::{MESSAGE, check};

    #[test]
    fn zero_column_statement_is_rejected() {
        assert_eq!(check(0), Some(MESSAGE));
    }

    #[test]
    fn select_with_columns_is_allowed() {
        assert_eq!(check(1), None);
    }
}
