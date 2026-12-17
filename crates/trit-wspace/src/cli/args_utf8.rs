//! 命令行参数 UTF-8 收集：拒绝非 UTF-8 字节，避免 `std::env::args` panic。

pub(super) fn collect() -> Result<Vec<String>, String> {
    let mut out = Vec::new();
    for arg in std::env::args_os().skip(1) {
        let text = arg
            .into_string()
            .map_err(|_| "命令行参数不是合法 UTF-8".to_string())?;
        out.push(text);
    }
    Ok(out)
}
