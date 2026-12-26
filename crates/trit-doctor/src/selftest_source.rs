//! 读 `tools/selftest.ps1` 与其 `tools/selftest/*.ps1` 分段，供 ledger 面核对断言号。

use std::fs;
use std::path::Path;

pub(crate) fn read(root: &Path) -> Option<String> {
    let main = root.join("tools").join("selftest.ps1");
    if !main.is_file() {
        return None;
    }
    let mut paths = vec![main];
    if let Ok(entries) = fs::read_dir(root.join("tools").join("selftest")) {
        let mut parts: Vec<_> = entries
            .filter_map(Result::ok)
            .map(|entry| entry.path())
            .filter(|path| {
                path.is_file() && path.extension().and_then(|s| s.to_str()) == Some("ps1")
            })
            .collect();
        parts.sort();
        paths.extend(parts);
    }
    let mut out = String::new();
    for (index, path) in paths.iter().enumerate() {
        if index > 0 {
            out.push('\n');
        }
        out.push_str(&crate::read_optional(path)?);
    }
    Some(out)
}
