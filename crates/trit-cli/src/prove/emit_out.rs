//! 结论的落盘与打印：证书写文件、`-f json` 打 stdout、其余打人读文本。

use anyhow::Result;
use serde_json::Value;

use super::ProveArgs;
use crate::output::Format;

pub(super) fn emit(value: &Value, text: &str, opts: &ProveArgs) -> Result<()> {
    let rendered = serde_json::to_string_pretty(value)?;
    if let Some(path) = &opts.cert {
        // 走 fsguard 防符号链接写穿；落盘用紧凑格式——缩进会把 2 MB 的表撑成 8 MB。
        let compact = serde_json::to_string(value)?;
        trit_fsguard::save::write(path, &compact, "证书文件").map_err(anyhow::Error::msg)?;
    }
    if opts.format == Format::Json {
        println!("{rendered}");
    } else {
        print!("{text}");
    }
    Ok(())
}
