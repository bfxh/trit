fn main() {
    let v = vec![0x11u64, 0x22u64, 0x33u64];
    let p = v.as_ptr();
    // Intentional out-of-bounds heap read at index 3 of a length-3 allocation.
    // Official Miri MUST report Undefined Behavior and abort BEFORE the print below.
    let bad = unsafe { p.add(3).read() };
    println!("UNREACHABLE_IF_UB_NOT_CAUGHT value={}", bad);
}
