//! Blowfish 与 Eksblowfish（bcrypt 的 key schedule）。

use super::blowfish_tables::{P, S0, S1, S2, S3};

pub(crate) struct Blowfish {
    p: [u32; 18],
    s: [[u32; 256]; 4],
}

impl Blowfish {
    fn new() -> Self {
        Blowfish {
            p: P,
            s: [S0, S1, S2, S3],
        }
    }

    #[inline]
    fn f(&self, x: u32) -> u32 {
        let a = (x >> 24) as usize;
        let b = ((x >> 16) & 0xff) as usize;
        let c = ((x >> 8) & 0xff) as usize;
        let d = (x & 0xff) as usize;
        (self.s[0][a].wrapping_add(self.s[1][b]) ^ self.s[2][c]).wrapping_add(self.s[3][d])
    }

    /// 16 轮 Feistel；`l`/`r` 就地更新。
    fn encipher(&self, l: &mut u32, r: &mut u32) {
        let mut xl = *l;
        let mut xr = *r;
        for i in 0..16 {
            xl ^= self.p[i];
            xr ^= self.f(xl);
            std::mem::swap(&mut xl, &mut xr);
        }
        std::mem::swap(&mut xl, &mut xr);
        xr ^= self.p[16];
        xl ^= self.p[17];
        *l = xl;
        *r = xr;
    }

    /// 三轮「P ^= key；再用自身加密填 P/S」——bcrypt 的 `expand0state`。
    fn expand0state(&mut self, key: &[u8]) {
        let mut j = 0usize;
        for slot in self.p.iter_mut() {
            *slot ^= stream_word(key, &mut j);
        }
        let mut l = 0u32;
        let mut r = 0u32;
        let mut i = 0;
        while i < 18 {
            self.encipher(&mut l, &mut r);
            self.p[i] = l;
            self.p[i + 1] = r;
            i += 2;
        }
        for k in 0..4 {
            let mut i = 0;
            while i < 256 {
                self.encipher(&mut l, &mut r);
                self.s[k][i] = l;
                self.s[k][i + 1] = r;
                i += 2;
            }
        }
    }

    /// 带盐的 key schedule —— bcrypt 的 `expandstate`：每对 P/S 先与盐字节异或再加密。
    fn expandstate(&mut self, data: &[u8], key: &[u8]) {
        let mut j = 0usize;
        for slot in self.p.iter_mut() {
            *slot ^= stream_word(key, &mut j);
        }
        let mut j = 0usize;
        let mut l = 0u32;
        let mut r = 0u32;
        let mut i = 0;
        while i < 18 {
            l ^= stream_word(data, &mut j);
            r ^= stream_word(data, &mut j);
            self.encipher(&mut l, &mut r);
            self.p[i] = l;
            self.p[i + 1] = r;
            i += 2;
        }
        for k in 0..4 {
            let mut i = 0;
            while i < 256 {
                l ^= stream_word(data, &mut j);
                r ^= stream_word(data, &mut j);
                self.encipher(&mut l, &mut r);
                self.s[k][i] = l;
                self.s[k][i + 1] = r;
                i += 2;
            }
        }
    }
}

/// 从 `bytes` 里循环取 4 字节拼成一个大端 u32；`pos` 跨调用延续。
fn stream_word(bytes: &[u8], pos: &mut usize) -> u32 {
    if bytes.is_empty() {
        return 0;
    }
    let mut w = 0u32;
    for _ in 0..4 {
        w = (w << 8) | bytes[*pos % bytes.len()] as u32;
        *pos += 1;
    }
    w
}

/// bcrypt 主函数：`key` 为口令（含结尾 NUL），`salt` 16 字节，`cost` 为 log2 轮数。
/// 返回 24 字节密文里取前 23 字节（bcrypt 的规范截断）。
pub(crate) fn bcrypt_raw(key: &[u8], salt: &[u8; 16], cost: u32) -> [u8; 23] {
    let mut bf = Blowfish::new();
    bf.expandstate(salt, key);
    let rounds: u64 = 1u64 << cost;
    for _ in 0..rounds {
        bf.expand0state(key);
        bf.expand0state(salt);
    }

    let magic = b"OrpheanBeholderScryDoubt";
    let mut ctext = [0u32; 6];
    for (i, w) in ctext.iter_mut().enumerate() {
        let b = &magic[i * 4..i * 4 + 4];
        *w = u32::from_be_bytes([b[0], b[1], b[2], b[3]]);
    }
    for _ in 0..64 {
        let mut i = 0;
        while i < 6 {
            let (l, r) = ctext.split_at_mut(i + 1);
            bf.encipher(&mut l[i], &mut r[0]);
            i += 2;
        }
    }

    let mut out = [0u8; 23];
    let mut flat = [0u8; 24];
    for (i, w) in ctext.iter().enumerate() {
        flat[i * 4..i * 4 + 4].copy_from_slice(&w.to_be_bytes());
    }
    out.copy_from_slice(&flat[..23]);
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 经典 Blowfish 向量表第一行：key 为 8 个零字节、明文全零。
    #[test]
    fn plain_blowfish_vector() {
        let mut bf = Blowfish::new();
        bf.expand0state(&[0u8; 8]);
        let mut l = 0u32;
        let mut r = 0u32;
        bf.encipher(&mut l, &mut r);
        assert_eq!((l, r), (0x4ef9_9745, 0x6198_dd78));
    }
}
