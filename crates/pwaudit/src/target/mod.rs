//! 哈希核：零依赖实现，向量自校验（RFC 1321 / FIPS 180-4 / RFC 2202）。

/// 支持的算法。M0 不含 bcrypt / scrypt / argon2（见设计文档 §1）。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Algo {
    Md5,
    Sha1,
    Sha256,
    Sha512,
    Ntlm,
}

impl Algo {
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "md5" => Some(Algo::Md5),
            "sha1" => Some(Algo::Sha1),
            "sha256" => Some(Algo::Sha256),
            "sha512" => Some(Algo::Sha512),
            "ntlm" => Some(Algo::Ntlm),
            _ => None,
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Algo::Md5 => "md5",
            Algo::Sha1 => "sha1",
            Algo::Sha256 => "sha256",
            Algo::Sha512 => "sha512",
            Algo::Ntlm => "ntlm",
        }
    }

    pub fn hex_len(self) -> usize {
        match self {
            Algo::Md5 | Algo::Ntlm => 32,
            Algo::Sha1 => 40,
            Algo::Sha256 => 64,
            Algo::Sha512 => 128,
        }
    }

    /// 把一个候选口令算成十六进制摘要。
    pub fn digest(self, pw: &str) -> String {
        match self {
            Algo::Md5 => hex(&md5(pw.as_bytes())),
            Algo::Sha1 => hex(&sha1(pw.as_bytes())),
            Algo::Sha256 => hex(&sha256(pw.as_bytes())),
            Algo::Sha512 => hex(&sha512(pw.as_bytes())),
            Algo::Ntlm => hex(&md4(&utf16le(pw))),
        }
    }
}

const HEX: &[u8; 16] = b"0123456789abcdef";

pub fn hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for &b in bytes {
        s.push(HEX[(b >> 4) as usize] as char);
        s.push(HEX[(b & 0x0f) as usize] as char);
    }
    s
}

pub fn utf16le(s: &str) -> Vec<u8> {
    let mut v = Vec::with_capacity(s.len() * 2);
    for u in s.encode_utf16() {
        v.extend_from_slice(&u.to_le_bytes());
    }
    v
}

// ---------------------------------------------------------------- MD5

mod hash;
pub use self::hash::{md4, md5, sha1, sha256, sha512};

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn md5_vectors() {
        assert_eq!(hex(&md5(b"")), "d41d8cd98f00b204e9800998ecf8427e");
        assert_eq!(hex(&md5(b"abc")), "900150983cd24fb0d6963f7d28e17f72");
    }

    #[test]
    fn md4_vectors() {
        assert_eq!(hex(&md4(b"")), "31d6cfe0d16ae931b73c59d7e0c089c0");
        assert_eq!(hex(&md4(b"abc")), "a448017aaf21d8525fc10ae87aa6729d");
    }

    #[test]
    fn ntlm_vector() {
        assert_eq!(
            hex(&md4(&utf16le("password"))),
            "8846f7eaee8fb117ad06bdd830b7586c"
        );
        assert_eq!(
            Algo::Ntlm.digest("password"),
            "8846f7eaee8fb117ad06bdd830b7586c"
        );
    }

    #[test]
    fn sha1_vectors() {
        assert_eq!(hex(&sha1(b"")), "da39a3ee5e6b4b0d3255bfef95601890afd80709");
        assert_eq!(
            hex(&sha1(b"abc")),
            "a9993e364706816aba3e25717850c26c9cd0d89d"
        );
    }

    #[test]
    fn sha256_vectors() {
        assert_eq!(
            hex(&sha256(b"")),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        );
        assert_eq!(
            hex(&sha256(b"abc")),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }

    #[test]
    fn sha512_vectors() {
        assert_eq!(
            hex(&sha512(b"abc")),
            "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f"
        );
    }

    #[test]
    fn algo_parse_and_len() {
        assert_eq!(Algo::parse("SHA256"), Some(Algo::Sha256));
        assert_eq!(Algo::parse("bcrypt"), None);
        assert_eq!(Algo::Sha512.hex_len(), 128);
    }
}
