#![forbid(unsafe_code)]
const ODD: u64 = 0xaaaa_aaaa_aaaa_aaaa;
pub(crate) fn carry_word(a: u64, b: u64) -> (u64, bool) {
    debug_assert_eq!(a & b, 0);
    let g = !a & (b ^ ODD);
    let (sum, carry) = (a | g).overflowing_add(g);
    (sum ^ ODD, carry)
}
#[repr(C)]
pub struct Output {
    pub word: u64,
    pub carry: bool,
}
pub extern "C" fn compiled_carry_word(a: u64, b: u64) -> Output {
    let (word, carry) = carry_word(a, b);
    Output { word, carry }
}
#[used]
pub static ENTRY: extern "C" fn(u64, u64) -> Output = compiled_carry_word;
