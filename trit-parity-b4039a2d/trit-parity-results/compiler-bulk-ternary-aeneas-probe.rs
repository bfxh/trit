#![forbid(unsafe_code)]
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Ternary {
    False,
    Unknown,
    True,
}

pub struct TriVec {
    len: usize,
    ones: Vec<u64>,
    unknowns: Option<Vec<u64>>,
}

impl TriVec {
    pub fn from_ternary(values: &[Ternary]) -> Self {
        let mut ones = vec![0u64; values.len().div_ceil(64)];
        let mut unknowns: Option<Vec<u64>> = None;
        for (i, &value) in values.iter().enumerate() {
            match value {
                Ternary::False => {}
                Ternary::True => ones[i / 64] |= 1u64 << (i % 64),
                Ternary::Unknown => {
                    let planes = unknowns.get_or_insert_with(|| vec![0u64; ones.len()]);
                    planes[i / 64] |= 1u64 << (i % 64);
                }
            }
        }
        Self {
            len: values.len(),
            ones,
            unknowns,
        }
    }
}
