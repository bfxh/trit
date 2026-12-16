//! PBKDF2-HMAC（RFC 8018 §5.2）的三种外壳：passlib 的 `$pbkdf2…$`、Django 的
//! `pbkdf2_sha256$…`、LDAP 的 `{PBKDF2-SHA256}…`。
//!
//! passlib 三种 ident：`$pbkdf2$`（HMAC-SHA1）、`$pbkdf2-sha256$`、`$pbkdf2-sha512$`；
//! 盐与标签是 passlib 的 "adapted base64"（标准字母表，`+` 写成 `.`，无填充）。
//! Django 的盐是 UTF-8 原文、标签是带 `=` 填充的标准 base64；LDAP 的盐/标签仍是 ab64。
//! 参考向量由 passlib 生成、再用 `hashlib.pbkdf2_hmac` 逐字节复核（见 `pbkdf2_tests.rs`）。

use pwaudit::target::{sha1, sha256, sha512};

use super::{Scheme, base64};

/// 三种 PRF 之一。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Prf {
    Sha1,
    Sha256,
    Sha512,
}

impl Prf {
    /// 台账 `family` 与算法列比对的族名。
    pub fn name(self) -> &'static str {
        match self {
            Prf::Sha1 => "pbkdf2-sha1",
            Prf::Sha256 => "pbkdf2-sha256",
            Prf::Sha512 => "pbkdf2-sha512",
        }
    }

    /// 单块输出字节数，也是 HMAC 的摘要长度。
    pub(crate) fn hash_len(self) -> usize {
        match self {
            Prf::Sha1 => 20,
            Prf::Sha256 => 32,
            Prf::Sha512 => 64,
        }
    }

    /// 标定数组下标（长度 3）。
    pub(crate) fn index(self) -> usize {
        match self {
            Prf::Sha1 => 0,
            Prf::Sha256 => 1,
            Prf::Sha512 => 2,
        }
    }

    fn digest(self, data: &[u8]) -> Vec<u8> {
        match self {
            Prf::Sha1 => sha1(data).to_vec(),
            Prf::Sha256 => sha256(data).to_vec(),
            Prf::Sha512 => sha512(data).to_vec(),
        }
    }
}

/// HMAC（RFC 2104）：sha1/sha256 的块长 64 字节，sha512 是 128。
fn hmac(prf: Prf, key: &[u8], msg: &[u8]) -> Vec<u8> {
    let block = if prf == Prf::Sha512 { 128 } else { 64 };
    let mut k = [0u8; 128];
    let k = &mut k[..block];
    if key.len() > block {
        let d = prf.digest(key);
        k[..d.len()].copy_from_slice(&d);
    } else {
        k[..key.len()].copy_from_slice(key);
    }
    let mut inner = Vec::with_capacity(block + msg.len());
    inner.extend(k.iter().map(|b| b ^ 0x36));
    inner.extend_from_slice(msg);
    let ih = prf.digest(&inner);
    let mut outer = Vec::with_capacity(block + ih.len());
    outer.extend(k.iter().map(|b| b ^ 0x5c));
    outer.extend_from_slice(&ih);
    prf.digest(&outer)
}

/// PBKDF2-HMAC：`T_i = U_1 xor … xor U_c`，`U_1 = PRF(pw, salt || INT_32_BE(i))`。
pub(crate) fn derive(pw: &str, salt: &[u8], prf: Prf, rounds: u32, dklen: usize) -> Vec<u8> {
    let pw = pw.as_bytes();
    let mut out = Vec::with_capacity(dklen);
    let mut block: u32 = 1;
    while out.len() < dklen {
        let mut msg = Vec::with_capacity(salt.len() + 4);
        msg.extend_from_slice(salt);
        msg.extend_from_slice(&block.to_be_bytes());
        let mut u = hmac(prf, pw, &msg);
        let mut t = u.clone();
        for _ in 1..rounds {
            u = hmac(prf, pw, &u);
            for (a, b) in t.iter_mut().zip(u.iter()) {
                *a ^= b;
            }
        }
        let take = (dklen - out.len()).min(prf.hash_len());
        out.extend_from_slice(&t[..take]);
        block += 1;
    }
    out
}

