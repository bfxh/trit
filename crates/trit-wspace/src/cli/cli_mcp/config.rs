//! `mcp` 子命令的配置面：工作区根校验、并发 worker 解析、客户端配置打印。
//!
//! 从 `cli_mcp.rs` 拆出（行数预算）：入口只做分派，这里才是「配置从哪来、能不能用」。

use super::super::{Parsed, opt_usize};

/// 绑定工作区根：显式 `--root` 走 `set_root`，缺省时拒绝宽根。
pub(super) fn bind_root(root: Option<&str>) -> Result<(), String> {
    match root {
        Some(root) => crate::mcp::load::set_root(root),
        None => crate::mcp::load::refuse_wide_default_root(),
    }
}

/// worker 数：`--concurrency` 优先，其次 `TRIT_MCP_CONCURRENCY`，缺省 1。
pub(super) fn workers(parsed: &Parsed) -> Result<usize, String> {
    let env_workers = std::env::var("TRIT_MCP_CONCURRENCY")
        .ok()
        .and_then(|raw| raw.trim().parse::<usize>().ok())
        .unwrap_or(1);
    opt_usize(parsed, "concurrency", env_workers)
}

/// 打印客户端配置片段。
///
/// `--root` 缺省时用当前目录：客户端启动进程的 cwd 往往不是用户以为的目录，
/// 显式写死更可预测。根目录在这里就做一次与 `set_root` 同口径的校验——打印一份
/// 指向 `/` 或家目录的配置，等于把「启动时拒绝」推迟到用户粘完才报错。
pub(super) fn print(root: Option<&str>) -> Result<(), String> {
    let exe = std::env::current_exe().map_err(|error| format!("取可执行文件路径失败：{error}"))?;
    let exe = plain_path(&exe);
    let raw = match root {
        Some(root) => std::path::PathBuf::from(root),
        None => std::env::current_dir().map_err(|error| format!("取当前目录失败：{error}"))?,
    };
    let root = usable_root(&raw)?;
    let config = config_value(&exe, &root);
    println!(
        "{}",
        serde_json::to_string_pretty(&config).map_err(|error| error.to_string())?
    );
    Ok(())
}

/// 校验并规范化工作区根：存在、是目录、不是宽根；输出不带 Windows verbatim 前缀。
fn usable_root(raw: &std::path::Path) -> Result<String, String> {
    let path = raw
        .canonicalize()
        .map_err(|_| format!("工作区根不可用（不存在或非法）：{}", raw.display()))?;
    if !path.is_dir() {
        return Err(format!("工作区根不是目录：{}", path.display()));
    }
    if crate::mcp::load::is_wide_root(&path) {
        return Err(format!(
            "拒绝把 `{}` 写进配置：请用 `mcp --root <项目目录>` 指定一个子目录",
            plain_path(&path)
        ));
    }
    Ok(plain_path(&path))
}

/// `canonicalize` 在 Windows 上给 `\\?\C:\...`，粘进客户端配置会多一层前缀，去掉它。
fn plain_path(path: &std::path::Path) -> String {
    let text = path.to_string_lossy();
    match text.strip_prefix(r"\\?\UNC\") {
        Some(rest) => format!(r"\\{rest}"),
        None => text.strip_prefix(r"\\?\").unwrap_or(&text).to_string(),
    }
}

/// 构造 MCP 客户端配置片段；抽出来只为测试能钉住键名与参数顺序。
fn config_value(exe: &str, root: &str) -> serde_json::Value {
    serde_json::json!({
        "mcpServers": {
            "trit-wspace": {
                "command": exe,
                "args": ["mcp", "--root", root, "--concurrency", "4"],
            }
        }
    })
}

#[cfg(test)]
mod tests {
    #[test]
    fn config_shape_is_stable() {
        // 只钉住键名与参数顺序：路径随机器变化，不在这里断言。
        let exe = "C:\\trit\\trit-wspace.exe";
        let config = super::config_value(exe, "C:\\models");
        let server = &config["mcpServers"]["trit-wspace"];
        assert_eq!(server["command"], exe);
        let args: Vec<&str> = server["args"]
            .as_array()
            .expect("args")
            .iter()
            .filter_map(|value| value.as_str())
            .collect();
        assert_eq!(args, ["mcp", "--root", "C:\\models", "--concurrency", "4"]);
    }

    #[test]
    fn plain_path_strips_verbatim_prefix() {
        use std::path::Path;
        assert_eq!(super::plain_path(Path::new(r"\\?\C:\repo")), r"C:\repo");
        assert_eq!(
            super::plain_path(Path::new(r"\\?\UNC\host\share")),
            r"\\host\share"
        );
        assert_eq!(super::plain_path(Path::new("/repo")), "/repo");
    }

    #[test]
    fn usable_root_rejects_wide_and_missing() {
        // 宽根：文件系统根一律拒绝，和 `set_root` 同口径。
        let wide = std::path::Path::new(std::path::MAIN_SEPARATOR_STR);
        assert!(super::usable_root(wide).is_err());
        // 不存在的目录也拒绝：配置里写一条打不开的根，客户端启动才发现。
        assert!(super::usable_root(std::path::Path::new("definitely/not/here")).is_err());
    }
}
