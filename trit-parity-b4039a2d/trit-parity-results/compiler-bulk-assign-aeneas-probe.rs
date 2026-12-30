#![forbid(unsafe_code)]

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Algebra {
    Kleene,
    Lukasiewicz,
    Bochvar,
}

pub struct ShapeError {
    pub left: usize,
    pub right: usize,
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

fn mask_of(word: usize, len: usize, last: u64) -> u64 {
    let words = len.div_ceil(64);
    if word + 1 == words { last } else { u64::MAX }
}

impl TriVec {
    fn replace_unknowns(&mut self, planes: Vec<u64>) {
        if planes.iter().all(|&w| w == 0) {
            self.unknowns = None;
        } else {
            self.unknowns = Some(planes);
        }
    }

    fn check_shape(&self, other: &Self) -> Result<(), ShapeError> {
        if self.len == other.len {
            Ok(())
        } else {
            Err(ShapeError {
                left: self.len,
                right: other.len,
            })
        }
    }

    pub fn and_assign(&mut self, other: &Self, alg: Algebra) -> Result<(), ShapeError> {
        self.check_shape(other)?;
        let mask = last_mask(self.len);
        let both_binary = self.unknowns.is_none() && other.unknowns.is_none();
        let mut new_unknowns = if both_binary {
            None
        } else {
            Some(Vec::with_capacity(self.ones.len()))
        };
        for w in 0..self.ones.len() {
            let o1 = self.ones[w];
            let o2 = other.ones[w];
            let x1 = self.unknowns.as_ref().map_or(0, |p| p[w]);
            let x2 = other.unknowns.as_ref().map_or(0, |p| p[w]);
            let m = mask_of(w, self.len, mask);
            match alg {
                Algebra::Bochvar => {
                    let x_out = (x1 | x2) & m;
                    self.ones[w] = (o1 & o2) & !x_out & m;
                    if let Some(planes) = &mut new_unknowns {
                        planes.push(x_out);
                    }
                }
                Algebra::Kleene | Algebra::Lukasiewicz => {
                    let f1 = !o1 & !x1;
                    let f2 = !o2 & !x2;
                    let o_out = (o1 & o2) & m;
                    let f_out = (f1 | f2) & m;
                    self.ones[w] = o_out;
                    if let Some(planes) = &mut new_unknowns {
                        planes.push(!(o_out | f_out) & m);
                    }
                }
            }
        }
        match new_unknowns {
            Some(planes) => self.replace_unknowns(planes),
            None => self.unknowns = None,
        }
        Ok(())
    }

    pub fn or_assign(&mut self, other: &Self, alg: Algebra) -> Result<(), ShapeError> {
        self.check_shape(other)?;
        let mask = last_mask(self.len);
        let both_binary = self.unknowns.is_none() && other.unknowns.is_none();
        let mut new_unknowns = if both_binary {
            None
        } else {
            Some(Vec::with_capacity(self.ones.len()))
        };
        for w in 0..self.ones.len() {
            let o1 = self.ones[w];
            let o2 = other.ones[w];
            let x1 = self.unknowns.as_ref().map_or(0, |p| p[w]);
            let x2 = other.unknowns.as_ref().map_or(0, |p| p[w]);
            let m = mask_of(w, self.len, mask);
            match alg {
                Algebra::Bochvar => {
                    let x_out = (x1 | x2) & m;
                    self.ones[w] = (o1 | o2) & !x_out & m;
                    if let Some(planes) = &mut new_unknowns {
                        planes.push(x_out);
                    }
                }
                Algebra::Kleene | Algebra::Lukasiewicz => {
                    let f1 = !o1 & !x1;
                    let f2 = !o2 & !x2;
                    let o_out = (o1 | o2) & m;
                    let f_out = (f1 & f2) & m;
                    self.ones[w] = o_out;
                    if let Some(planes) = &mut new_unknowns {
                        planes.push(!(o_out | f_out) & m);
                    }
                }
            }
        }
        match new_unknowns {
            Some(planes) => self.replace_unknowns(planes),
            None => self.unknowns = None,
        }
        Ok(())
    }
}
