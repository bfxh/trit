//! `pbkdf2.rs` 的单测（从 pbkdf2.rs 拆出：原文件已到行数预算）。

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

/// Django 向量：passlib 的 `django_pbkdf2_sha1` / `django_pbkdf2_sha256` 生成，
/// `hashlib.pbkdf2_hmac` 复核；盐是 UTF-8 原文，标签是带 `=` 填充的标准 base64。
#[test]
fn pbkdf2_django_vectors() {
    for (hash, pw, algo, want) in [
        (
            "pbkdf2_sha256$1000$somesalt$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4+ccfhepGWAY=",
            "password",
            "pbkdf2_sha256",
            Prf::Sha256,
        ),
        (
            "pbkdf2_sha256$1000$Ab3dEf9hIj$QShbgxYsZnXjhksZAoqLLITiSuav2roa6VxUQdnS0C4=",
            "pass word!",
            "pbkdf2_sha256",
            Prf::Sha256,
        ),
        (
            "pbkdf2_sha1$1000$somesalt$nhpKdz3UCE/OUeC0aLwb8Rne5X8=",
            "password",
            "pbkdf2_sha1",
            Prf::Sha1,
        ),
        (
            "pbkdf2_sha1$1000$Ab3dEf9hIj$TMeE1CwCcKtgd4tUSvjwepLAgJo=",
            "pass word!",
            "pbkdf2_sha1",
            Prf::Sha1,
        ),
    ] {
        let s = Scheme::parse(algo, hash).expect("应能解析 Django pbkdf2 串");
        assert!(s.matches(pw), "{hash} 应命中");
        assert!(!s.matches(&format!("{pw} ")), "{hash} 不应命中错误口令");
        match &s {
            Scheme::Pbkdf2 { prf, rounds, .. } => {
                assert_eq!(*prf, want);
                assert_eq!(*rounds, 1000);
            }
            other => panic!("{other:?} 不是 pbkdf2"),
        }
        assert_eq!(s.name(), want.name());
    }
    let h = "pbkdf2_sha256$1000$somesalt$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4+ccfhepGWAY=";
    assert!(Scheme::parse("pbkdf2", h).is_ok(), "族列写 pbkdf2 也认");
    assert_eq!(Scheme::parse("bcrypt", h), Err("algo_hash_mismatch"));
    assert_eq!(
        Scheme::parse("pbkdf2_sha256", "pbkdf2_sha256$0$x$y"),
        Err("bad_input")
    );
}

/// LDAP 向量：passlib 的 `ldap_pbkdf2_sha1` / `_sha256` / `_sha512` 生成；
/// `{PBKDF2}` 是 passlib 对 SHA-1 的 ident，`{PBKDF2-SHA1}` 也认。
#[test]
fn pbkdf2_ldap_vectors() {
    for (hash, pw, algo, want) in [
        (
            "{PBKDF2}1000$c29tZXNhbHQ$nhpKdz3UCE/OUeC0aLwb8Rne5X8",
            "password",
            "{PBKDF2}",
            Prf::Sha1,
        ),
        (
            "{PBKDF2-SHA1}1000$c29tZXNhbHQ$nhpKdz3UCE/OUeC0aLwb8Rne5X8",
            "password",
            "{PBKDF2-SHA1}",
            Prf::Sha1,
        ),
        (
            "{PBKDF2-SHA256}1000$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY",
            "password",
            "{PBKDF2-SHA256}",
            Prf::Sha256,
        ),
        (
            "{PBKDF2-SHA512}1000$c29tZXNhbHQ$pArTsT8AahzxmI5OZcxKNw2o4l9qiKwc5zbWR8bo8900Q7MYRcodIEijxiztL4hDlWTfVLTSRiLheMi39WU5Yw",
            "password",
            "{PBKDF2-SHA512}",
            Prf::Sha512,
        ),
    ] {
        let s = Scheme::parse(algo, hash).expect("应能解析 LDAP pbkdf2 串");
        assert!(s.matches(pw), "{hash} 应命中");
        assert!(!s.matches(&format!("{pw} ")), "{hash} 不应命中错误口令");
        match &s {
            Scheme::Pbkdf2 { prf, rounds, .. } => {
                assert_eq!(*prf, want);
                assert_eq!(*rounds, 1000);
            }
            other => panic!("{other:?} 不是 pbkdf2"),
        }
        assert_eq!(s.name(), want.name());
    }
    let h = "{PBKDF2-SHA256}1000$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY";
    assert!(Scheme::parse("pbkdf2", h).is_ok(), "族列写 pbkdf2 也认");
    assert!(Scheme::parse("pbkdf2-sha256", h).is_ok(), "短横线族名也认");
    assert_eq!(Scheme::parse("bcrypt", h), Err("algo_hash_mismatch"));
    assert_eq!(
        Scheme::parse("pbkdf2", "{PBKDF2-MD5}1000$c29tZXNhbHQ$AAAAAAAA"),
        Err("unsupported_kdf")
    );
    assert_eq!(
        Scheme::parse("pbkdf2", "{PBKDF2-SHA256}0$c29tZXNhbHQ$AAAAAAAA"),
        Err("bad_input")
    );
}
