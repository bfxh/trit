//! `mcp` 子命令的配置面：工作区根、并发 worker、监听地址与客户端配置打印。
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
/// `--print-config` 分两种形态：默认给 stdio（`command` + `args`），带 `--listen`
/// 时给 Streamable HTTP（单个 `url`）。stdio 形态下 `--root` 缺省用当前目录——
/// 客户端启动进程的 cwd 往往不是用户以为的目录，显式写死更可预测；根目录在这里
/// 就做一次与 `set_root` 同口径的校验，免得粘完配置才在启动时报错。
pub(super) fn print(root: Option<&str>, listen: Option<&str>) -> Result<(), String> {
    let config = match listen {
        Some(addr) => url_config(addr)?,
        None => {
            let exe = std::env::current_exe()
                .map_err(|error| format!("取可执行文件路径失败：{error}"))?;
            let raw = match root {
                Some(root) => std::path::PathBuf::from(root),
                None => {
                    std::env::current_dir().map_err(|error| format!("取当前目录失败：{error}"))?
                }
            };
            config_value(&plain_path(&exe), &usable_root(&raw)?)
        }
    };
    println!(
        "{}",
        serde_json::to_string_pretty(&config).map_err(|error| error.to_string())?
    );
    Ok(())
}

/// `--listen` 的客户端配置：Streamable HTTP 客户端只认一个 `url`。
fn url_config(addr: &str) -> Result<serde_json::Value, String> {
    let parsed: std::net::SocketAddr = addr
        .parse()
        .map_err(|_| format!("监听地址要写成 ip:port（例如 127.0.0.1:8765）：{addr}"))?;
    if !parsed.ip().is_loopback() {
        return Err(format!("只允许绑回环地址（收到 {parsed}）"));
    }
    Ok(serde_json::json!({
        "mcpServers": {"trit-wspace": {"url": format!("http://{parsed}/mcp")}}
    }))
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
#[path = "config_tests.rs"]
mod tests;
