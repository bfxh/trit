//! 十六进制编解码（从 `attest/pq.rs` 拆出，那支已顶到行数预算）。
//!
//! 只服务 ML-DSA 的公钥 / 签名落地：3309 字节签名 ↔ 6618 个字符。

use ml_dsa::{KeyInit, MlDsa65, VerifyingKey};

pub(super) fn to_hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        s.push_str(&format!("{b:02x}"));
    }
    s
}

pub(super) fn from_hex(text: &str) -> Option<Vec<u8>> {
    if !text.len().is_multiple_of(2) {
        return None;
    }
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len() / 2);
    for pair in bytes.chunks(2) {
        let hi = (pair[0] as char).to_digit(16)?;
        let lo = (pair[1] as char).to_digit(16)?;
        out.push((hi * 16 + lo) as u8);
    }
    Some(out)
}

/// [`super::verifying_key_hex`] 的反向：从十六进制还原公钥。长度不对直接拒。
pub fn vk_from_hex(hex: &str) -> Result<VerifyingKey<MlDsa65>, String> {
    let bytes = from_hex(hex).ok_or_else(|| "公钥不是合法 hex".to_string())?;
    VerifyingKey::<MlDsa65>::new_from_slice(&bytes)
        .map_err(|_| format!("公钥长度不对：{} 字节（ml-dsa-65 应为 1952）", bytes.len()))
}
