#![forbid(unsafe_code)]

pub struct TriVec {
    len: usize,
    ones: Vec<u64>,
    unknowns: Option<Vec<u64>>,
}

impl TriVec {
    pub fn len(&self) -> usize {
        self.len
    }

    pub fn ones(&self) -> &[u64] {
        &self.ones
    }

    pub fn unknowns(&self) -> Option<&[u64]> {
        self.unknowns.as_deref()
    }
}

const ODD: u64 = 0xaaaa_aaaa_aaaa_aaaa;

pub fn carry_word(a: u64, b: u64) -> (u64, bool) {
    debug_assert_eq!(a & b, 0);
    let g = !a & (b ^ ODD);
    let (sum, carry) = (a | g).overflowing_add(g);
    (sum ^ ODD, carry)
}

pub fn packed(x: &TriVec) -> usize {
    let b = x.unknowns();
    let mut acc = 0usize;
    for (j, &a) in x.ones().iter().enumerate() {
        let (q, carry) = carry_word(a, b.map_or(0, |bs| bs[j]));
        // q.popcount() + carry - 64  (mod 3).
        acc = (acc + q.count_ones() as usize + usize::from(carry) + 2) % 3;
    }
    acc
}

pub fn entry(x: &TriVec) -> usize {
    packed(x)
}
