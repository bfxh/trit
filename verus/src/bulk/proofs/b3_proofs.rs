//! B3 毒值整向量等价证明（`bulk/proofs.rs` 的子模块）。

use vstd::prelude::*;

#[cfg(verus_only)]
use crate::bits::bit_at;
#[cfg(verus_only)]
use crate::bulk::b3_ops::{and_ones_b3, and_unknowns_b3, or_ones_b3, or_unknowns_b3, poison_and, poison_or};
#[cfg(verus_only)]
use crate::bulk::padding::{mask_of, mask_of_valid_bit, masked_word_bit};
#[cfg(verus_only)]
use crate::bulk::{tri_at, tri_of_word, unknown_word, view, wf, words_for};
#[cfg(verus_only)]
use crate::k3::Trit;

verus! {

/// 或的逐位分解（`bit_vector` 支持的形式）。
proof fn or_bit(a: u64, b: u64, bit: u32)
    ensures
        bit_at(a | b, bit) == (bit_at(a, bit) || bit_at(b, bit)),
{
    assert(bit_at(a | b, bit) == (bit_at(a, bit) || bit_at(b, bit))) by (bit_vector);
}

/// 与的逐位分解。
proof fn and_bit(a: u64, b: u64, bit: u32)
    ensures
        bit_at(a & b, bit) == (bit_at(a, bit) && bit_at(b, bit)),
{
    assert(bit_at(a & b, bit) == (bit_at(a, bit) && bit_at(b, bit))) by (bit_vector);
}

/// 取反的逐位分解。
proof fn not_bit(a: u64, bit: u32)
    ensures
        bit_at(!a, bit) == !bit_at(a, bit),
{
    assert(bit_at(!a, bit) == !bit_at(a, bit)) by (bit_vector);
}

/// `tri_at` 与字级 `tri_of_word` 对齐。
proof fn tri_at_word(ones: Seq<u64>, unknowns: Option<Seq<u64>>, i: int)
    requires
        0 <= i,
    ensures
        tri_at(ones, unknowns, i) == tri_of_word(
            ones[i / 64],
            unknown_word(unknowns, i / 64),
            (i % 64) as u32,
        ),
{
}

/// 两字的位相同时，`tri_of_word` 结果相同（掩码不改变有效位）。
proof fn tri_of_word_eq_bits(o1: u64, o2: u64, x1: u64, x2: u64, bit: u32)
    requires
        bit_at(o1, bit) == bit_at(o2, bit),
        bit_at(x1, bit) == bit_at(x2, bit),
    ensures
        tri_of_word(o1, x1, bit) == tri_of_word(o2, x2, bit),
{
}

/// `and`（B3 毒值）的整向量等价。
pub proof fn and_view_equiv_b3(
    len: nat,
    oa: Seq<u64>,
    xa: Option<Seq<u64>>,
    ob: Seq<u64>,
    xb: Option<Seq<u64>>,
)
    requires
        wf(len, oa, xa),
        wf(len, ob, xb),
    ensures
        view(
            len,
            Seq::new(words_for(len), |w: int| and_ones_b3(len, oa, xa, ob, xb, w)),
            Some(Seq::new(words_for(len), |w: int| and_unknowns_b3(len, oa, xa, ob, xb, w))),
        ) == Seq::new(len, |i: int| poison_and(tri_at(oa, xa, i), tri_at(ob, xb, i))),
{
    let os = Seq::new(words_for(len), |w: int| and_ones_b3(len, oa, xa, ob, xb, w));
    let xs = Seq::new(words_for(len), |w: int| and_unknowns_b3(len, oa, xa, ob, xb, w));
    assert forall|i: int| 0 <= i < len implies #[trigger] tri_at(os, Some(xs), i) == poison_and(
        tri_at(oa, xa, i),
        tri_at(ob, xb, i),
    ) by {
        let w = i / 64;
        let bit = (i % 64) as u32;
        assert(words_for(len) == (len + 63) / 64);
        assert(0 <= w < words_for(len));
        assert(w * 64 + (bit as int) == i);
        assert(bit < 64);
        let m = mask_of(len, w);
        mask_of_valid_bit(len, w, bit);
        let o1 = oa[w];
        let o2 = ob[w];
        let x1 = unknown_word(xa, w);
        let x2 = unknown_word(xb, w);
        let xo = x1 | x2;
        let o_raw = (o1 & o2) & !xo;
        assert(xs[w] == xo & m);
        assert(os[w] == o_raw & m);
        masked_word_bit(o_raw, m, bit);
        masked_word_bit(xo, m, bit);
        let a = tri_of_word(o1, x1, bit);
        let b = tri_of_word(o2, x2, bit);
        let r = tri_of_word(o_raw, xo, bit);
        tri_at_word(oa, xa, i);
        tri_at_word(ob, xb, i);
        tri_at_word(os, Some(xs), i);
        assert(tri_at(oa, xa, i) == a);
        assert(tri_at(ob, xb, i) == b);
        tri_of_word_eq_bits(os[w], o_raw, xs[w], xo, bit);
        assert(tri_at(os, Some(xs), i) == r);
        or_bit(x1, x2, bit);
        and_bit(o1, o2, bit);
        not_bit(xo, bit);
        if bit_at(xo, bit) {
            assert(a == Trit::U || b == Trit::U);
            assert(r == Trit::U);
        } else {
            assert(a != Trit::U && b != Trit::U);
            and_bit(o1 & o2, !xo, bit);
            assert(bit_at(!xo, bit) == !bit_at(xo, bit));
            assert(bit_at(o_raw, bit) == (bit_at(o1, bit) && bit_at(o2, bit)));
            if bit_at(o1, bit) && bit_at(o2, bit) {
                assert(a == Trit::T && b == Trit::T);
                assert(r == Trit::T);
            } else {
                assert(r == Trit::F);
            }
        }
        assert(r == poison_and(a, b));
    }
}

