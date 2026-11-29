//! Markdown 容器嵌套预算，防止 `>` / 列表递归打爆栈。

use crate::FormatError;

pub(super) const MAX_NESTING: usize = 256;

pub(super) fn check(depth: usize) -> Result<(), FormatError> {
    if depth > MAX_NESTING {
        return Err(FormatError::Unsupported("markdown: nesting too deep"));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn boundary() {
        assert!(check(MAX_NESTING).is_ok());
        assert!(check(MAX_NESTING + 1).is_err());
    }
}
