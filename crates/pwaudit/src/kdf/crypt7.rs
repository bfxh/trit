//! crypt(3) 的 `$7$` 格式（scrypt）：参数与标签是 6 bit **小端**打包，盐是明文字节——三处都跟 PHC 不一样。
//!
//! 布局 `$7$<11 字符参数><盐>$<43 字符标签>`，参数段 = 1 字符 `logN` + 5 字符 `r` + 5 字符 `p`。
//! 位序与「盐不编码」都是按 libxcrypt 的实测输出反推、再用 `hashlib.scrypt` 逐字节复核的
//! （见本文件末尾向量）：盐若按 base64 解，第一组向量就永远对不上。

use super::Scheme;

const ALPHABET: &[u8; 64] = b"./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";

fn val(c: u8) -> Option<u32> {
    ALPHABET.iter().position(|&x| x == c).map(|i| i as u32)
}

/// 6 bit 小端解码：每字符低位先入，末尾不足一字节的残位丢弃。
fn decode_le(s: &str) -> Option<Vec<u8>> {
    let (mut acc, mut bits) = (0u64, 0u32);
    let mut out = Vec::with_capacity(s.len() * 3 / 4 + 1);
    for c in s.bytes() {
        acc |= u64::from(val(c)?) << bits;
        bits += 6;
        while bits >= 8 {
            out.push((acc & 0xff) as u8);
            acc >>= 8;
            bits -= 8;
        }
    }
    Some(out)
}

/// 5 字符以内的定长数字字段，同样是低位先入。
fn num(chunk: &[u8]) -> Option<u32> {
    if chunk.is_empty() || chunk.len() > 5 {
        return None;
    }
    let mut acc = 0u32;
    for (i, &c) in chunk.iter().enumerate() {
        acc |= val(c)? << (6 * i as u32);
    }
    Some(acc)
}

/// 解析 `$7$` 之后的 `<11 字符参数><盐>$<标签>`——参数与盐在同一字段里，中间没有分隔符。
pub(crate) fn parse(rest: &str) -> Result<Scheme, &'static str> {
    let parts: Vec<&str> = rest.split('$').collect();
    if parts.len() != 2 {
        return Err("bad_input");
    }
    let head = parts[0].as_bytes();
    if head.len() <= 11 {
        return Err("bad_input");
    }
    let log_n = num(&head[..1]).ok_or("bad_input")?;
    let r = num(&head[1..6]).ok_or("bad_input")?;
    let p = num(&head[6..11]).ok_or("bad_input")?;
    if !(1..=30).contains(&log_n) || r == 0 || p == 0 || r > 64 || p > 64 {
        return Err("bad_input");
    }
    // 盐是明文字节，不是 base64：`crypt(3)` 原样把它当盐喂给 KDF。
    let salt_s = &parts[0][11..];
    if salt_s.is_empty() || salt_s.len() > 128 || salt_s.bytes().any(|c| val(c).is_none()) {
        return Err("bad_input");
    }
    let salt = salt_s.as_bytes().to_vec();
    let tag = decode_le(parts[1]).ok_or("bad_input")?;
    // `$7$` 的标签固定 32 字节（crypt.5 只允许 43 字符），别的长度不是这一族。
    if tag.len() != 32 {
        return Err("bad_input");
    }
    Ok(Scheme::Scrypt {
        log_n: log_n as u8,
        r,
        p,
        salt,
        tag,
    })
}

#[cfg(test)]
mod tests {
    use super::super::Scheme;

    /// 四条向量都由本机 libcrypt 的 `crypt(3)` 生成，再用 `hashlib.scrypt` 逐字节复核过。
    #[test]
    fn crypt7_vectors() {
        for (hash, pw, want) in [
            (
                "$7$C6..../....SodiumChloride$6OIeehEnzbyu949sLkdyNyp6EorTTZ52ToM3ucR5RK7",
                "password",
                (14u8, 8u32, 1u32),
            ),
            (
                "$7$82....0....abcdefgh$3Mgds0Us/SiH31v7LG2/rZJEiYmoHsT7IkRybiLxWD6",
                "password",
                (10, 4, 2),
            ),
            (
                "$7$A6..../....saltsalt$QcoLVJSzJJA35.oEK3LhYDr1nyXCKZ98kSoDgX85oFC",
                "password",
                (12, 8, 1),
            ),
            (
                "$7$66..../....Q.2/abcd$JXQ.DONITVH4NtoH066pDYLCN2XqIYdB6Eso88ZNy.B",
                "zebra-42",
                (8, 8, 1),
            ),
        ] {
            let s = Scheme::parse("scrypt", hash).expect("应能解析 $7$");
            assert!(s.matches(pw), "{hash} 应命中");
            assert!(!s.matches(&format!("{pw} ")), "{hash} 不应命中错误口令");
            assert_eq!(s.name(), "scrypt");
            assert!(s.is_slow());
            match &s {
                Scheme::Scrypt { log_n, r, p, .. } => assert_eq!((*log_n, *r, *p), want),
                other => panic!("{other:?} 不是 scrypt"),
            }
        }
    }

    #[test]
    fn crypt7_rejects_bad_shape() {
        for bad in [
            "$7$C6..../....SodiumChloride",                               // 缺标签
            "$7$C6..../....$6OIeehEnzbyu949sLkdyNyp6EorTTZ52ToM3ucR5RK7", // 盐为空
            "$7$C6..../....SodiumChloride$short",                         // 标签长度不是 32
            "$7$C6..../....SodiumChloride$6OIeehEnzbyu949sLkdyNyp6EorTTZ52ToM3ucR5RK!", // 字符在表外
            "$7$C6.../....SodiumChloride$6OIeehEnzbyu949sLkdyNyp6EorTTZ52ToM3ucR5RK7", // 参数段 10 字符
        ] {
            assert!(Scheme::parse("scrypt", bad).is_err(), "{bad} 应被拒");
        }
        // 族名不匹配也要拒：`$7$` 是 scrypt 族，标成 bcrypt 是清单写错。
        assert_eq!(
            Scheme::parse(
                "bcrypt",
                "$7$C6..../....SodiumChloride$6OIeehEnzbyu949sLkdyNyp6EorTTZ52ToM3ucR5RK7"
            ),
            Err("algo_hash_mismatch")
        );
    }
}
