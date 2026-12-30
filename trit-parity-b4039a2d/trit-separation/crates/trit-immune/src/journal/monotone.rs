//! adopt 前的单调性检查：合并只许增长，缩短就拒绝。
//!
//! [`super::Journal::adopt`] 是**整文件重写**——对端回什么就落什么，从不比对本机。
//! 于是只要对端回的规范日志比本机少，本地就静默丢条目（只剩一代 `.backup` 能捞）。
//! 这不是假设：对端 `-f` 指到一个刚建的空账本（运维最常见的错法）就会把本机账本
//! 清成只剩头部。而 δ-CRDT 合并的定义是**并集**，所以「本机每一条都必须出现在对端
//! 回帧里」本来就该成立；这里把它从隐含前提变成硬检查，违反就一条不落、直接报错。
//!
//! 用 HLC 戳做身份：`<物理>:<计数>:<写者>` 在合并里就是条目的唯一键（归并按它去重）。

use super::parse_stamped_line;
use crate::delta::Stamped;
use std::collections::HashSet;
use std::io;
use std::path::Path;

/// 校验 `canonical` 覆盖本机日志的每一条；缺一条就 `InvalidData`（调用方据此不落盘）。
pub(crate) fn check(path: &Path, canonical: &[Stamped]) -> io::Result<()> {
    let text = std::fs::read_to_string(path)?;
    let have: HashSet<String> = canonical.iter().map(|s| s.ts.to_string()).collect();
    let (mut local, mut missing) = (0usize, 0usize);
    for (i, line) in text.lines().enumerate() {
        if i == 0 || line.trim().is_empty() {
            continue; // 头部行 / 空行
        }
        let (ts, _) = parse_stamped_line(line).map_err(|e| {
            io::Error::new(io::ErrorKind::InvalidData, format!("第 {} 行：{e}", i + 1))
        })?;
        local += 1;
        if !have.contains(&ts.to_string()) {
            missing += 1;
        }
    }
    if missing == 0 {
        return Ok(());
    }
    Err(io::Error::new(
        io::ErrorKind::InvalidData,
        format!(
            "对端回的日志缺本机已有 {missing} 条（本机 {local} 条 → 对端 {} 条），拒绝采纳：合并只许增长。常见原因：对端 -f 指到空的/别的账本、对端日志被截断，或对端不是同一份历史。",
            canonical.len()
        ),
    ))
}
