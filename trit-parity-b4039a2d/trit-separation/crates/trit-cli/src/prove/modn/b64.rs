//! 系数在证书里的写法：6 bit 一个字符的变长编码，字母表同 base64url。
//!
//! 系数几乎都在 `2^61` 量级，十进制要 19 个字符；按 6 bit 切只占 11 个。纯单项式的系数
//! 是 1 或 2 这样的小值，编码后退化成 1 个字符，比定长写满更省。旧证书里的十进制整数
//! 照样接受——`coeff` 两种都认。

use anyhow::{Context, Result, bail};
use serde_json::Value;

const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";

pub(super) fn encode(value: u64) -> String {
    let mut chars = Vec::with_capacity(11);
    let mut rest = value;
    loop {
        chars.push(ALPHABET[(rest & 0x3f) as usize]);
        rest >>= 6;
        if rest == 0 {
            break;
        }
    }
    chars.reverse();
    String::from_utf8(chars).expect("字母表是 ASCII")
}

pub(super) fn decode(text: &str) -> Result<u64> {
    if text.is_empty() || text.len() > 11 {
        bail!("系数编码长度应在 1 到 11 之间，收到 {}", text.len());
    }
    let mut value = 0u128;
    for byte in text.bytes() {
        let digit = ALPHABET
            .iter()
            .position(|&candidate| candidate == byte)
            .with_context(|| format!("系数编码含字母表之外的字符 {byte:?}"))?;
        value = value * 64 + u128::from(digit as u64);
    }
    u64::try_from(value).context("系数编码超出 u64")
}

/// 证书里的系数：新证书是编码字符串，旧证书是十进制整数。
pub(super) fn coeff(value: &Value) -> Result<u64> {
    match value {
        Value::String(text) => decode(text),
        other => other.as_u64().context("系数应为非负整数"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn values_round_trip() {
        for value in [0, 1, 7, 63, 64, (1u64 << 61) - 1, u64::MAX] {
            assert_eq!(decode(&encode(value)).expect("编码应当读回"), value);
        }
    }

    #[test]
    fn small_values_stay_short() {
        assert_eq!(encode(0), "A");
        assert_eq!(encode(1), "B");
        assert_eq!(encode(63), "_");
        assert_eq!(encode(u64::MAX).len(), 11);
    }

    #[test]
    fn bad_text_is_rejected() {
        assert!(decode("").is_err());
        assert!(decode("AAAAAAAAAAAA").is_err());
        assert!(decode("B\n").is_err());
        assert!(decode("zzzzzzzzzzz").is_err());
    }
}
