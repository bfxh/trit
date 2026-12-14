//! scrypt（RFC 7914）：PBKDF2-HMAC-SHA256 → ROMix → PBKDF2-HMAC-SHA256。

use pwaudit::target::sha256;

const BLOCK: usize = 64;

fn hmac_sha256(key: &[u8], msg: &[u8]) -> [u8; 32] {
    let mut k = [0u8; BLOCK];
    if key.len() > BLOCK {
        k[..32].copy_from_slice(&sha256(key));
    } else {
        k[..key.len()].copy_from_slice(key);
    }
    let mut inner = Vec::with_capacity(BLOCK + msg.len());
    let mut outer = Vec::with_capacity(BLOCK + 32);
    for b in k {
        inner.push(b ^ 0x36);
        outer.push(b ^ 0x5c);
    }
    inner.extend_from_slice(msg);
    let ih = sha256(&inner);
    outer.extend_from_slice(&ih);
    sha256(&outer)
}

fn pbkdf2(pw: &[u8], salt: &[u8], iters: u32, out: &mut [u8]) {
    let mut done = 0usize;
    let mut block: u32 = 1;
    while done < out.len() {
        let mut msg = Vec::with_capacity(salt.len() + 4);
        msg.extend_from_slice(salt);
        msg.extend_from_slice(&block.to_be_bytes());
        let mut u = hmac_sha256(pw, &msg);
        let mut t = u;
        for _ in 1..iters {
            u = hmac_sha256(pw, &u);
            for (a, b) in t.iter_mut().zip(u.iter()) {
                *a ^= *b;
            }
        }
        let n = (out.len() - done).min(32);
        out[done..done + n].copy_from_slice(&t[..n]);
        done += n;
        block += 1;
    }
}

#[inline]
fn salsa20_8(b: &mut [u8; 64]) {
    let mut x = [0u32; 16];
    for i in 0..16 {
        x[i] = u32::from_le_bytes([b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3]]);
    }
    let mut w = x;
    for _ in 0..4 {
        // 列轮
        w[4] ^= w[0].wrapping_add(w[12]).rotate_left(7);
        w[8] ^= w[4].wrapping_add(w[0]).rotate_left(9);
        w[12] ^= w[8].wrapping_add(w[4]).rotate_left(13);
        w[0] ^= w[12].wrapping_add(w[8]).rotate_left(18);
        w[9] ^= w[5].wrapping_add(w[1]).rotate_left(7);
        w[13] ^= w[9].wrapping_add(w[5]).rotate_left(9);
        w[1] ^= w[13].wrapping_add(w[9]).rotate_left(13);
        w[5] ^= w[1].wrapping_add(w[13]).rotate_left(18);
        w[14] ^= w[10].wrapping_add(w[6]).rotate_left(7);
        w[2] ^= w[14].wrapping_add(w[10]).rotate_left(9);
        w[6] ^= w[2].wrapping_add(w[14]).rotate_left(13);
        w[10] ^= w[6].wrapping_add(w[2]).rotate_left(18);
        w[3] ^= w[15].wrapping_add(w[11]).rotate_left(7);
        w[7] ^= w[3].wrapping_add(w[15]).rotate_left(9);
        w[11] ^= w[7].wrapping_add(w[3]).rotate_left(13);
        w[15] ^= w[11].wrapping_add(w[7]).rotate_left(18);
        // 行轮
        w[1] ^= w[0].wrapping_add(w[3]).rotate_left(7);
        w[2] ^= w[1].wrapping_add(w[0]).rotate_left(9);
        w[3] ^= w[2].wrapping_add(w[1]).rotate_left(13);
        w[0] ^= w[3].wrapping_add(w[2]).rotate_left(18);
        w[6] ^= w[5].wrapping_add(w[4]).rotate_left(7);
        w[7] ^= w[6].wrapping_add(w[5]).rotate_left(9);
        w[4] ^= w[7].wrapping_add(w[6]).rotate_left(13);
        w[5] ^= w[4].wrapping_add(w[7]).rotate_left(18);
        w[11] ^= w[10].wrapping_add(w[9]).rotate_left(7);
        w[8] ^= w[11].wrapping_add(w[10]).rotate_left(9);
        w[9] ^= w[8].wrapping_add(w[11]).rotate_left(13);
        w[10] ^= w[9].wrapping_add(w[8]).rotate_left(18);
        w[12] ^= w[15].wrapping_add(w[14]).rotate_left(7);
        w[13] ^= w[12].wrapping_add(w[15]).rotate_left(9);
        w[14] ^= w[13].wrapping_add(w[12]).rotate_left(13);
        w[15] ^= w[14].wrapping_add(w[13]).rotate_left(18);
    }
    for i in 0..16 {
        let v = x[i].wrapping_add(w[i]);
        b[i * 4..i * 4 + 4].copy_from_slice(&v.to_le_bytes());
    }
}

fn blockmix(input: &[u8], r: usize, out: &mut [u8]) {
    let mut x = [0u8; 64];
    x.copy_from_slice(&input[(2 * r - 1) * 64..2 * r * 64]);
    let mut tmp = [0u8; 64];
    for i in 0..2 * r {
        for j in 0..64 {
            tmp[j] = x[j] ^ input[i * 64 + j];
        }
        salsa20_8(&mut tmp);
        x = tmp;
        // 偶数块放前半，奇数块放后半
        let dst = if i % 2 == 0 { i / 2 } else { r + i / 2 };
        out[dst * 64..(dst + 1) * 64].copy_from_slice(&x);
    }
}

/// `n` 必须是 2 的幂且 ≥ 2；`p`、`r` 由清单给，不做静默截断。
pub(crate) fn hash(pw: &str, salt: &[u8], log_n: u8, r: u32, p: u32, dklen: usize) -> Vec<u8> {
    let r = r as usize;
    let p = p as usize;
    let n = 1usize << log_n;
    let mut b = vec![0u8; p * 128 * r];
    pbkdf2(pw.as_bytes(), salt, 1, &mut b);

    let mut v = vec![0u8; n * 128 * r];
    let mut xy = vec![0u8; 256 * r];
    let mut tmp = vec![0u8; 128 * r];
    for i in 0..p {
        let src = &b[i * 128 * r..(i + 1) * 128 * r];
        xy[..128 * r].copy_from_slice(src);
        for j in 0..n {
            v[j * 128 * r..(j + 1) * 128 * r].copy_from_slice(&xy[..128 * r]);
            blockmix(&xy[..128 * r], r, &mut tmp);
            xy[..128 * r].copy_from_slice(&tmp);
        }
        for _ in 0..n {
            let j = integerify(&xy[..128 * r], r) & (n - 1);
            for k in 0..128 * r {
                xy[k] ^= v[j * 128 * r + k];
            }
            blockmix(&xy[..128 * r], r, &mut tmp);
            xy[..128 * r].copy_from_slice(&tmp);
        }
        let dst = &mut b[i * 128 * r..(i + 1) * 128 * r];
        dst.copy_from_slice(&xy[..128 * r]);
    }

    let mut out = vec![0u8; dklen];
    pbkdf2(pw.as_bytes(), &b, 1, &mut out);
    out
}

#[inline]
fn integerify(block: &[u8], r: usize) -> usize {
    let off = (2 * r - 1) * 64;
    u32::from_le_bytes([block[off], block[off + 1], block[off + 2], block[off + 3]]) as usize
}
