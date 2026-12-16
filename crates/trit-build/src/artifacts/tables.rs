//! `truth.csv` 流式渲染：表头 + 每行 `code,变量值...,verdict`。
//!
//! 只按 64 KiB 分块保留字节，峰值不随行数增长；精确值仍由 `truth.tritbin` 承担。

use std::io::{self, Write};

use super::text;
use trit_core::value::Ternary;

pub(super) const CHUNK_BYTES: usize = 64 * 1024;

pub(crate) fn write_truth_csv<W: Write + ?Sized>(
    out: &mut W,
    vars: &[String],
    values: &[Ternary],
) -> io::Result<()> {
    let mut buf = Vec::with_capacity(CHUNK_BYTES + 128);
    buf.extend_from_slice(b"code,");
    for var in vars {
        buf.extend_from_slice(var.as_bytes());
        buf.push(b',');
    }
    buf.extend_from_slice(b"verdict\n");
    for (code, value) in values.iter().enumerate() {
        text::push_code(&mut buf, code);
        buf.push(b',');
        let mut rest = code;
        for _ in vars {
            let digit = rest % 3;
            rest /= 3;
            buf.extend_from_slice(match digit {
                0 => b"-1",
                1 => b"0",
                _ => b"1",
            });
            buf.push(b',');
        }
        buf.extend_from_slice(match value {
            Ternary::False => b"-1",
            Ternary::Unknown => b"0",
            _ => b"1",
        });
        buf.push(b'\n');
        if buf.len() >= CHUNK_BYTES {
            out.write_all(&buf)?;
            buf.clear();
        }
    }
    out.write_all(&buf)
}

#[cfg(test)]
mod tests;
