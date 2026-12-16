//! argon2 的 PHC 串解析：`v=16`（1.0）与 `v=19`（1.3）两个版本，省略 `v=` 按 1.3 算。
//!
//! 两个版本的差别只有两处：H_0 里的版本字，以及后续 pass 是「覆盖」还是「XOR 旧值」。
//! 版本号不是装饰：同一串按 1.3 算会得到另一份标签，而且不会报错。

use super::{Scheme, Variant, base64};

/// 只认真正写到过磁盘的两个版本号；其它一律 `unsupported_version`，不按 1.3 猜。
fn version(tag: &str) -> Result<u32, &'static str> {
    match tag {
        "v=16" => Ok(0x10),
        "v=19" => Ok(0x13),
        _ => Err("unsupported_version"),
    }
}

/// 解析 `$argon2id$` 之后的部分：`[v=NN$]<params>$<salt>$<tag>`。
pub(crate) fn parse(rest: &str, variant: Variant) -> Result<Scheme, &'static str> {
    let parts: Vec<&str> = rest.split('$').collect();
    let (params, salt_s, tag_s, ver) = match parts.len() {
        3 => (parts[0], parts[1], parts[2], 0x13),
        4 => (parts[1], parts[2], parts[3], version(parts[0])?),
        _ => return Err("bad_input"),
    };
    let (mut m, mut t, mut p) = (None, None, None);
    for kv in params.split(',') {
        let (k, v) = kv.split_once('=').ok_or("bad_input")?;
        let n: u32 = v.parse().map_err(|_| "bad_input")?;
        match k {
            "m" => m = Some(n),
            "t" => t = Some(n),
            "p" => p = Some(n),
            _ => return Err("unsupported_param"),
        }
    }
    let m_kib = m.ok_or("bad_input")?;
    let t = t.ok_or("bad_input")?;
    let p = p.ok_or("bad_input")?;
    if m_kib < 8 * p || t == 0 || p == 0 || p > 64 || m_kib > 8 * 1024 * 1024 {
        return Err("bad_input");
    }
    let salt = base64::phc_decode(salt_s).ok_or("bad_input")?;
    let tag = base64::phc_decode(tag_s).ok_or("bad_input")?;
    if salt.is_empty() || tag.is_empty() || tag.len() > 1024 {
        return Err("bad_input");
    }
    Ok(Scheme::Argon2 {
        variant,
        m_kib,
        t,
        p,
        version: ver,
        salt,
        tag,
    })
}

#[cfg(test)]
mod tests {
    use super::super::{Scheme, Variant, argon2};

    fn hex(b: &[u8]) -> String {
        b.iter().map(|x| format!("{x:02x}")).collect()
    }

    /// 参考值来自 `argon2-cffi` 的 `hash_secret_raw(version=16)`；`p=2,t=3` 那条专门覆盖
    /// 「1.0 在后续 pass 上只覆盖」这条差异——按 1.3 算这条会得到另一份标签。
    #[test]
    fn argon2_v10_vectors() {
        for (variant, ver, t, m, p, want) in [
            (
                Variant::Id,
                0x10,
                2,
                64,
                1,
                "e270c282aaa2fcc62f3d4ad4abc65f554ac5b68e37897616eebcb271ab54ce82",
            ),
            (
                Variant::Id,
                0x10,
                3,
                256,
                2,
                "318358eb20cdc1769b29e6bbaa7c8f00146585a07588e308164c7b477a377f9a",
            ),
            (
                Variant::I,
                0x10,
                2,
                64,
                1,
                "061db5fde247f18043ca28f6af334c14127194d8d9397800f139951faa8c667a",
            ),
            (
                Variant::D,
                0x10,
                2,
                64,
                1,
                "80b10fd42c620bac682749ec9096317a7aa709a8a02af830a13f8d94c4c09dc2",
            ),
        ] {
            let prm = argon2::Params {
                t,
                m_kib: m,
                p,
                variant,
            };
            let got = hex(&argon2::hash(b"password", b"somesalt", &prm, 32, ver));
            assert_eq!(got, want);
        }
    }

    /// 同一组参数换成 1.3 必须算出另一份标签：这条挡住「版本字没进 H_0」那类退化。
    #[test]
    fn argon2_version_changes_tag() {
        let prm = argon2::Params {
            t: 2,
            m_kib: 64,
            p: 1,
            variant: Variant::Id,
        };
        assert_ne!(
            argon2::hash(b"password", b"somesalt", &prm, 32, 0x10),
            argon2::hash(b"password", b"somesalt", &prm, 32, 0x13)
        );
    }

    #[test]
    fn parse_accepts_both_versions() {
        for (hash, ver) in [
            (
                "$argon2id$v=16$m=64,t=2,p=1$c29tZXNhbHQ$4nDCgqqi/MYvPUrUq8ZfVUrFto43iXYW7ryycatUzoI",
                0x10u32,
            ),
            (
                "$argon2id$v=19$m=64,t=2,p=1$c29tZXNhbHQ$FqGkmHNGCd0BRW2kBt6fPZ2pPmyGwwChL8FGUhTOSSI",
                0x13u32,
            ),
            (
                "$argon2id$m=64,t=2,p=1$c29tZXNhbHQ$FqGkmHNGCd0BRW2kBt6fPZ2pPmyGwwChL8FGUhTOSSI",
                0x13,
            ),
        ] {
            let s = Scheme::parse("argon2id", hash).expect("应能解析");
            match &s {
                Scheme::Argon2 { version, .. } => assert_eq!(*version, ver),
                other => panic!("{other:?} 不是 argon2"),
            }
            assert!(s.matches("password"), "{hash} 应命中");
        }
        for bad in [
            "$argon2id$v=17$m=64,t=2,p=1$c29tZXNhbHQ$4nDCgqqi/MYvPUrUq8ZfVUrFto43iXYW7ryycatUzoI",
            "$argon2id$v=16$m=64,t=2$c29tZXNhbHQ$4nDCgqqi/MYvPUrUq8ZfVUrFto43iXYW7ryycatUzoI",
        ] {
            assert!(Scheme::parse("argon2id", bad).is_err(), "{bad} 应被拒");
        }
    }
}
