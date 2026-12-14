//! 参考向量：全部来自 Python 侧 ground truth（hashlib.scrypt / argon2-cffi / pycryptodome），
//! 不是"自己算一遍再自己验一遍"。

use super::base64;
use super::bcrypt;
use super::blake2b;
use super::scrypt;
use super::*;

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

#[test]
fn bcrypt_vectors() {
    // Python: Crypto.Protocol.KDF.bcrypt(b"", b"0123456789abcdef", 5, 16)
    // 完整串 $2a$05$KBCwKxOzLha2MUDgW0PjXe5A819FM2u.ZNmtjRaeljSIQmQ.kt98C，这里只比后 31 位。
    let salt = *b"0123456789abcdef";
    assert_eq!(
        bcrypt::hash("", &salt, 5),
        "5A819FM2u.ZNmtjRaeljSIQmQ.kt98C"
    );
    // Python: bcrypt(b"U*U", b"C"*16, 5, 16) —— 著名的 $2a$05$CCCC... 向量
    let salt2 = [b'C'; 16];
    assert_eq!(
        bcrypt::hash("U*U", &salt2, 5),
        "7WplE2w9tn60lwLTj96RFpWa7e15RQa"
    );
}

#[test]
fn scrypt_vectors() {
    // RFC 7914 §12：scrypt("", "", N=16, r=1, p=1, 64)
    assert_eq!(
        hex(&scrypt::hash("", b"", 4, 1, 1, 64)),
        "77d6576238657b203b19ca42c18a0497f16b4844e3074ae8dfdffa3fede21442\
         fcd0069ded0948f8326a753a0fc81f17e8d3e0fb2e0d3628cf35e20c38d18906"
    );
    // RFC 7914 §12：scrypt("password", "NaCl", N=1024, r=8, p=16, 64)
    assert_eq!(
        hex(&scrypt::hash("password", b"NaCl", 10, 8, 16, 64)),
        "fdbabe1c9d3472007856e7190d01e9fe7c6ad7cbc8237830e77376634b373162\
         2eaf30d92e22a3886ff109279d9830dac727afb94a83ee6d8360cbdfa2cc0640"
    );
    // hashlib.scrypt(b"pleaseletmein", salt=b"SodiumChloride", n=16384, r=8, p=1)[:32]
    let got = scrypt::hash("pleaseletmein", b"SodiumChloride", 14, 8, 1, 64);
    assert_eq!(
        hex(&got[..32]),
        "7023bdcb3afd7348461c06cd81fd38ebfda8fbba904f8e3ea9b543f6545da1f2"
    );
}

#[test]
fn blake2b_vectors() {
    // RFC 7693 附录 A：BLAKE2b-512("abc")
    assert_eq!(
        hex(&blake2b::hash(b"abc", 64)),
        "ba80a53f981c4d0d6a2797b69f12f6e94c212f14685ac4b74b12bb6fdbffa2d1\
         7d87c5392aab792dc252d5de4533cc9518d38aa8dbf1925ab92386edd4009923"
    );
    // hashlib.blake2b(b"", digest_size=32)
    assert_eq!(
        hex(&blake2b::hash(b"", 32)),
        "0e5751c026e543b2e8ab2eb06099daa1d1e5df47778f7787faab45cdf12fe3a8"
    );
    // hashlib.blake2b(b"x"*200, digest_size=48)：跨块 + 末块
    assert_eq!(
        hex(&blake2b::hash(&[b'x'; 200], 48)),
        "d09af16bfe6782ea2b874e68870643631c859f61f54fb51f15fb1d6f9098fb03\
         d424bb362a34d2db0d600634ead81715"
    );
}

#[test]
fn argon2_vectors() {
    // argon2-cffi：hash_secret_raw(b"password", b"somesalt", t=2, m=65536, p=1, 32)
    for (variant, want) in [
        (
            Variant::Id,
            "09316115d5cf24ed5a15a31a3ba326e5cf32edc24702987c02b6566f61913cf7",
        ),
        (
            Variant::I,
            "c1628832147d9720c5bd1cfd61367078729f6dfb6f8fea9ff98158e0d7816ed0",
        ),
        (
            Variant::D,
            "955e5d5b163a1b60bba35fc36d0496474fba4f6b59ad53628666f07fb2f93eaf",
        ),
    ] {
        let prm = argon2::Params {
            t: 2,
            m_kib: 65536,
            p: 1,
            variant,
        };
        assert_eq!(hex(&argon2::hash(b"password", b"somesalt", &prm, 32)), want);
    }
}

