//! PSK 轮换：密钥环 + 带 key id 的签名帧。
//!
//! 单钥换钥会让旧帧集体验不过——帧里没说自己用的是哪把钥。这里在签名帧里加一行
//! `KEYID\t<16 位 hex>`（覆盖在 HMAC 里），验证按 id 选钥；无 id 的老帧仍按
//! “主钥 → 退役钥”顺序试。id = `SHA-256("trit-immune/psk-id/v1" ‖ key)` 前 8 字节，公开不可逆。
//! 环里放几把钥是运维决定，本模块只保证“选得对、验得严”。

use super::{parse_frame, LogFrame};
use crate::auth::{self, ct_eq, hex, hmac_sha256};

/// 密钥指纹：8 字节公开标识，用来在帧里点名密钥。
pub fn key_id(key: &[u8]) -> [u8; 8] {
    let mut h = auth::Sha256::new();
    h.update(b"trit-immune/psk-id/v1");
    h.update(key);
    let full = h.finish();
    let mut out = [0u8; 8];
    out.copy_from_slice(&full[..8]);
    out
}

/// 指纹的十六进制形式（帧里 `KEYID` 行的取值）。
pub fn key_id_hex(key: &[u8]) -> String {
    hex(&key_id(key))
}

/// 一把主钥 + 若干退役钥：签名只用主钥，验证按 id 或按顺序试。
/// 退役钥只验不签，换钥须三段走 `new(旧).retire(新)` → `new(新).retire(旧)` → `new(新)`，
/// 两端同时直切会互拒；第 2 段就是混合态，一方已切也能收敛（见 `tests/rotation_tcp.rs`）。
#[derive(Debug, Clone)]
pub struct KeyRing {
    primary: Vec<u8>,
    retired: Vec<Vec<u8>>,
}

impl KeyRing {
    /// 建环：主钥必须过 ≥32 字节下限。
    pub fn new(primary: Vec<u8>) -> Result<Self, String> {
        auth::check_psk(&primary)?;
        Ok(Self {
            primary,
            retired: Vec::new(),
        })
    }

    /// 把旧钥放进退役位（轮换期用它继续验旧帧）。
    pub fn retire(mut self, key: Vec<u8>) -> Result<Self, String> {
        auth::check_psk(&key)?;
        self.retired.push(key);
        Ok(self)
    }

    pub fn primary(&self) -> &[u8] {
        &self.primary
    }

    /// 主钥指纹，运维拿它核对对端配置。
    pub fn primary_id(&self) -> String {
        key_id_hex(&self.primary)
    }

    fn keys(&self) -> impl Iterator<Item = &[u8]> {
        std::iter::once(self.primary.as_slice()).chain(self.retired.iter().map(Vec::as_slice))
    }

    /// 签名：WRITER 行后插 `KEYID`，再插 `AUTH`；HMAC 覆盖含 KEYID 的全部非 AUTH 行。
    pub fn sign_frame(&self, unsigned: &str) -> Result<String, String> {
        if unsigned
            .lines()
            .any(|l| l.starts_with("AUTH\t") || l.starts_with("KEYID\t"))
        {
            return Err("帧已含 AUTH/KEYID 行".into());
        }
        let body = super::normalize_frame(unsigned);
        parse_frame(&body)?;
        let mut with_id = String::new();
        for (i, line) in body.lines().enumerate() {
            with_id.push_str(line);
            with_id.push('\n');
            if i == 1 {
                with_id.push_str(&format!("KEYID\t{}\n", self.primary_id()));
            }
        }
        let tag = hex(&hmac_sha256(&self.primary, with_id.as_bytes()));
        let mut out = String::new();
        for (i, line) in with_id.lines().enumerate() {
            out.push_str(line);
            out.push('\n');
            if i == 2 {
                out.push_str(&format!("AUTH\t{tag}\n"));
            }
        }
        Ok(out)
    }

    /// 验证：有 KEYID 就只认那一把（找不到直接拒），没有就按环内顺序全试一遍。
    pub fn verify_frame(&self, signed: &str) -> Result<LogFrame, String> {
        let lines: Vec<&str> = signed.lines().collect();
        if lines.len() < 3 {
            return Err("帧不完整（头 + WRITER + AUTH 至少三行）".into());
        }
        let keyid = lines.get(2).and_then(|l| l.strip_prefix("KEYID\t"));
        let tag_index = if keyid.is_some() { 3 } else { 2 };
        let tag = lines
            .get(tag_index)
            .and_then(|l| l.strip_prefix("AUTH\t"))
            .ok_or("帧缺少 AUTH 行（要求认证）")?;
        let mut body = String::new();
        for (i, line) in lines.iter().enumerate() {
            if i == tag_index {
                continue;
            }
            body.push_str(line);
            body.push('\n');
        }
        let candidates: Vec<&[u8]> = match keyid {
            Some(want) => {
                let hit = self
                    .keys()
                    .find(|k| ct_eq(key_id_hex(k).as_bytes(), want.as_bytes()));
                match hit {
                    Some(k) => vec![k],
                    None => return Err(format!("密钥 id 不在环上：{want}")),
                }
            }
            None => self.keys().collect(),
        };
        let mut matched = false;
        for key in candidates {
            let expect = hex(&hmac_sha256(key, body.as_bytes()));
            matched |= ct_eq(expect.as_bytes(), tag.as_bytes());
        }
        if !matched {
            return Err("HMAC 校验失败".into());
        }
        let mut reduced = String::new();
        for line in body.lines() {
            if line.starts_with("KEYID\t") {
                continue;
            }
            reduced.push_str(line);
            reduced.push('\n');
        }
        parse_frame(&reduced)
    }
}
