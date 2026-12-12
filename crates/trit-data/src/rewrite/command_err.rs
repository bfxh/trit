//! 外部命令的失败文本：把子进程留下的字节变成能读的诊断。
//!
//! stderr 不进成功判定，但它经常是唯一说明「为什么红」的东西 ⇒ 解不动 UTF-8 时也要留下字节数，
//! 不能让 `read_to_string` 的空 buf 把失败退化成只剩一个退出码。

/// stderr 字节 → 失败信息后缀：UTF-8 原文照登，否则给出字节数与替换后的可读片段。
pub fn stderr_text(bytes: &[u8]) -> String {
    match std::str::from_utf8(bytes) {
        Ok(text) => text.trim().to_string(),
        Err(_) => format!(
            "<非 UTF-8 stderr {} 字节> {}",
            bytes.len(),
            String::from_utf8_lossy(bytes).trim(),
        ),
    }
}
