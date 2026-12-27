//! 认领路径的覆盖关系。
//!
//! 两条路径要么相等，要么按 `/` 边界互为前缀。Windows 下大小写不敏感，
//! 尾斜杠不算语义——这两条都必须在同一处抹平，否则两个执行器能各拿一条
//! 看起来“不同”的认领同时写同一个文件。

/// 两条路径是否重叠：互为前缀（按 `/` 边界）或相等。
pub fn paths_overlap(left: &str, right: &str) -> bool {
    covers(left, right) || covers(right, left)
}

pub(crate) fn covers(scope: &str, path: &str) -> bool {
    // Windows 文件系统不区分大小写：`src/Foo.rs` 与 `src/foo.rs` 是同一个文件。
    // 认领/门禁必须在同一口径上比较，否则两个执行器可以各拿一条“不同路径”的
    // 认领同时写同一文件。Linux 保持大小写敏感（`cfg!` 在编译期折叠）。
    if cfg!(windows) {
        let scope = scope.to_ascii_lowercase();
        let path = path.to_ascii_lowercase();
        covers_exact(&scope, &path)
    } else {
        covers_exact(scope, path)
    }
}

fn covers_exact(scope: &str, path: &str) -> bool {
    // 尾斜杠是宿主的习惯写法（"这个目录"），不是语义的一部分。不在这里抹平，
    // `crates/a/` 就锁不住 `crates/a/src/lib.rs` —— 两张互不冲突的锁能同时开出来。  // stale-ref-ok: 路径示例
    let scope = scope.trim_end_matches('/');
    let path = path.trim_end_matches('/');
    scope == path
        || (path.len() > scope.len()
            && path.starts_with(scope)
            && path.as_bytes().get(scope.len()) == Some(&b'/'))
}

pub(crate) fn overlaps(scopes: &[String], paths: &[String]) -> bool {
    scopes
        .iter()
        .any(|scope| paths.iter().any(|path| paths_overlap(scope, path)))
}
