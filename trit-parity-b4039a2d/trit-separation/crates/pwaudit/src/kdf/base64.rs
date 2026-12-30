//! 两套 base64：bcrypt 的 `.` 开头字母表，与 PHC 用的标准字母表（无填充）。

const BCRYPT: &[u8; 64] = b"./ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
const PHC: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

fn index_of(table: &[u8; 64], c: u8) -> Option<u8> {
    table.iter().position(|&x| x == c).map(|i| i as u8)
}

fn decode_with(table: &[u8; 64], s: &str) -> Option<Vec<u8>> {
    let mut out = Vec::with_capacity(s.len() * 3 / 4);
    let mut acc: u32 = 0;
    let mut bits = 0u32;
    for b in s.bytes() {
        let v = index_of(table, b)?;
        acc = (acc << 6) | v as u32;
        bits += 6;
        if bits >= 8 {
            bits -= 8;
            out.push((acc >> bits) as u8);
        }
    }
    Some(out)
}

fn encode_with(table: &[u8; 64], data: &[u8]) -> String {
    let mut s = String::with_capacity(data.len().div_ceil(3) * 4);
    let mut acc: u32 = 0;
    let mut bits = 0u32;
    for &b in data {
        acc = (acc << 8) | b as u32;
        bits += 8;
        while bits >= 6 {
            bits -= 6;
            s.push(table[((acc >> bits) & 0x3f) as usize] as char);
        }
    }
    if bits > 0 {
        s.push(table[((acc << (6 - bits)) & 0x3f) as usize] as char);
    }
    s
}

/// bcrypt 变体：字母表以 `.` 开头，无填充；22 字符解出 16 字节。
pub(crate) fn bcrypt_decode(s: &str) -> Option<Vec<u8>> {
    if s.len() != 22 {
        return None;
    }
    decode_with(BCRYPT, s)
}

pub(crate) fn bcrypt_encode(data: &[u8]) -> String {
    encode_with(BCRYPT, data)
}

/// PHC 变体：标准字母表，无填充。
pub(crate) fn phc_decode(s: &str) -> Option<Vec<u8>> {
    decode_with(PHC, s)
}
