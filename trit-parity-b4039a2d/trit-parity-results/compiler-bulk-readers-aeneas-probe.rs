#![forbid(unsafe_code)]

#[derive(Debug)]
pub enum TriVecError {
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

impl TriVec {
    pub fn ones(&self) -> &[u64] {
        &self.ones
    }

    pub fn unknowns(&self) -> Option<&[u64]> {
        match &self.unknowns {
            Some(planes) => Some(planes.as_slice()),
            None => None,
        }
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

    pub fn word(&self, word: usize) -> TriBit {
        self.try_word(word).unwrap_or_else(|e| panic!("{e}"))
    }
}
