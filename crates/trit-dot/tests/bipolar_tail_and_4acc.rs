//! 回归测试：PackedBipolar::from_words 尾部补 1 规范化与 float_dot_4acc 不等长切片对齐。

use trit_dot::{PackedBipolar, bipolar_dot, float_dot, float_dot_4acc, pack_bipolar};

#[test]
fn from_words_normalizes_tail_padding_bits_to_one() {
    let a = pack_bipolar(&[1, -1]);
    // 尾部填充位全为 0 的裸字构造，应与 pack_bipolar 对齐得到点积 2（而非 -122）。
    let b = PackedBipolar::from_words(vec![0b01], 2).expect("字数对齐");
    assert_eq!(b.words()[0], a.words()[0]);
    assert_eq!(bipolar_dot(&a, &b).expect("同长度"), 2);

    // 恰好 64 位整数倍时不得改动有效位。
    let exact = PackedBipolar::from_words(vec![0u64], 64).expect("64 位对齐");
    assert_eq!(exact.words()[0], 0);
}

#[test]
fn float_dot_4acc_matches_float_dot_on_mismatched_lengths() {
    let a = [1.0f32, 2.0, 3.0, 4.0, 100.0];
    let b = [1.0f32, 2.0, 3.0];
    assert!((float_dot_4acc(&a, &b) - float_dot(&a, &b)).abs() < 1e-6);

    let c = [1.0f32; 8];
    let d = [1.0f32; 5];
    assert!((float_dot_4acc(&c, &d) - float_dot(&c, &d)).abs() < 1e-6);
}
