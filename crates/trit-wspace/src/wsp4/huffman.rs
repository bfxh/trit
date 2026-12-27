//! WSP4 Huffman 解码（从 `wsp4.rs` 拆出，控制模块行数与分配护栏）。

use crate::error::{Error, Result};
use crate::wsp3::MAX_RAW_BYTES;

use super::{MAX_CODE_LEN, decode_table};

/// 按 256 码长 + 位流解码出 `raw_len` 个符号。
pub fn huffman_decode(data: &[u8], raw_len: usize) -> Result<Vec<u8>> {
    if data.len() < 256 {
        return Err(Error::Wire("WSP4 码长表截断".into()));
    }
    // 绝对上限与 WSP3 一致，避免压缩率护栏（1 bit/符号）仍允许 8 倍放大。
    if raw_len > MAX_RAW_BYTES {
        return Err(Error::Wire(format!(
            "WSP4 原始长度 {raw_len} 超过上限 {MAX_RAW_BYTES}"
        )));
    }
    // 分配护栏：每个符号至少 1 bit，声明符号数不得超过位流容量。
    if raw_len > (data.len() - 256).saturating_mul(8) {
        return Err(Error::Wire(format!(
            "WSP4 声明长度 {raw_len} 超出位流 {} 字节的符号上界",
            data.len() - 256
        )));
    }
    let lens: [u8; 256] = data[..256].try_into().expect("256 字节码长");
    let used = lens.iter().filter(|&&len| len > 0).count();
    if used == 0 {
        if raw_len == 0 && data.len() == 256 {
            return Ok(Vec::new());
        }
        return if raw_len == 0 {
            Err(Error::Wire("WSP4 空码表后仍有多余位流".into()))
        } else {
            Err(Error::Wire("WSP4 空码表但 raw_len > 0".into()))
        };
    }
    let table = decode_table(&lens)?;
    let bits = &data[256..];
    let mut out = Vec::with_capacity(raw_len);
    let mut code = 0u32;
    let mut len = 0u8;
    let mut pos = 0usize;
    while out.len() < raw_len {
        let byte = *bits
            .get(pos / 8)
            .ok_or_else(|| Error::Wire("WSP4 位流截断".into()))?;
        let bit = (byte >> (7 - (pos % 8))) & 1;
        pos += 1;
        code = (code << 1) | u32::from(bit);
        len += 1;
        if len > MAX_CODE_LEN as u8 {
            return Err(Error::Wire("WSP4 码长越界".into()));
        }
        if let Some(&symbol) = table.get(&(len, code)) {
            out.push(symbol);
            code = 0;
            len = 0;
        }
    }
    let used_bytes = pos.div_ceil(8);
    if used_bytes != bits.len() {
        return Err(Error::Wire(format!(
            "WSP4 位流尾部多出 {} 字节",
            bits.len() - used_bytes
        )));
    }
    if !pos.is_multiple_of(8) {
        let mask = (1u8 << (8 - pos % 8)) - 1;
        if bits.last().is_some_and(|byte| byte & mask != 0) {
            return Err(Error::Wire("WSP4 位流尾部填充位非零".into()));
        }
    }
    Ok(out)
}