/// `or`（B3 毒值）的整向量等价。
pub proof fn or_view_equiv_b3(
    len: nat,
    oa: Seq<u64>,
    xa: Option<Seq<u64>>,
    ob: Seq<u64>,
    xb: Option<Seq<u64>>,
)
    requires
        wf(len, oa, xa),
        wf(len, ob, xb),
    ensures
        view(
            len,
            Seq::new(words_for(len), |w: int| or_ones_b3(len, oa, xa, ob, xb, w)),
            Some(Seq::new(words_for(len), |w: int| or_unknowns_b3(len, oa, xa, ob, xb, w))),
        ) == Seq::new(len, |i: int| poison_or(tri_at(oa, xa, i), tri_at(ob, xb, i))),
{
    let os = Seq::new(words_for(len), |w: int| or_ones_b3(len, oa, xa, ob, xb, w));
    let xs = Seq::new(words_for(len), |w: int| or_unknowns_b3(len, oa, xa, ob, xb, w));
    assert forall|i: int| 0 <= i < len implies #[trigger] tri_at(os, Some(xs), i) == poison_or(
        tri_at(oa, xa, i),
        tri_at(ob, xb, i),
    ) by {
        let w = i / 64;
        let bit = (i % 64) as u32;
        assert(words_for(len) == (len + 63) / 64);
        assert(0 <= w < words_for(len));
        assert(w * 64 + (bit as int) == i);
        assert(bit < 64);
        let m = mask_of(len, w);
        mask_of_valid_bit(len, w, bit);
        let o1 = oa[w];
        let o2 = ob[w];
        let x1 = unknown_word(xa, w);
        let x2 = unknown_word(xb, w);
        let xo = x1 | x2;
        let o_raw = (o1 | o2) & !xo;
        assert(xs[w] == xo & m);
        assert(os[w] == o_raw & m);
        masked_word_bit(o_raw, m, bit);
        masked_word_bit(xo, m, bit);
        let a = tri_of_word(o1, x1, bit);
        let b = tri_of_word(o2, x2, bit);
        let r = tri_of_word(o_raw, xo, bit);
        tri_at_word(oa, xa, i);
        tri_at_word(ob, xb, i);
        tri_at_word(os, Some(xs), i);
        assert(tri_at(oa, xa, i) == a);
        assert(tri_at(ob, xb, i) == b);
        tri_of_word_eq_bits(os[w], o_raw, xs[w], xo, bit);
        assert(tri_at(os, Some(xs), i) == r);
        or_bit(x1, x2, bit);
        or_bit(o1, o2, bit);
        not_bit(xo, bit);
        if bit_at(xo, bit) {
            assert(a == Trit::U || b == Trit::U);
            assert(r == Trit::U);
        } else {
            assert(a != Trit::U && b != Trit::U);
            and_bit(o1 | o2, !xo, bit);
            assert(bit_at(!xo, bit) == !bit_at(xo, bit));
            assert(bit_at(o_raw, bit) == (bit_at(o1, bit) || bit_at(o2, bit)));
            if bit_at(o1, bit) || bit_at(o2, bit) {
                assert(a == Trit::T || b == Trit::T);
                assert(r == Trit::T);
            } else {
                assert(r == Trit::F);
            }
        }
        assert(r == poison_or(a, b));
    }
}


}
