//! WSP4 编码入口（拆自 `wsp4.rs`，守住模块预算）。

use crate::error::Result;
use crate::net::Net;
use crate::wsp2::bytes::fnv;
use crate::wsp2::to_wsp2;

use super::{HEADER, MAGIC, VERSION, huffman_encode};

/// 把网络编码成 WSP4（先 WSP2，再 Huffman；压缩不更小就原样存）。
pub fn to_wsp4(net: &Net) -> Result<Vec<u8>> {
    let raw = to_wsp2(net)?;
    let packed = huffman_encode(&raw);
    let (method, body) = match packed {
        Some(body) if body.len() < raw.len() => (1u8, body),
        _ => (0u8, raw.clone()),
    };
    let mut out = Vec::with_capacity(HEADER + body.len() + 8);
    out.extend_from_slice(MAGIC);
    out.push(VERSION);
    out.push(method);
    out.extend_from_slice(
        &u64::try_from(raw.len())
            .expect("usize <= u64")
            .to_le_bytes(),
    );
    out.extend_from_slice(&body);
    let checksum = fnv(&out);
    out.extend_from_slice(&checksum.to_le_bytes());
    Ok(out)
}
