#![crate_type = "lib"]
// While `it` (IterMut<'a, u64>) is still live and used later, reborrowing `s` mutably is rejected.
pub fn slice_reborrow_while_iter_live(s: &mut [u64]) -> u64 {
    let mut it = s.iter_mut();
    s[0] = 99; // E0499/E0506: cannot borrow *s as mutable because it is also borrowed as mutable
    let a = it.next().unwrap();
    *a
}
