//! Argon2（RFC 9106）：d / i / id 三变体共用同一填充核，差异只在索引从哪取随机数。

use super::blake2b;

pub(crate) const VERSION: u32 = 0x13;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Variant {
    D = 0,
    I = 1,
    Id = 2,
}

impl Variant {
    pub fn name(self) -> &'static str {
        match self {
            Variant::D => "argon2d",
            Variant::I => "argon2i",
            Variant::Id => "argon2id",
        }
    }
}

#[derive(Clone, Copy)]
struct Block([u64; 128]);

impl Block {
    fn zero() -> Self {
        Block([0u64; 128])
    }
    fn from_bytes(b: &[u8]) -> Self {
        let mut w = [0u64; 128];
        for (i, x) in w.iter_mut().enumerate() {
            *x = u64::from_le_bytes(b[i * 8..i * 8 + 8].try_into().unwrap_or([0; 8]));
        }
        Block(w)
    }
    fn to_bytes(self) -> Vec<u8> {
        let mut out = Vec::with_capacity(1024);
        for w in self.0 {
            out.extend_from_slice(&w.to_le_bytes());
        }
        out
    }
    fn xor_with(&mut self, other: &Block) {
        for i in 0..128 {
            self.0[i] ^= other.0[i];
        }
    }
}

#[inline]
fn f(a: u64, b: u64) -> u64 {
    // BlaMka：a + b + 2 * low32(a) * low32(b)
    a.wrapping_add(b)
        .wrapping_add(2u64.wrapping_mul((a & 0xffff_ffff).wrapping_mul(b & 0xffff_ffff)))
}

#[inline]
fn gb(v: &mut [u64], a: usize, b: usize, c: usize, d: usize) {
    v[a] = f(v[a], v[b]);
    v[d] = (v[d] ^ v[a]).rotate_right(32);
    v[c] = f(v[c], v[d]);
    v[b] = (v[b] ^ v[c]).rotate_right(24);
    v[a] = f(v[a], v[b]);
    v[d] = (v[d] ^ v[a]).rotate_right(16);
    v[c] = f(v[c], v[d]);
    v[b] = (v[b] ^ v[c]).rotate_right(63);
}

/// 对 16 个字做一轮 BLAKE2b 式的 P 置换（两轮 G）。
fn permute(v: &mut [u64]) {
    gb(v, 0, 4, 8, 12);
    gb(v, 1, 5, 9, 13);
    gb(v, 2, 6, 10, 14);
    gb(v, 3, 7, 11, 15);
    gb(v, 0, 5, 10, 15);
    gb(v, 1, 6, 11, 12);
    gb(v, 2, 7, 8, 13);
    gb(v, 3, 4, 9, 14);
}

/// 压缩函数 G(X, Y)：R = X ^ Y；先按行、再按列做 P；结果与 R 异或。
fn compress(x: &Block, y: &Block) -> Block {
    let mut r = Block::zero();
    for i in 0..128 {
        r.0[i] = x.0[i] ^ y.0[i];
    }
    let mut q = r;
    for i in 0..8 {
        permute(&mut q.0[i * 16..i * 16 + 16]);
    }
    let mut col = [0u64; 16];
    for i in 0..8 {
        for j in 0..8 {
            col[j * 2] = q.0[i * 2 + j * 16];
            col[j * 2 + 1] = q.0[i * 2 + 1 + j * 16];
        }
        permute(&mut col);
        for j in 0..8 {
            q.0[i * 2 + j * 16] = col[j * 2];
            q.0[i * 2 + 1 + j * 16] = col[j * 2 + 1];
        }
    }
    for i in 0..128 {
        q.0[i] ^= r.0[i];
    }
    q
}

/// H'(X)：≤64 字节直接哈希，否则按 32 字节切片拼接到 T。
fn h_prime(input: &[u8], outlen: usize) -> Vec<u8> {
    let mut pre = (outlen as u32).to_le_bytes().to_vec();
    pre.extend_from_slice(input);
    if outlen <= 64 {
        return blake2b::hash(&pre, outlen);
    }
    let r = outlen.div_ceil(32) - 2;
    let mut out = Vec::with_capacity(outlen);
    let mut v = blake2b::hash(&pre, 64); // V_1
    for i in 1..=r {
        out.extend_from_slice(&v[..32]); // W_i
        if i < r {
            v = blake2b::hash(&v, 64); // V_{i+1}
        } else {
            // V_{r+1} = H^(T-32r)(V_r)：注意是再哈希「V_r」，不是 V_{r+1}
            out.extend_from_slice(&blake2b::hash(&v, outlen - 32 * r));
        }
    }
    out
}

struct AddrGen {
    input: Block,
    addr: Block,
}

impl AddrGen {
    fn new(pass: u64, lane: u64, slice: u64, m_kib: u64, t: u64, variant: Variant) -> Self {
        let mut input = Block::zero();
        input.0[0] = pass;
        input.0[1] = lane;
        input.0[2] = slice;
        input.0[3] = m_kib;
        input.0[4] = t;
        input.0[5] = variant as u64;
        AddrGen {
            input,
            addr: Block::zero(),
        }
    }
    fn next(&mut self) {
        self.input.0[6] += 1;
        let zero = Block::zero();
        let inner = compress(&zero, &self.input);
        self.addr = compress(&zero, &inner);
    }
}

/// 一次 argon2 计算的参数。版本不进这里：`Params` 是「算多少」，版本决定「怎么算」。
pub(crate) struct Params {
    pub t: u32,
    pub m_kib: u32,
    pub p: u32,
    pub variant: Variant,
}

