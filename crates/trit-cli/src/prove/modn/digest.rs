//! 项表的 SHA-256 摘要：`--cert-digest` 时证书只存摘要，复核重算表再比摘要。
//! 摘要把「逐项比对」换成「整表比对」：丢掉出错的项号，仍保留模数级定位；可验证性也从
//! 「表内容本身」退到「SHA-256 的抗碰撞性」——证书被改一个系数，摘要就对不上。

use serde_json::Value;
use trit_mdd::{ModPoly, Term};

use super::table::terms_table;
use super::terms_json;

const K: [u32; 64] = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

const INIT: [u32; 8] = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
];

/// 规范序列化：先按 `(指数向量, 系数)` 排序，再把每个 `u16` 指数与 `u64` 系数按小端写进去。
/// 生成侧与复核侧走同一份序，保证同一张表得到同一个摘要。
pub(super) fn table(terms: &[(Term, u64)]) -> String {
    let mut sorted = terms.to_vec();
    sorted.sort();
    let mut bytes = Vec::with_capacity(sorted.len() * 16);
    for (term, coeff) in sorted {
        for exp in term {
            bytes.extend_from_slice(&exp.to_le_bytes());
        }
        bytes.extend_from_slice(&coeff.to_le_bytes());
    }
    hex(&sha256(&bytes))
}

/// 证书里 `lhs` 的一项：摘要模式给「项数:sha256」，否则给完整项表。
pub(super) fn lhs_item(poly: &ModPoly, digest_mode: bool) -> Value {
    if !digest_mode {
        return terms_json(poly);
    }
    let terms = terms_table(poly);
    format!("{}:{}", terms.len(), table(&terms)).into()
}

/// 声明表形态：只有摘要模式才写，完整表的证书一个字不加。
pub(super) fn mark(certificate: &mut Value, digest_mode: bool) {
    if digest_mode {
        certificate["tables"] = "sha256".into();
    }
}

fn hex(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len() * 2);
    for &byte in bytes {
        out.push_str(&format!("{byte:02x}"));
    }
    out
}

fn sha256(input: &[u8]) -> [u8; 32] {
    let mut tail = input.to_vec();
    let len = tail.len() as u64;
    tail.push(0x80);
    while tail.len() % 64 != 56 {
        tail.push(0);
    }
    tail.extend_from_slice(&len.wrapping_mul(8).to_be_bytes());
    let mut state = INIT;
    for block in tail.chunks(64) {
        let mut schedule = [0u32; 64];
        for (index, word) in block.chunks(4).enumerate() {
            schedule[index] = u32::from_be_bytes([word[0], word[1], word[2], word[3]]);
        }
        for index in 16..64 {
            let a = schedule[index - 15];
            let b = schedule[index - 2];
            let s0 = a.rotate_right(7) ^ a.rotate_right(18) ^ (a >> 3);
            let s1 = b.rotate_right(17) ^ b.rotate_right(19) ^ (b >> 10);
            schedule[index] = schedule[index - 16]
                .wrapping_add(s0)
                .wrapping_add(schedule[index - 7])
                .wrapping_add(s1);
        }
        let mut work = state;
        for (&round, &word) in K.iter().zip(schedule.iter()) {
            let s1 = work[4].rotate_right(6) ^ work[4].rotate_right(11) ^ work[4].rotate_right(25);
            let choose = (work[4] & work[5]) ^ (!work[4] & work[6]);
            let temp1 = work[7]
                .wrapping_add(s1)
                .wrapping_add(choose)
                .wrapping_add(round)
                .wrapping_add(word);
            let s0 = work[0].rotate_right(2) ^ work[0].rotate_right(13) ^ work[0].rotate_right(22);
            let majority = (work[0] & work[1]) ^ (work[0] & work[2]) ^ (work[1] & work[2]);
            let temp2 = s0.wrapping_add(majority);
            work[7] = work[6];
            work[6] = work[5];
            work[5] = work[4];
            work[4] = work[3].wrapping_add(temp1);
            work[3] = work[2];
            work[2] = work[1];
            work[1] = work[0];
            work[0] = temp1.wrapping_add(temp2);
        }
        for (slot, value) in state.iter_mut().zip(work) {
            *slot = slot.wrapping_add(value);
        }
    }
    let mut out = [0u8; 32];
    for (index, word) in state.iter().enumerate() {
        out[index * 4..index * 4 + 4].copy_from_slice(&word.to_be_bytes());
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use trit_mdd::VAR_COUNT;

    #[test]
    fn known_answer_vectors() {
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
    fn padding_boundaries_differ() {
        let a = hex(&sha256(&[b'a'; 55]));
        let b = hex(&sha256(&[b'a'; 56]));
        let c = hex(&sha256(&[b'a'; 57]));
        assert_ne!(a, b);
        assert_ne!(b, c);
        assert_ne!(a, c);
    }

    #[test]
    fn table_digest_ignores_input_order_but_not_content() {
        let mut x: Term = [0; VAR_COUNT];
        x[0] = 1;
        let mut y: Term = [0; VAR_COUNT];
        y[1] = 1;
        let forward = table(&[(x, 5), (y, 7)]);
        assert_eq!(forward, table(&[(y, 7), (x, 5)]));
        assert_ne!(forward, table(&[(x, 5), (y, 8)]));
        assert_eq!(forward.len(), 64);
    }
}
