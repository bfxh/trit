//! `TriVec` 的整向量等价证明（`bulk.rs` 的子模块）。
//!
//! 目标：批量平面运算的结果视图 `view(len, out_plan, unknowns)` 与逐元素标量
//! 运算一致。`bulk.rs` 的 exec 已证「结果平面 == `*_words` spec」，这里证
//! 「`*_words` spec 的视图 == 逐元素标量运算」，复用 `bits/proofs.rs` 里已证的
//! `TriBit::not_get`。

use vstd::prelude::*;

#[cfg(verus_only)]
use crate::bits::bit_at;
#[cfg(verus_only)]
use crate::bits::{BitPlane, TriBit};
#[cfg(verus_only)]
use crate::bulk::padding::{mask_of, mask_of_valid_bit, masked_word_bit};
#[cfg(verus_only)]
use crate::bulk::{
    and_ones_lattice, and_unknowns_lattice, not_words, or_ones_lattice, or_unknowns_lattice, tri_at,
    tri_of_word, unknown_word, view, wf, words_for,
};
#[cfg(verus_only)]
use crate::k3::{knot, tand, tor, Trit};

verus! {

mod b3_proofs;

/// `!(o | x)` 与 `TriBit::not_spec` 的 ones 平面形式等价。
proof fn not_ones_form(o: u64, x: u64)
    ensures
        !(o | x) == !(o & !x) & !x,
{
    assert(!(o | x) == !(o & !x) & !x) by (bit_vector);
}

/// `not` 的整向量等价：结果视图逐位等于标量 `knot`。
pub proof fn not_view_equiv(len: nat, ones: Seq<u64>, unknowns: Option<Seq<u64>>)
    requires
        wf(len, ones, unknowns),
    ensures
        view(len, not_words(len, ones, unknowns), unknowns) == Seq::new(
            len,
            |i: int| knot(tri_at(ones, unknowns, i)),
        ),
{
    let out = not_words(len, ones, unknowns);
    assert forall|i: int| 0 <= i < len implies #[trigger] tri_at(out, unknowns, i) == knot(
        tri_at(ones, unknowns, i),
    ) by {
        let w = i / 64;
        let bit = (i % 64) as u32;
        assert(words_for(len) == (len + 63) / 64);
        assert(0 <= w < words_for(len));
        assert(w * 64 + (bit as int) == i);
        assert(bit < 64);
        let o = ones[w];
        let x = unknown_word(unknowns, w);
        let m = mask_of(len, w);
        mask_of_valid_bit(len, w, bit);
        let before = TriBit { ones: BitPlane(o), unknowns: BitPlane(x) };
        let raw_after = TriBit { ones: BitPlane(!(o | x)), unknowns: BitPlane(x) };
        let after = TriBit { ones: BitPlane(out[w]), unknowns: BitPlane(x) };
        assert(out[w] == !(o | x) & m);
        masked_word_bit(!(o | x), m, bit);
        assert(bit_at(out[w], bit) == bit_at(!(o | x), bit));
        assert(after.get(bit) == raw_after.get(bit));
        not_ones_form(o, x);
        // 逐字结果平面与 `not_spec` 的 ones 平面相同，unknowns 平面保持不变。
        assert(raw_after == before.not_spec());
        before.not_get(bit);
        assert(raw_after.get(bit) == knot(before.get(bit)));
        assert(after.get(bit) == knot(before.get(bit)));
        // 两端与 `tri_at` 对齐。
        assert(before.get(bit) == tri_at(ones, unknowns, i));
        assert(after.get(bit) == tri_at(out, unknowns, i));
    }
}

/// `wf` 下 `crisp_ones` 退化为 `ones` 本身，`crisp_zeros` 保持。
proof fn lattice_planes_eq(oa: u64, xa: u64, ob: u64, xb: u64)
    requires
        oa & xa == 0,
        ob & xb == 0,
    ensures
        ((oa & !xa) & (ob & !xb)) == (oa & ob),
        ((oa & !xa) | (ob & !xb)) == (oa | ob),
{
    assert(
        ((oa & xa == 0u64) && (ob & xb == 0u64)) ==> (((oa & !xa) & (ob & !xb)) == (oa & ob))
    ) by (bit_vector);
    assert(
        ((oa & xa == 0u64) && (ob & xb == 0u64)) ==> (((oa & !xa) | (ob & !xb)) == (oa | ob))
    ) by (bit_vector);
}

/// De Morgan：`!(a | b) == !a & !b`。
proof fn de_morgan_concat(a: u64, b: u64)
    ensures
        !(a | b) == !a & !b,
{
    assert(!(a | b) == !a & !b) by (bit_vector);
}

