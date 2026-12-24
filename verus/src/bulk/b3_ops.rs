//! B3 毒值批量运算的 spec/exec（`bulk.rs` 的子模块，末字按掩码清 padding）。

use vstd::prelude::*;

use crate::bulk::padding::last_mask_exec;
#[cfg(verus_only)]
use crate::bulk::padding::{
    last_mask, mask_of, masked_word_padded, padded, padded_plane, padded_word,
};
#[cfg(verus_only)]
use crate::bulk::{unknown_word, unknowns_view, wf, words_for};
#[cfg(verus_only)]
use crate::k3::Trit;

verus! {

// ---- B3 毒值（Bochvar）：沾上 Unknown 即为 Unknown -------------------------

/// B3 毒值 `and`：任一 `U` → `U`；否则 `T ∧ T`。
pub open spec fn poison_and(a: Trit, b: Trit) -> Trit {
    if a == Trit::U || b == Trit::U {
        Trit::U
    } else if a == Trit::T && b == Trit::T {
        Trit::T
    } else {
        Trit::F
    }
}

/// B3 毒值 `or`：任一 `U` → `U`；否则 `T ∨ T`。
pub open spec fn poison_or(a: Trit, b: Trit) -> Trit {
    if a == Trit::U || b == Trit::U {
        Trit::U
    } else if a == Trit::T || b == Trit::T {
        Trit::T
    } else {
        Trit::F
    }
}

/// B3 毒值 `and` 的 `ones` 结果平面（逐字，末字掩码）。
pub open spec fn and_ones_b3(
    len: nat,
    oa: Seq<u64>,
    xa: Option<Seq<u64>>,
    ob: Seq<u64>,
    xb: Option<Seq<u64>>,
    w: int,
) -> u64 {
    let x_out = unknown_word(xa, w) | unknown_word(xb, w);
    ((oa[w] & ob[w]) & !x_out) & mask_of(len, w)
}

/// B3 毒值 `and` 的 `unknowns` 结果平面（逐字，末字掩码）。
pub open spec fn and_unknowns_b3(
    len: nat,
    oa: Seq<u64>,
    xa: Option<Seq<u64>>,
    ob: Seq<u64>,
    xb: Option<Seq<u64>>,
    w: int,
) -> u64 {
    (unknown_word(xa, w) | unknown_word(xb, w)) & mask_of(len, w)
}

/// B3 毒值 `or` 的 `ones` 结果平面（逐字，末字掩码）。
pub open spec fn or_ones_b3(
    len: nat,
    oa: Seq<u64>,
    xa: Option<Seq<u64>>,
    ob: Seq<u64>,
    xb: Option<Seq<u64>>,
    w: int,
) -> u64 {
    let x_out = unknown_word(xa, w) | unknown_word(xb, w);
    ((oa[w] | ob[w]) & !x_out) & mask_of(len, w)
}

/// B3 毒值 `or` 的 `unknowns` 结果平面（逐字，末字掩码）。
pub open spec fn or_unknowns_b3(
    len: nat,
    oa: Seq<u64>,
    xa: Option<Seq<u64>>,
    ob: Seq<u64>,
    xb: Option<Seq<u64>>,
    w: int,
) -> u64 {
    (unknown_word(xa, w) | unknown_word(xb, w)) & mask_of(len, w)
}

/// B3 毒值 `and`：逐字计算两个结果平面，末字按掩码清 padding。
#[allow(unused_variables)]
pub fn and_planes_b3(
    len: usize,
    ones: &Vec<u64>,
    unknowns: &Option<Vec<u64>>,
    other_ones: &Vec<u64>,
    other_unknowns: &Option<Vec<u64>>,
) -> (r: (Vec<u64>, Vec<u64>))
    requires
        wf(len as nat, ones@, unknowns_view(unknowns)),
        wf(len as nat, other_ones@, unknowns_view(other_unknowns)),
        padded(len as nat, ones@, unknowns_view(unknowns)),
        padded(len as nat, other_ones@, unknowns_view(other_unknowns)),
    ensures
        r.0@ == Seq::new(
            words_for(len as nat),
            |w: int| and_ones_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                w,
            ),
        ),
        r.1@ == Seq::new(
            words_for(len as nat),
            |w: int| and_unknowns_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                w,
            ),
        ),
        padded_plane(len as nat, r.0@),
        padded_plane(len as nat, r.1@),
{
    let n = ones.len();
    let last = last_mask_exec(len);
    let mut out_ones: Vec<u64> = Vec::new();
    let mut out_unknowns: Vec<u64> = Vec::new();
    for w in 0..n
        invariant
            ones@.len() == n,
            other_ones@.len() == n,
            n as nat == words_for(len as nat),
            last == last_mask(len as nat),
            match unknowns {
                Some(p) => p@.len() == n,
                None => true,
            },
            match other_unknowns {
                Some(p) => p@.len() == n,
                None => true,
            },
            out_ones@.len() == w,
            out_unknowns@.len() == w,
            forall|k: int| 0 <= k < w ==> #[trigger] out_ones@[k] == and_ones_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                k,
            ),
            forall|k: int| 0 <= k < w ==> #[trigger] out_unknowns@[k] == and_unknowns_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                k,
            ),
            forall|k: int| 0 <= k < w ==> #[trigger] padded_word(
                len as nat,
                k,
                out_ones@[k],
            ),
            forall|k: int| 0 <= k < w ==> #[trigger] padded_word(
                len as nat,
                k,
                out_unknowns@[k],
            ),
    {
        let o1 = ones[w];
        let o2 = other_ones[w];
        let x1: u64 = match unknowns {
            Some(p) => p[w],
            None => 0u64,
        };
        let x2: u64 = match other_unknowns {
            Some(p) => p[w],
            None => 0u64,
        };
        let m: u64 = if w + 1 == n { last } else { u64::MAX };
        proof {
            assert(m == mask_of(len as nat, w as int));
        }
        let x_raw = x1 | x2;
        let x_out = x_raw & m;
        let o_raw = (o1 & o2) & !x_raw;
        let o_out = o_raw & m;
        proof {
            masked_word_padded(x_raw, m);
            masked_word_padded(o_raw, m);
            assert(x_out == x_raw & m);
            assert(o_out == o_raw & m);
            assert(padded_word(len as nat, w as int, o_out));
            assert(padded_word(len as nat, w as int, x_out));
        }
        out_unknowns.push(x_out);
        out_ones.push(o_out);
    }
    proof {
        assert forall|k: int| 0 <= k < words_for(len as nat) implies #[trigger] padded_word(
            len as nat,
            k,
            out_ones@[k],
        ) by {
            assert(k < n);
        }
        assert forall|k: int| 0 <= k < words_for(len as nat) implies #[trigger] padded_word(
            len as nat,
            k,
            out_unknowns@[k],
        ) by {
            assert(k < n);
        }
        assert(padded_plane(len as nat, out_ones@));
        assert(padded_plane(len as nat, out_unknowns@));
    }
    (out_ones, out_unknowns)
}

