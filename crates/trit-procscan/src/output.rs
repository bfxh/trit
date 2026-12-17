//! 事件 JSONL 落盘：统一走 `trit_fsguard::save::write`，避免裸写截断硬链接/符号链接目标。

use std::path::Path;

use anyhow::Result;

use crate::event::Event;

pub(crate) fn write_events(path: &Path, events: &[Event]) -> Result<()> {
    let mut text = String::new();
    for event in events {
        text.push_str(&event.to_json().to_string());
        text.push('\n');
    }
    trit_fsguard::save::write(path, text, "事件")
        .map_err(|error| anyhow::anyhow!("写 {} 失败：{error}", path.display()))
}
