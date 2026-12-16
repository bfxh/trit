//! 同步帧认证原语：SHA-256（FIPS 180-4）与 HMAC-SHA256（RFC 2104）。
//!
//! 为什么免疫系统需要它：无认证的同步通道上，最毒的攻击不是伪造"漏洞"，
//! 而是注入一条伪造的 `Record{+1}` 把漏洞节点**洗白**——伪造"安全"判决。
//! PSK + HMAC-SHA256 保证同步帧的完整性与来源（预共享密钥模型）；
//! 重放旧帧无害：stamp 去重 + 全序 LWW 使旧 Delta 不可能覆盖新裁决
//! （防重放 DoS/nonce 属传输层，超出本模块）。
//!
//! # 实现与边界
//!
//! 原语不再手写：SHA-256 / HMAC 走 RustCrypto 的 `sha2` / `hmac`（`hmac` 开
//! `zeroize` feature，MAC 状态在 drop 时清零），常量时间比较走 `subtle`。
//! 公共接口（[`Sha256`]、[`sha256`]、[`hmac_sha256`]、[`hex`]、[`ct_eq`]）保持
//! 不变，FIPS/RFC 官方测试向量继续逐一对拍，替换对调用方零影响。
//!
//! 后量子口径：Grover 把对称密钥的暴力搜索从 2^n 降到 2^(n/2)，所以 PSK 必须
//! ≥ 32 字节（256 位 → 128 位安全余量）；[`check_psk`] 是这条下限的唯一判据。

use hmac::{Hmac, KeyInit, Mac};
use sha2::{Digest, Sha256 as Sha2};
use subtle::ConstantTimeEq;

/// PSK 最短长度：32 字节（256 位）。低于它的密钥在 Grover 模型下不足 128 位。
pub const MIN_PSK_BYTES: usize = 32;

/// SHA-256 增量求值器（薄封装 `sha2::Sha256`，保持原接口）。
pub struct Sha256(Sha2);

impl Default for Sha256 {
    fn default() -> Self {
        Self::new()
    }
}

impl Sha256 {
    pub fn new() -> Self {
        Self(Sha2::new())
    }

    pub fn update(&mut self, data: &[u8]) {
        Digest::update(&mut self.0, data);
    }

    pub fn finish(self) -> [u8; 32] {
        self.0.finalize().into()
    }
}

/// 一次性 SHA-256。
pub fn sha256(data: &[u8]) -> [u8; 32] {
    Sha2::digest(data).into()
}

/// 一次性 HMAC-SHA256（RFC 2104）。密钥任意长度（内部按块长归一化）。
pub fn hmac_sha256(key: &[u8], msg: &[u8]) -> [u8; 32] {
    let mut mac = Hmac::<Sha2>::new_from_slice(key).expect("HMAC 接受任意长度密钥");
    mac.update(msg);
    mac.finalize().into_bytes().into()
}

/// 小写十六进制编码。
pub fn hex(bytes: &[u8]) -> String {
    use std::fmt::Write as _;
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        let _ = write!(s, "{b:02x}");
    }
    s
}

/// 常量时间比较（防时序侧信道）；长度不等直接 false（标签长度本就固定公开）。
pub fn ct_eq(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    a.ct_eq(b).into()
}

/// PSK 长度下限检查：帧认证的唯一入口都先过这一关。
///
/// 返回 `Err` 而不是静默截断/补零——短钥被接受等于悄悄降级安全强度。
pub fn check_psk(key: &[u8]) -> Result<(), String> {
    if key.len() < MIN_PSK_BYTES {
        return Err(format!(
            "PSK 太短：{} 字节 < {MIN_PSK_BYTES}（Grover 下 256 位密钥才留 128 位余量）",
            key.len()
        ));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn assert_sha(msg: &str, expect: &str) {
        assert_eq!(hex(&sha256(msg.as_bytes())), expect, "sha256({msg:?})");
    }

    #[test]
    fn sha256_nist_vectors() {
        // FIPS 180-4 / NIST 标准示例
        assert_sha(
            "",
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
        );
        assert_sha(
            "abc",
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
        );
        // 跨两个分组的输入（覆盖填充路径）
        assert_sha(
            "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
        );
    }

    #[test]
    fn sha256_incremental_equals_oneshot() {
        let data = "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".as_bytes();
        let mut h = Sha256::new();
        for chunk in data.chunks(7) {
            h.update(chunk);
        }
        assert_eq!(h.finish(), sha256(data));
    }

    #[test]
    fn hmac_rfc4231_vectors() {
        // RFC 4231 测试用例 1：key = 0x0b × 20，data = "Hi There"
        let tag = hmac_sha256(&[0x0b; 20], b"Hi There");
        assert_eq!(
            hex(&tag),
            "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
        );
        // RFC 4231 测试用例 2
        let tag = hmac_sha256(b"Jefe", b"what do ya want for nothing?");
        assert_eq!(
            hex(&tag),
            "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
        );
    }

    #[test]
    fn psk_floor_rejects_short_keys() {
        assert!(check_psk(&[0u8; MIN_PSK_BYTES]).is_ok(), "32 字节刚好合格");
        let err = check_psk(&[0u8; MIN_PSK_BYTES - 1]).unwrap_err();
        assert!(err.contains("太短"), "报错要说清原因：{err}");
        assert!(check_psk(b"k").is_err(), "1 字节必须拒绝");
    }

    #[test]
    fn ct_eq_is_length_aware_and_sound() {
        assert!(ct_eq(b"abc", b"abc"));
        assert!(!ct_eq(b"abc", b"abd"));
        assert!(!ct_eq(b"abc", b"ab"), "长度不等必须 false");
    }
}
