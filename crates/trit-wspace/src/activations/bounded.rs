//! 激活文件的有界读取：只读 16 字节头，再按声明形状限长读 payload（不整文件读入）。

use std::fs::File;
use std::io::{self, Read};
use std::path::Path;
/// 打开文件并读至多 16 字节头；截断时按实际字节数报“太短”。
pub(super) fn open_head(path: &Path) -> Result<(File, Vec<u8>), String> {
    let mut file =
        File::open(path).map_err(|error| format!("读 {} 失败：{error}", path.display()))?;
    let mut head = Vec::with_capacity(16);
    (&mut file)
        .take(16)
        .read_to_end(&mut head)
        .map_err(|error| format!("读 {} 失败：{error}", path.display()))?;
    if head.len() < 16 {
        return Err(format!(
            "{} 太短（{} 字节，至少 16）",
            path.display(),
            head.len()
        ));
    }
    Ok((file, head))
}

/// 从 `reader` 最多读 `payload + 1` 字节（有界），用于判断长度是否恰好。
fn read_bounded_tail(reader: &mut impl Read, payload: usize) -> io::Result<Vec<u8>> {
    let mut tail = Vec::with_capacity(payload.min(1 << 20));
    reader.take(payload as u64 + 1).read_to_end(&mut tail)?;
    Ok(tail)
}

/// 校验文件总长恰为 `expected` 并读出 `expected - 16` 字节 payload。
///
/// 常规文件先用 metadata 长度早拒（不读 payload）；非普通文件/并发变动时
/// 仍只读到 `payload + 1` 字节，避免被任意大文件拖入整份内存。
pub(super) fn read_payload(
    path: &Path,
    file: &mut File,
    expected: usize,
    desc: &str,
) -> Result<Vec<u8>, String> {
    let mismatch = |actual: u64| {
        format!(
            "{} 长度 {} != 期望 {expected}（{desc}）",
            path.display(),
            actual
        )
    };
    if let Ok(metadata) = file.metadata()
        && metadata.is_file()
        && metadata.len() != expected as u64
    {
        return Err(mismatch(metadata.len()));
    }
    let payload = expected - 16;
    let tail = read_bounded_tail(file, payload)
        .map_err(|error| format!("读 {} 失败：{error}", path.display()))?;
    if tail.len() != payload {
        return Err(mismatch((16 + tail.len()) as u64));
    }
    Ok(tail)
}

#[cfg(test)]
mod tests {
    use super::read_bounded_tail;
    use std::io::Cursor;

    #[test]
    fn r80_bounded_tail_reads_at_most_payload_plus_one() {
        let mut reader = Cursor::new(vec![0u8; 1024]);
        let tail = read_bounded_tail(&mut reader, 4).expect("read");
        assert_eq!(tail.len(), 5);
        assert_eq!(reader.position(), 5);
    }
}
