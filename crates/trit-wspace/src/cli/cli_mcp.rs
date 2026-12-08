//! `mcp` 子命令的入口：工作区根、并发 worker 与 stdio 传输选择。

use super::{opt_usize, parse};

pub(super) fn run(args: &[String]) -> Result<(), String> {
    let parsed = parse(args, &[])?;
    if let Some(root) = parsed.values.get("root") {
        crate::mcp::load::set_root(root)?;
    } else {
        crate::mcp::load::refuse_wide_default_root()?;
    }
    let env_workers = std::env::var("TRIT_MCP_CONCURRENCY")
        .ok()
        .and_then(|raw| raw.trim().parse::<usize>().ok())
        .unwrap_or(1);
    let workers = opt_usize(&parsed, "concurrency", env_workers)?;
    let result = if workers > 1 {
        crate::mcp::serve_concurrent(std::io::stdin().lock(), std::io::stdout(), workers)
    } else {
        crate::mcp::serve(std::io::stdin().lock(), std::io::stdout())
    };
    result.map_err(|error| error.to_string())
}