/// 跑完 t 遍内存填充，返回（内存块、每 lane 块数）。
fn fill_memory(pw: &[u8], salt: &[u8], prm: &Params, outlen: usize, ver: u32) -> (Vec<Block>, u64) {
    let lanes = prm.p.max(1) as u64;
    let m_kib = prm.m_kib.max(8 * prm.p.max(1)) as u64;
    let lane_len = (m_kib / lanes) & !3u64; // 每 lane 块数，向下取整到 4 的倍数
    let seg_len = lane_len / 4;
    let m_used = lane_len * lanes;

    let mut h0 = Vec::new();
    h0.extend_from_slice(&(lanes as u32).to_le_bytes());
    h0.extend_from_slice(&(outlen as u32).to_le_bytes());
    h0.extend_from_slice(&prm.m_kib.to_le_bytes());
    h0.extend_from_slice(&prm.t.to_le_bytes());
    h0.extend_from_slice(&ver.to_le_bytes());
    h0.extend_from_slice(&(prm.variant as u32).to_le_bytes());
    h0.extend_from_slice(&(pw.len() as u32).to_le_bytes());
    h0.extend_from_slice(pw);
    h0.extend_from_slice(&(salt.len() as u32).to_le_bytes());
    h0.extend_from_slice(salt);
    h0.extend_from_slice(&0u32.to_le_bytes()); // secret 长度
    h0.extend_from_slice(&0u32.to_le_bytes()); // ad 长度
    let h0 = blake2b::hash(&h0, 64); // H_0 = H^64(这些字段)；漏掉它初块就成了「字段直接接 H'」

    let mut mem = vec![Block::zero(); m_used as usize];
    for l in 0..lanes {
        for j in 0..2u64 {
            let mut inp = h0.clone(); // 必须是 LE32（4 字节），写成 LE64 会让整块内存全错
            inp.extend_from_slice(&(j as u32).to_le_bytes());
            inp.extend_from_slice(&(l as u32).to_le_bytes());
            mem[(l * lane_len + j) as usize] = Block::from_bytes(&h_prime(&inp, 1024));
        }
    }

    for pass in 0..prm.t as u64 {
        for slice in 0..4u64 {
            for lane in 0..lanes {
                let mut addr = if prm.variant == Variant::I
                    || (prm.variant == Variant::Id && pass == 0 && slice < 2)
                {
                    let mut g = AddrGen::new(pass, lane, slice, m_kib, prm.t as u64, prm.variant);
                    g.next();
                    Some(g)
                } else {
                    None
                };

                let start = if pass == 0 && slice == 0 { 2 } else { 0 };
                for idx in start..seg_len {
                    let cur = lane * lane_len + slice * seg_len + idx;
                    let prev = if cur.is_multiple_of(lane_len) {
                        cur + lane_len - 1
                    } else {
                        cur - 1
                    };

                    let (j1, j2) = match addr.as_mut() {
                        Some(a) => {
                            let w = a.addr.0[(idx % 128) as usize];
                            if idx % 128 == 127 {
                                a.next();
                            }
                            (w & 0xffff_ffff, w >> 32)
                        }
                        None => {
                            let w = mem[prev as usize].0[0];
                            (w & 0xffff_ffff, w >> 32)
                        }
                    };

                    #[rustfmt::skip]
                    let ref_lane = if pass == 0 && slice == 0 { lane } else { j2 % lanes };
                    let same = ref_lane == lane;
                    let area: u64 = if pass == 0 {
                        if slice == 0 {
                            idx - 1
                        } else if same {
                            slice * seg_len + (idx % seg_len) - 1
                        } else if idx.is_multiple_of(seg_len) {
                            slice * seg_len - 1
                        } else {
                            slice * seg_len
                        }
                    } else if same {
                        lane_len - seg_len + (idx % seg_len) - 1
                    } else if idx.is_multiple_of(seg_len) {
                        lane_len - seg_len - 1
                    } else {
                        lane_len - seg_len
                    };

                    let start_pos = if pass == 0 || slice == 3 {
                        0
                    } else {
                        (slice + 1) * seg_len
                    };

                    let x = (j1.wrapping_mul(j1)) >> 32;
                    let y = (area.wrapping_mul(x)) >> 32;
                    let rel = area - 1 - y;
                    let ref_idx = (start_pos + rel) % lane_len;

                    let xb = mem[prev as usize];
                    let yb = mem[(ref_lane * lane_len + ref_idx) as usize];
                    let z = compress(&xb, &yb);
                    let slot = &mut mem[cur as usize];
                    // 1.0 在后续 pass 上也只覆盖，1.3 才 XOR 旧值
                    if pass == 0 || ver != VERSION {
                        *slot = z;
                    } else {
                        slot.xor_with(&z);
                    }
                }
            }
        }
    }
    (mem, lane_len)
}

/// 返回 `outlen` 字节标签；参数越界由调用方先挡（这里只保证不 panic）。
pub(crate) fn hash(pw: &[u8], salt: &[u8], prm: &Params, outlen: usize, ver: u32) -> Vec<u8> {
    let lanes = prm.p.max(1) as u64;
    let (mem, lane_len) = fill_memory(pw, salt, prm, outlen, ver);
    let mut acc = mem[(lane_len - 1) as usize];
    for l in 1..lanes {
        let b = mem[(l * lane_len + lane_len - 1) as usize];
        acc.xor_with(&b);
    }
    h_prime(&acc.to_bytes(), outlen)
}