#[test]
fn scheme_parse_fast() {
    let s = Scheme::parse("md5", "900150983CD24FB0D6963F7D28E17F72").expect("应能解析");
    assert!(s.matches("abc"));
    assert!(!s.matches("abd"));
    assert_eq!(s.name(), "md5");
    assert!(!s.is_slow());
    assert_eq!(s.cost_units(), 1);
    assert_eq!(Scheme::parse("md5", "zz"), Err("bad_input"));
    assert_eq!(Scheme::parse("bcrypt", "deadbeef"), Err("unsupported_kdf"));
    assert_eq!(Scheme::parse("nope", "deadbeef"), Err("unknown_algo"));
}

#[test]
fn scheme_parse_phc() {
    let s = Scheme::parse(
        "bcrypt",
        "$2a$05$KBCwKxOzLha2MUDgW0PjXe5A819FM2u.ZNmtjRaeljSIQmQ.kt98C",
    )
    .expect("bcrypt PHC");
    assert!(s.matches(""));
    assert_eq!(s.cost_units(), 32);
    assert_eq!(s.name(), "bcrypt");

    // RFC 7914 §6 的 PHC 例子：password / NaCl / ln=10,r=8,p=16
    let sc = Scheme::parse(
        "scrypt",
        "$scrypt$ln=10,r=8,p=16$TmFDbA$/bq+HJ00cgB4VucZDQHp/nxq18vII3gw53N2Y0s3MWIurzDZLiKjiG/xCSedmDDaxyevuUqD7m2DYMvfoswGQA",
    )
    .expect("scrypt PHC");
    assert!(sc.matches("password"));
    assert!(!sc.matches("passwore"));
    assert_eq!(sc.cost_units(), 1024 * 8 * 16);
    assert!(sc.is_slow());

    let bc = Scheme::parse(
        "scrypt",
        "$2a$05$KBCwKxOzLha2MUDgW0PjXe5A819FM2u.ZNmtjRaeljSIQmQ.kt98C",
    );
    assert_eq!(bc, Err("algo_hash_mismatch"));

    let ar = Scheme::parse(
        "argon2id",
        "$argon2id$v=19$m=65536,t=2,p=1$c29tZXNhbHQ$CTFhFdXPJO1aFaMaO6Mm5c8y7cJHAph8ArZWb2GRPPc",
    )
    .expect("argon2id PHC");
    assert_eq!(ar.name(), "argon2id");
    assert_eq!(ar.cost_units(), 131072);
    assert!(ar.mem_bytes() >= 65536 * 1024);
    assert!(ar.matches("password"));
    assert!(!ar.matches("Password"));
    assert!(ar.params_json().contains("\"m_kib\":65536"));
}

#[test]
fn base64_roundtrip() {
    let raw: Vec<u8> = (0u8..16).collect();
    let enc = base64::bcrypt_encode(&raw);
    assert_eq!(enc.len(), 22);
    assert_eq!(base64::bcrypt_decode(&enc), Some(raw));
    assert_eq!(base64::bcrypt_decode("短"), None);
}

#[test]
fn calibrate_is_positive() {
    let s = Scheme::parse(
        "bcrypt",
        "$2a$05$KBCwKxOzLha2MUDgW0PjXe5A819FM2u.ZNmtjRaeljSIQmQ.kt98C",
    )
    .expect("bcrypt PHC");
    // 标定系数必须为正，否则 ETA 恒为 0ms，闸门等于不存在。
    let calib = Calib::for_schemes(std::iter::once(&s));
    #[rustfmt::skip]
    assert!(calib.ns_per_unit(&s) > 0.0 && calib.est_ms(&s) > 0.0, "bcrypt 系数应大于 0");
}
