#![forbid(unsafe_code)]

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Ternary {
    False,
    Unknown,
    True,
}

impl Ternary {
    fn is_true(self) -> bool {
        matches!(self, Ternary::True)
    }
}

#[derive(Debug)]
pub enum TriVecError {
    PlaneTooSmall { len: usize, need: usize, actual: usize },
    IndexOutOfRange { index: usize, len: usize },
    WordOutOfRange { word: usize, words: usize },
}

impl core::fmt::Display for TriVecError {
    fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
        f.write_str("TriVecError")
    }
}

pub struct BitPlane(pub u64);

pub struct TriBit {
    pub ones: BitPlane,
    pub unknowns: BitPlane,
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

    pub fn from_binary(ones: Vec<u64>, len: usize) -> Self {
        Self::try_from_binary(ones, len).unwrap_or_else(|e| panic!("{e}"))
    }

    pub fn is_binary(&self) -> bool {
        self.unknowns
            .as_ref()
            .is_none_or(|planes| planes.iter().all(|&w| w == 0))
    }

    pub fn try_get(&self, i: usize) -> Result<Ternary, TriVecError> {
        if i >= self.len {
            return Err(TriVecError::IndexOutOfRange {
                index: i,
                len: self.len,
            });
        }
        let ones = (self.ones[i / 64] >> (i % 64)) & 1;
        let unknowns = self
            .unknowns
            .as_ref()
            .map_or(0, |planes| (planes[i / 64] >> (i % 64)) & 1);
        Ok(match (ones, unknowns) {
            (1, 0) => Ternary::True,
            (0, 1) => Ternary::Unknown,
            _ => Ternary::False,
        })
    }

    pub fn get(&self, i: usize) -> Ternary {
        self.try_get(i).unwrap_or_else(|e| panic!("{e}"))
    }

    pub fn try_word(&self, word: usize) -> Result<TriBit, TriVecError> {
        if word >= self.ones.len() {
            return Err(TriVecError::WordOutOfRange {
                word,
                words: self.ones.len(),
            });
        }
        Ok(TriBit {
            ones: BitPlane(self.ones[word]),
            unknowns: BitPlane(
                self.unknowns.as_ref().map_or(0, |planes| planes[word]),
            ),
        })
    }

    pub fn to_bools(&self) -> Option<Vec<bool>> {
        if !self.is_binary() {
            return None;
        }
        let mut out = Vec::with_capacity(self.len);
        for i in 0..self.len {
            out.push(self.get(i).is_true());
        }
        Some(out)
    }

    pub fn replace_unknowns(&mut self, planes: Vec<u64>) {
        if planes.iter().all(|&w| w == 0) {
            self.unknowns = None;
        } else {
            self.unknowns = Some(planes);
        }
    }

}
