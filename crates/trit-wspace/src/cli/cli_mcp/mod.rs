//! `mcp` 子命令的入口：工作区根、并发 worker、stdio 传输，以及客户端配置打印。
//!
//! `--print-config` 只输出可直接粘进 MCP 客户端配置的 JSON，然后退出；其余情况
//! 进入 stdio 服务循环。细节在 `config`，这里只留分派。

mod config;

use super::parse;

pub(super) fn run(args: &[String]) -> Result<(), String> {
    let parsed = parse(args, &["print-config"])?;
    let root = parsed.values.get("root").cloned();
    if parsed.switches.contains("print-config") {
        return config::print(root.as_deref());
    }
    config::bind_root(root.as_deref())?;
    let workers = config::workers(&parsed)?;
    let result = if workers > 1 {
        crate::mcp::serve_concurrent(std::io::stdin().lock(), std::io::stdout(), workers)
    } else {
        crate::mcp::serve(std::io::stdin().lock(), std::io::stdout())
    };
    result.map_err(|error| error.to_string())
}
