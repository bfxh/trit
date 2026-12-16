//! Windows 路径名归一化风险：`evil.py.` / `evil.py ` 会被 Win32 解析成 `evil.py`。

use serde_json::{json, Value};

/// 任一路径分量以点或空格结尾，或含 NTFS 备用流标记 `::`，即拒绝。
pub(super) fn unsafe_windows_leaf(path: &str) -> bool {
    path.replace('\\', "/").split('/').any(|component| {
        !component.is_empty()
            && (component.contains("::") || component.ends_with('.') || component.ends_with(' '))
    })
}

pub(super) fn reject(path: &str) -> Value {
    json!({
        "path": path,
        "allowed": false,
        "rule": "windows-path-normalization",
        "reason": "path component ends with '.' or ' ' (or contains '::'); Win32 would resolve a different name",
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn windows_leaf_normalization() {
        for path in [
            "src/evil.py.",
            "src/evil.py ",
            "src/evil.py...",
            "src/dir./evil.py",
            "src\\evil.py.",
            "src/evil.py::$DATA",
        ] {
            assert!(unsafe_windows_leaf(path), "{path:?}");
        }
        for path in [
            "src/evil.py",
            "tests/test_x.py",
            "src/lib.rs",
            "C:/repo/a.py",
        ] {
            assert!(!unsafe_windows_leaf(path), "{path:?}");
        }
    }
}
