//! `mcp` 子命令入口：根、并发、stdio/HTTP 传输与配置打印；细节在 `config` 与 `http`。
mod config;
mod http;
use super::parse;

pub(super) fn run(args: &[String]) -> Result<(), String> {
    let parsed = parse(args, &["print-config"])?;
    let root = parsed.values.get("root").cloned();
    if parsed.switches.contains("print-config") {
        let listen = parsed.values.get("listen").map(String::as_str);
        return config::print(root.as_deref(), listen);
    }
    config::bind_root(root.as_deref())?;
    if let Some(addr) = parsed.values.get("listen") {
        return http::serve(addr);
    }
    let workers = config::workers(&parsed)?;
    let result = if workers > 1 {
        crate::mcp::serve_concurrent(std::io::stdin().lock(), std::io::stdout(), workers)
    } else {
        crate::mcp::serve(std::io::stdin().lock(), std::io::stdout())
    };
    result.map_err(|error| error.to_string())
}