/// B3 毒值 `or`：逐字计算两个结果平面，末字按掩码清 padding。
#[allow(unused_variables)]
pub fn or_planes_b3(
    len: usize,
    ones: &Vec<u64>,
    unknowns: &Option<Vec<u64>>,
    other_ones: &Vec<u64>,
    other_unknowns: &Option<Vec<u64>>,
) -> (r: (Vec<u64>, Vec<u64>))
    requires
        wf(len as nat, ones@, unknowns_view(unknowns)),
        wf(len as nat, other_ones@, unknowns_view(other_unknowns)),
        padded(len as nat, ones@, unknowns_view(unknowns)),
        padded(len as nat, other_ones@, unknowns_view(other_unknowns)),
    ensures
        r.0@ == Seq::new(
            words_for(len as nat),
            |w: int| or_ones_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                w,
            ),
        ),
        r.1@ == Seq::new(
            words_for(len as nat),
            |w: int| or_unknowns_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                w,
            ),
        ),
        padded_plane(len as nat, r.0@),
        padded_plane(len as nat, r.1@),
{
    let n = ones.len();
    let last = last_mask_exec(len);
    let mut out_ones: Vec<u64> = Vec::new();
    let mut out_unknowns: Vec<u64> = Vec::new();
    for w in 0..n
        invariant
            ones@.len() == n,
            other_ones@.len() == n,
            n as nat == words_for(len as nat),
            last == last_mask(len as nat),
            match unknowns {
                Some(p) => p@.len() == n,
                None => true,
            },
            match other_unknowns {
                Some(p) => p@.len() == n,
                None => true,
            },
            out_ones@.len() == w,
            out_unknowns@.len() == w,
            forall|k: int| 0 <= k < w ==> #[trigger] out_ones@[k] == or_ones_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                k,
            ),
            forall|k: int| 0 <= k < w ==> #[trigger] out_unknowns@[k] == or_unknowns_b3(
                len as nat,
                ones@,
                unknowns_view(unknowns),
                other_ones@,
                unknowns_view(other_unknowns),
                k,
            ),
            forall|k: int| 0 <= k < w ==> #[trigger] padded_word(
                len as nat,
                k,
                out_ones@[k],
            ),
            forall|k: int| 0 <= k < w ==> #[trigger] padded_word(
                len as nat,
                k,
                out_unknowns@[k],
            ),
    {
        let o1 = ones[w];
        let o2 = other_ones[w];
        let x1: u64 = match unknowns {
            Some(p) => p[w],
            None => 0u64,
        };
        let x2: u64 = match other_unknowns {
            Some(p) => p[w],
            None => 0u64,
        };
        let m: u64 = if w + 1 == n { last } else { u64::MAX };
        proof {
            assert(m == mask_of(len as nat, w as int));
        }
        let x_raw = x1 | x2;
        let x_out = x_raw & m;
        let o_raw = (o1 | o2) & !x_raw;
        let o_out = o_raw & m;
        proof {
            masked_word_padded(x_raw, m);
            masked_word_padded(o_raw, m);
            assert(x_out == x_raw & m);
            assert(o_out == o_raw & m);
            assert(padded_word(len as nat, w as int, o_out));
            assert(padded_word(len as nat, w as int, x_out));
        }
        out_unknowns.push(x_out);
        out_ones.push(o_out);
    }
    proof {
        assert forall|k: int| 0 <= k < words_for(len as nat) implies #[trigger] padded_word(
            len as nat,
            k,
            out_ones@[k],
        ) by {
            assert(k < n);
        }
        assert forall|k: int| 0 <= k < words_for(len as nat) implies #[trigger] padded_word(
            len as nat,
            k,
            out_unknowns@[k],
        ) by {
            assert(k < n);
        }
        assert(padded_plane(len as nat, out_ones@));
        assert(padded_plane(len as nat, out_unknowns@));
    }
    (out_ones, out_unknowns)
}

}
