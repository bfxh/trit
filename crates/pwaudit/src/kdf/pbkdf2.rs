//! PBKDF2-HMAC（RFC 8018 §5.2）的 passlib 串：`$pbkdf2-sha256$<rounds>$<盐>$<标签>`。
//!
//! 三种 ident：`$pbkdf2$`（HMAC-SHA1）、`$pbkdf2-sha256$`、`$pbkdf2-sha512$`。
//! 盐与标签是 passlib 的 "adapted base64"（标准字母表，`+` 写成 `.`，无填充）；
//! 参考向量由 passlib 生成、再用 `hashlib.pbkdf2_hmac` 逐字节复核（见文末单测）。

use pwaudit::target::{sha1, sha256, sha512};

use super::Scheme;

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

#[cfg(test)]
mod tests {
    use super::super::Scheme;
    use super::Prf;

    /// 六条向量：passlib 生成，`hashlib.pbkdf2_hmac` 逐字节复核过（两条带 `.` 的 ab64）。
    #[test]
    fn pbkdf2_vectors() {
        for (hash, pw, want) in [
            (
                "$pbkdf2$1000$c29tZXNhbHQ$nhpKdz3UCE/OUeC0aLwb8Rne5X8",
                "password",
                Prf::Sha1,
            ),
            (
                "$pbkdf2-sha256$1000$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY",
                "password",
                Prf::Sha256,
            ),
            (
                "$pbkdf2-sha512$1000$c29tZXNhbHQ$pArTsT8AahzxmI5OZcxKNw2o4l9qiKwc5zbWR8bo8900Q7MYRcodIEijxiztL4hDlWTfVLTSRiLheMi39WU5Yw",
                "password",
                Prf::Sha512,
            ),
            (
                "$pbkdf2-sha256$2500$..8Bc2FsdA$yzoEFvpDnSaztoTQcLVPMZdTPYwoJeymqwQFC0/6PGM",
                "zebra-42",
                Prf::Sha256,
            ),
            (
                "$pbkdf2-sha512$1200$////ACst$C7/Z2RNWAqNncDSBOKLaVv1xAVCA8ti.eRPcbN7Z4xWXjPwRyHdAU6pj.abVJpH36eP84Oer5awiU6sepz3iAw",
                "pass word!",
                Prf::Sha512,
            ),
            (
                "$pbkdf2$1500$////$jxJ74DbXeIJ.vXHE65gGIYNcqzg",
                "1337",
                Prf::Sha1,
            ),
        ] {
            let s = Scheme::parse("pbkdf2", hash).expect("应能解析 passlib pbkdf2 串");
            assert!(s.matches(pw), "{hash} 应命中");
            assert!(!s.matches(&format!("{pw} ")), "{hash} 不应命中错误口令");
            assert!(s.is_slow());
            match &s {
                Scheme::Pbkdf2 { prf, .. } => {
                    assert_eq!(*prf, want);
                    assert_eq!(s.name(), want.name());
                }
                other => panic!("{other:?} 不是 pbkdf2"),
            }
        }
    }

    #[test]
    fn pbkdf2_cost_units() {
        let s = Scheme::parse(
            "pbkdf2-sha256",
            "$pbkdf2-sha256$1000$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY",
        )
        .expect("应能解析");
        assert_eq!(s.cost_units(), 1000);
        assert!(s.params_json().contains("\"family\":\"pbkdf2-sha256\""));
        assert!(s.params_json().contains("\"rounds\":1000"));
        assert_eq!(s.name(), "pbkdf2-sha256");
        // 族列写错是清单错误，不是别族。
        assert_eq!(
            Scheme::parse(
                "bcrypt",
                "$pbkdf2-sha256$1000$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY"
            ),
            Err("algo_hash_mismatch")
        );
    }

    #[test]
    fn pbkdf2_rejects_bad_shape() {
        for bad in [
            "$pbkdf2-sha256$1000$c29tZXNhbHQ", // 缺标签
            "$pbkdf2-sha256$0$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY", // 轮数 0
            "$pbkdf2-sha256$x$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY", // 轮数非数
            "$pbkdf2-sha256$1000$$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY", // 盐为空
            "$pbkdf2-sha256$1000$c29tZXNhbHQ$", // 标签为空
            "$pbkdf2-sha256$1000$c29t!XNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY", // 表外字符
        ] {
            assert!(Scheme::parse("pbkdf2", bad).is_err(), "{bad} 应被拒");
        }
        assert_eq!(
            Scheme::parse("pbkdf2", "$pbkdf2-md5$1000$c29tZXNhbHQ$aaaaaaaa"),
            Err("unsupported_kdf")
        );
    }
}
