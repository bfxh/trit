#![forbid(unsafe_code)]
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Ternary {
    False,
    Unknown,
    True,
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

pub struct TriVec {
    len: usize,
    ones: Vec<u64>,
    unknowns: Option<Vec<u64>>,
}

impl TriVec {
    pub fn try_set(&mut self, i: usize, value: Ternary) -> Result<(), TriVecError> {
        if i >= self.len {
            return Err(TriVecError::IndexOutOfRange {
                index: i,
                len: self.len,
            });
        }
        let word = i / 64;
        let bit = 1u64 << (i % 64);
        let mut cleared_last_unknown = false;
        match value {
            Ternary::False => {
                self.ones[word] &= !bit;
                if let Some(planes) = &mut self.unknowns {
                    planes[word] &= !bit;
                    cleared_last_unknown = planes.iter().all(|w| *w == 0);
                }
            }
            Ternary::True => {
                self.ones[word] |= bit;
                if let Some(planes) = &mut self.unknowns {
                    planes[word] &= !bit;
                    cleared_last_unknown = planes.iter().all(|w| *w == 0);
                }
            }
            Ternary::Unknown => {
                let planes = self
                    .unknowns
                    .get_or_insert_with(|| vec![0u64; self.ones.len()]);
                planes[word] |= bit;
                self.ones[word] &= !bit;
            }
        }
        if cleared_last_unknown {
            self.unknowns = None;
        }
        Ok(())
    }

    pub fn set(&mut self, i: usize, value: Ternary) {
        self.try_set(i, value).unwrap_or_else(|e| panic!("{e}"));
    }
}
