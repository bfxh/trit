//! `TriVec` 末字 padding 掩码的 spec、exec 辅助与位级 lemma。
//!
//! 与主库 `crates/trit-core/src/bulk.rs` 的 `last_mask` / `mask_of` 同构：
//! - `len % 64 == 0` 时末字掩码为全 1；
//! - 否则末字只保留低 `len % 64` 位；
//! - 非末字掩码为全 1。
//!
//! `padded` 表示两个平面在 `len` 之外的位全为 0。`masked_word_padded` 证
//! “按掩码截断后的字一定 padded”，`mask_of_valid_bit` 证“有效位处的掩码位
//! 一定为 1”，两者合起来支撑 `view` 等价与输出 padding 清零。

use vstd::prelude::*;

#[cfg(verus_only)]
use crate::bits::bit_at;
#[cfg(verus_only)]
use crate::bulk::words_for;

verus! {

/// 末字掩码：低 `len % 64` 位为 1；`len % 64 == 0` 时为全 1。
pub open spec fn last_mask(len: nat) -> u64 {
    let shift: u32 = (len % 64) as u32;
    if shift == 0 {
        u64::MAX
    } else {
        ((1u64 << shift) - 1u64) as u64
    }
}

/// 第 `w` 个字的掩码：末字用 `last_mask`，其余字全 1。
pub open spec fn mask_of(len: nat, w: int) -> u64 {
    if w + 1 == words_for(len) {
        last_mask(len)
    } else {
        u64::MAX
    }
}

/// 字 `word` 在 `len` 之外的 padding 位全为 0。
pub open spec fn padded_word(len: nat, w: int, word: u64) -> bool {
    (word & !mask_of(len, w)) == 0u64
}

/// 平面 `plane` 的全部字都满足 padding 清零。
pub open spec fn padded_plane(len: nat, plane: Seq<u64>) -> bool {
    forall|w: int| 0 <= w < words_for(len) ==> #[trigger] padded_word(len, w, plane[w])
}

/// 两个平面都满足 padding 清零（`None` 视为全零，自动满足）。
pub open spec fn padded(len: nat, ones: Seq<u64>, unknowns: Option<Seq<u64>>) -> bool {
    &&& padded_plane(len, ones)
    &&& match unknowns {
        Some(p) => padded_plane(len, p),
        None => true,
    }
}

/// 计算末字掩码（与主库 `last_mask` 相同的分支与表达式）。
pub fn last_mask_exec(len: usize) -> (m: u64)
    ensures
        m == last_mask(len as nat),
{
    let shift: u32 = (len % 64) as u32;
    if shift == 0 {
        u64::MAX
    } else {
        proof {
            assert(len % 64 < 64);
            assert(shift < 64);
            assert(shift > 0);
            assert((1u64 << shift) >= 1u64) by (bit_vector)
                requires
                    shift < 64,
                    shift > 0,
            ;
        }
        ((1u64 << shift) - 1u64) as u64
    }
}

/// 按掩码截断后的字一定没有掩码外的 1。
pub proof fn masked_word_padded(word: u64, m: u64)
    ensures
        ((word & m) & !m) == 0u64,
{
    assert(((word & m) & !m) == 0u64) by (bit_vector);
}

/// 掩码位为 1 时，`a & m` 在该位与 `a` 相同。
pub proof fn masked_bit(a: u64, m: u64, bit: u32)
    requires
        bit < 64,
    ensures
        bit_at(a & m, bit) == (bit_at(a, bit) && bit_at(m, bit)),
{
    assert(bit_at(a & m, bit) == (bit_at(a, bit) && bit_at(m, bit))) by (bit_vector)
        requires
            bit < 64,
    ;
}

/// 掩码在该位为 1 时，`& mask` 不改变该位。
pub proof fn masked_word_bit(a: u64, m: u64, bit: u32)
    requires
        bit < 64,
        bit_at(m, bit),
    ensures
        bit_at(a & m, bit) == bit_at(a, bit),
{
    masked_bit(a, m, bit);
}

/// 有效位（`w * 64 + bit < len`）处的掩码位一定为 1。
pub proof fn mask_of_valid_bit(len: nat, w: int, bit: u32)
    requires
        0 <= w < words_for(len),
        bit < 64,
        w * 64 + (bit as int) < len,
    ensures
        bit_at(mask_of(len, w), bit),
{
    if w + 1 != words_for(len) {
        assert(mask_of(len, w) == u64::MAX);
        assert(bit_at(u64::MAX, bit)) by (bit_vector)
            requires
                bit < 64,
        ;
    } else {
        assert(mask_of(len, w) == last_mask(len));
        let shift: u32 = (len % 64) as u32;
        if shift == 0 {
            assert(last_mask(len) == u64::MAX);
            assert(bit_at(u64::MAX, bit)) by (bit_vector)
                requires
                    bit < 64,
            ;
        } else {
            assert(len % 64 < 64);
            assert(shift < 64);
            assert(shift > 0);
            assert(w == len / 64) by {
                let q: nat = len / 64;
                let r: nat = len % 64;
                assert(len == q * 64 + r);
                assert(0 < r < 64);
                assert(len + 63 == q * 64 + r + 63);
                assert(r + 63 < 128);
                assert(words_for(len) == (len + 63) / 64);
                assert((len + 63) / 64 == q + 1);
            }
            assert((bit as int) < (len % 64)) by {
                assert(w * 64 + (bit as int) < len);
                assert(w == len / 64);
                assert(len == (len / 64) * 64 + (len % 64));
            }
            assert(bit < shift);
            assert(last_mask(len) == (((1u64 << shift) - 1u64) as u64));
            assert(bit_at((((1u64 << shift) - 1u64) as u64), bit)) by (bit_vector)
                requires
                    shift < 64,
                    shift > 0,
                    bit < shift,
            ;
        }
    }
}

}
