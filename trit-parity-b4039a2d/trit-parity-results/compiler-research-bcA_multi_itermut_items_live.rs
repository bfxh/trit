#![crate_type = "lib"]
// std slice::IterMut::next signature is `fn next(&mut self) -> Option<&'a mut T>` (lifetime 'a of slice),
// so holding multiple disjoint element &mut loans from one IterMut IS accepted by rustc borrowck.
pub fn multi_itermut_items(s: &mut [u64]) -> u64 {
    let mut it = s.iter_mut();
    let a: &mut u64 = it.next().unwrap();
    let b: &mut u64 = it.next().unwrap();
    *a += 1;
    *b += 2;
    *a + *b
}
