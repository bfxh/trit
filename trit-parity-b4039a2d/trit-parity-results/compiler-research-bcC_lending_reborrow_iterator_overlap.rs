#![crate_type = "lib"]
// A reborrow-lifetime-tied lending iterator `next<'b>(&'b mut self) -> Option<&'b mut u64>` DOES prevent overlapping loans.
pub struct Lend<'a> {
    s: &'a mut [u64],
    i: usize,
}
impl<'a> Lend<'a> {
    pub fn next<'b>(&'b mut self) -> Option<&'b mut u64> {
        let i = self.i;
        if i < self.s.len() {
            self.i += 1;
            Some(&mut self.s[i])
        } else {
            None
        }
    }
}
pub fn overlap_rejected(s: &mut [u64]) -> u64 {
    let mut it = Lend { s, i: 0 };
    let a = it.next().unwrap();
    let b = it.next().unwrap(); // expect E0499 on `it` reborrow
    *a + *b
}