/// passlib 的 adapted base64：标准字母表，`+` 写成 `.`，无填充。
fn ab64_decode(s: &str) -> Option<Vec<u8>> {
    let mapped: String = s.chars().map(|c| if c == '.' { '+' } else { c }).collect();
    super::base64::phc_decode(&mapped)
}

/// 解析整条 passlib 串；只认上面三种 ident，其它 ident 报 `unsupported_kdf`。
pub(crate) fn parse(s: &str) -> Result<Scheme, &'static str> {
    let parts: Vec<&str> = s.split('$').collect();
    if parts.len() != 5 || !parts[0].is_empty() {
        return Err("bad_input");
    }
    let prf = match parts[1] {
        "pbkdf2" => Prf::Sha1,
        "pbkdf2-sha256" => Prf::Sha256,
        "pbkdf2-sha512" => Prf::Sha512,
        _ => return Err("unsupported_kdf"),
    };
    let rounds: u32 = parts[2].parse().map_err(|_| "bad_input")?;
    if rounds == 0 {
        return Err("bad_input");
    }
    let salt = ab64_decode(parts[3]).ok_or("bad_input")?;
    let tag = ab64_decode(parts[4]).ok_or("bad_input")?;
    if salt.is_empty() || salt.len() > 1024 || tag.is_empty() || tag.len() > 1024 {
        return Err("bad_input");
    }
    Ok(Scheme::Pbkdf2 {
        prf,
        rounds,
        salt,
        tag,
    })
}

/// Django 的 `pbkdf2_sha256$…` / `pbkdf2_sha1$…`：盐是 UTF-8 原文，标签是带填充的标准 base64。
pub(crate) fn parse_django(s: &str) -> Option<Result<Scheme, &'static str>> {
    for (prefix, prf) in [("pbkdf2_sha256$", Prf::Sha256), ("pbkdf2_sha1$", Prf::Sha1)] {
        if let Some(rest) = s.strip_prefix(prefix) {
            return Some(parse_fields(prf, rest, true));
        }
    }
    None
}

/// LDAP（passlib `ldap_pbkdf2_*`）：`{PBKDF2-SHA256}1000$<ab64 盐>$<ab64 标签>`；
/// `{PBKDF2}`（passlib 的写法）与 `{PBKDF2-SHA1}` 都是 SHA-1。
pub(crate) fn parse_ldap(s: &str) -> Option<Result<Scheme, &'static str>> {
    let (ident, rest) = s.strip_prefix('{')?.split_once('}')?;
    let up = ident.to_ascii_uppercase();
    if !up.starts_with("PBKDF2") {
        return None;
    }
    let prf = match up.as_str() {
        "PBKDF2" | "PBKDF2-SHA1" => Prf::Sha1,
        "PBKDF2-SHA256" => Prf::Sha256,
        "PBKDF2-SHA512" => Prf::Sha512,
        _ => return Some(Err("unsupported_kdf")),
    };
    Some(parse_fields(prf, rest, false))
}

/// 这条串看起来是 Django / LDAP 外壳，交给上面两个解析器，不当成 hex 快哈希。
pub(crate) fn looks_aliased(s: &str) -> bool {
    s.starts_with("pbkdf2_sha") || s.starts_with('{')
}

/// 两种外壳共用 `<轮数>$<盐>$<标签>` 三段；`django=true` 时盐按原文、标签按带填充标准 base64。
fn parse_fields(prf: Prf, rest: &str, django: bool) -> Result<Scheme, &'static str> {
    let parts: Vec<&str> = rest.split('$').collect();
    if parts.len() != 3 {
        return Err("bad_input");
    }
    let rounds: u32 = parts[0].parse().map_err(|_| "bad_input")?;
    if rounds == 0 {
        return Err("bad_input");
    }
    let (salt, tag) = if django {
        let tag = base64::phc_decode(parts[2].trim_end_matches('=')).ok_or("bad_input")?;
        (parts[1].as_bytes().to_vec(), tag)
    } else {
        (
            ab64_decode(parts[1]).ok_or("bad_input")?,
            ab64_decode(parts[2]).ok_or("bad_input")?,
        )
    };
    if salt.is_empty() || salt.len() > 1024 || tag.is_empty() || tag.len() > 1024 {
        return Err("bad_input");
    }
    Ok(Scheme::Pbkdf2 {
        prf,
        rounds,
        salt,
        tag,
    })
}

#[cfg(test)]
#[path = "pbkdf2_tests.rs"]
mod tests;
