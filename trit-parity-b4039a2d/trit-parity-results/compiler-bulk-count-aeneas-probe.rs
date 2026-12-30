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

    pub fn is_empty(&self) -> bool {
        self.len == 0
    }

    pub fn words(&self) -> usize {
        self.ones.len()
    }

    pub fn count_unknowns(&self) -> usize {
        if let Some(planes) = self.unknowns.as_ref() {
            let mut total = 0usize;
            let mut i = 0usize;
            while i < planes.len() {
                total += planes[i].count_ones() as usize;
                i += 1;
            }
            total
        } else {
            0
        }
    }
}
