//! bcrypt：`$2a$` / `$2b$` / `$2y$` 共用同一算法（三者的差异只在历史实现的长度处理上）。

use super::base64;
use super::blowfish::bcrypt_raw;

/// bcrypt 的口令一律补一个 NUL 再进 key schedule（参考实现如此，不加会全体对不上向量）。
fn key_of(pw: &str) -> Vec<u8> {
    let mut k = pw.as_bytes().to_vec();
    k.push(0);
    k
}

/// 算出 23 字节密文，并编码成 31 个 bcrypt-base64 字符。
pub(crate) fn hash(pw: &str, salt: &[u8; 16], cost: u32) -> String {
    let raw = bcrypt_raw(&key_of(pw), salt, cost);
    base64::bcrypt_encode(&raw)
}

/// 解析 `$2b$<cost>$<22salt><31hash>`：返回 (cost, salt, tag 字符串)。
pub(crate) fn parse(s: &str) -> Option<(u32, [u8; 16], String)> {
    #[rustfmt::skip]
    let rest = s.strip_prefix("$2a$").or_else(|| s.strip_prefix("$2b$")).or_else(|| s.strip_prefix("$2y$"))?;
    let (cost_s, tail) = rest.split_once('$')?;
    if cost_s.len() != 2 {
        return None;
    }
    let cost: u32 = cost_s.parse().ok()?;
    if !(4..=31).contains(&cost) {
        return None;
    }
    if tail.len() != 53 {
        return None;
    }
    let (salt_s, tag) = tail.split_at(22);
    let salt = base64::bcrypt_decode(salt_s)?;
    if salt.len() != 16 || tag.len() != 31 {
        return None;
    }
    let arr: [u8; 16] = salt.as_slice().try_into().ok()?;
    Some((cost, arr, tag.to_string()))
}
