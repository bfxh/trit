//! 路径穿越拒绝：`tests/../src/evil.py` 不能被当成测试路径。

use serde_json::{json, Value};

pub(super) fn has_parent_dir(path: &str) -> bool {
    path.replace('\\', "/")
        .split('/')
        .any(|component| component == "..")
}

pub(super) fn reject(path: &str) -> Value {
    json!({
        "path": path,
        "allowed": false,
        "rule": "path-traversal",
        "reason": "path contains '..'; normalize the path before checking test paths",
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn detects_parent_components() {
        for path in [
            "tests/../src/evil.py",
            "tests/../../src/evil.py",
            "tests\\..\\src\\evil.py",
            "a/../b.py",
        ] {
            assert!(has_parent_dir(path), "{path:?}");
        }
        for path in ["tests/test_x.py", "tests/./x.py", "src/evil.py"] {
            assert!(!has_parent_dir(path), "{path:?}");
        }
    }
}
