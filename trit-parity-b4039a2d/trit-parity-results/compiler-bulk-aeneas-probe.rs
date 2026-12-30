#![forbid(unsafe_code)]
#[derive(Debug)]
pub enum TriVecError {
    PlaneTooSmall { len: usize, need: usize, actual: usize },
    IndexOutOfRange { index: usize, len: usize },
    WordOutOfRange { word: usize, words: usize },
}

pub struct TriVec {
    len: usize,
    ones: Vec<u64>,
    unknowns: Option<Vec<u64>>,
}

fn last_mask(len: usize) -> u64 {
    match len % 64 {
        0 => u64::MAX,
        r => (1u64 << r) - 1,
    }
}

impl TriVec {
    pub fn try_from_binary(mut ones: Vec<u64>, len: usize) -> Result<Self, TriVecError> {
        let need = len.div_ceil(64);
        if ones.len() < need {
            return Err(TriVecError::PlaneTooSmall {
                len,
                need,
                actual: ones.len(),
            });
        }
        ones.truncate(need);
        if let Some(last) = ones.last_mut() {
            *last &= last_mask(len);
        }
        Ok(Self {
            len,
            ones,
            unknowns: None,
        })
    }

    pub fn from_bools(bits: &[bool]) -> Self {
        let mut ones = vec![0u64; bits.len().div_ceil(64)];
        for (i, &bit) in bits.iter().enumerate() {
            if bit {
                ones[i / 64] |= 1u64 << (i % 64);
            }
        }
        Self {
            len: bits.len(),
            ones,
            unknowns: None,
        }
    }

    pub fn get(&self, i: usize) -> bool {
        (self.ones[i / 64] & (1u64 << (i % 64))) != 0
    }
}