/// `and`（K3/Ł3）的整向量等价：结果视图逐位等于标量 `tand`。
pub proof fn and_view_equiv(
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
            Seq::new(
                words_for(len),
                |w: int| and_ones_lattice(len, oa, xa, ob, xb, w),
            ),
            Some(
                Seq::new(
                    words_for(len),
                    |w: int| and_unknowns_lattice(len, oa, xa, ob, xb, w),
                ),
            ),
        ) == Seq::new(len, |i: int| tand(tri_at(oa, xa, i), tri_at(ob, xb, i))),
{
    let os = Seq::new(words_for(len), |w: int| and_ones_lattice(len, oa, xa, ob, xb, w));
    let xs = Seq::new(words_for(len), |w: int| and_unknowns_lattice(len, oa, xa, ob, xb, w));
    assert forall|i: int| 0 <= i < len implies #[trigger] tri_at(os, Some(xs), i) == tand(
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
        let a = TriBit { ones: BitPlane(o1), unknowns: BitPlane(x1) };
        let b = TriBit { ones: BitPlane(o2), unknowns: BitPlane(x2) };
        // `wf` 给出两个平面在 `len` 内互斥。
        assert((o1 & x1) == 0 && (o2 & x2) == 0);
        let f = (!o1 & !x1) | (!o2 & !x2);
        let o_out = o1 & o2;
        let x_out = !(o_out | f);
        assert(os[w] == o_out & m);
        assert(xs[w] == x_out & m);
        masked_word_bit(o_out, m, bit);
        masked_word_bit(x_out, m, bit);
        assert(bit_at(os[w], bit) == bit_at(o_out, bit));
        assert(bit_at(xs[w], bit) == bit_at(x_out, bit));
        let r_raw = TriBit { ones: BitPlane(o_out), unknowns: BitPlane(x_out) };
        let r = TriBit { ones: BitPlane(os[w]), unknowns: BitPlane(xs[w]) };
        assert(r_raw.get(bit) == r.get(bit));
        assert(a.crisp_ones() == o1 & !x1);
        assert(b.crisp_ones() == o2 & !x2);
        assert(a.crisp_zeros() == !o1 & !x1);
        assert(b.crisp_zeros() == !o2 & !x2);
        lattice_planes_eq(o1, x1, o2, x2);
        assert((a.crisp_ones() & b.crisp_ones()) == o_out);
        assert((a.crisp_zeros() | b.crisp_zeros()) == f);
        assert(!(o_out | f) == !o_out & !f) by (bit_vector);
        assert((!o_out & !f) == (!f & !o_out)) by (bit_vector);
        assert(a.and_lattice_spec(b).ones.0 == o_out);
        assert(a.and_lattice_spec(b).unknowns.0 == (!f & !o_out));
        assert(r_raw == a.and_lattice_spec(b));
        a.and_lattice_get(b, bit);
        assert(r_raw.get(bit) == tand(a.get(bit), b.get(bit)));
        assert(a.get(bit) == tri_at(oa, xa, i));
        assert(b.get(bit) == tri_at(ob, xb, i));
        assert(r.get(bit) == tri_at(os, Some(xs), i));
        assert(r.get(bit) == tand(a.get(bit), b.get(bit)));
    }
}

/// `or`（K3/Ł3）的整向量等价：结果视图逐位等于标量 `tor`。
pub proof fn or_view_equiv(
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
            Seq::new(
                words_for(len),
                |w: int| or_ones_lattice(len, oa, xa, ob, xb, w),
            ),
            Some(
                Seq::new(
                    words_for(len),
                    |w: int| or_unknowns_lattice(len, oa, xa, ob, xb, w),
                ),
            ),
        ) == Seq::new(len, |i: int| tor(tri_at(oa, xa, i), tri_at(ob, xb, i))),
{
    let os = Seq::new(words_for(len), |w: int| or_ones_lattice(len, oa, xa, ob, xb, w));
    let xs = Seq::new(words_for(len), |w: int| or_unknowns_lattice(len, oa, xa, ob, xb, w));
    assert forall|i: int| 0 <= i < len implies #[trigger] tri_at(os, Some(xs), i) == tor(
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
        let a = TriBit { ones: BitPlane(o1), unknowns: BitPlane(x1) };
        let b = TriBit { ones: BitPlane(o2), unknowns: BitPlane(x2) };
        assert((o1 & x1) == 0 && (o2 & x2) == 0);
        let f = (!o1 & !x1) & (!o2 & !x2);
        let o_out = o1 | o2;
        let x_out = !(o_out | f);
        assert(os[w] == o_out & m);
        assert(xs[w] == x_out & m);
        masked_word_bit(o_out, m, bit);
        masked_word_bit(x_out, m, bit);
        assert(bit_at(os[w], bit) == bit_at(o_out, bit));
        assert(bit_at(xs[w], bit) == bit_at(x_out, bit));
        let r_raw = TriBit { ones: BitPlane(o_out), unknowns: BitPlane(x_out) };
        let r = TriBit { ones: BitPlane(os[w]), unknowns: BitPlane(xs[w]) };
        assert(r_raw.get(bit) == r.get(bit));
        assert(a.crisp_ones() == o1 & !x1);
        assert(b.crisp_ones() == o2 & !x2);
        assert(a.crisp_zeros() == !o1 & !x1);
        assert(b.crisp_zeros() == !o2 & !x2);
        lattice_planes_eq(o1, x1, o2, x2);
        assert((a.crisp_ones() | b.crisp_ones()) == o_out);
        assert((a.crisp_zeros() & b.crisp_zeros()) == f);
        assert(!(o_out | f) == !o_out & !f) by (bit_vector);
        assert(a.or_lattice_spec(b).ones.0 == o_out);
        assert(a.or_lattice_spec(b).unknowns.0 == x_out);
        assert(r_raw == a.or_lattice_spec(b));
        a.or_lattice_get(b, bit);
        assert(r_raw.get(bit) == tor(a.get(bit), b.get(bit)));
        assert(a.get(bit) == tri_at(oa, xa, i));
        assert(b.get(bit) == tri_at(ob, xb, i));
        assert(r.get(bit) == tri_at(os, Some(xs), i));
        assert(r.get(bit) == tor(a.get(bit), b.get(bit)));
    }
}

}
