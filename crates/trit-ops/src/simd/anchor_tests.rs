//! `MASK_LUT` 的 Lean 模型锚点（从 `simd.rs` 移出，避免抬高既有模块预算 cap）。
use super::MASK_LUT;

#[test]
fn mask_lut_refines_model() {
    for (b, row) in MASK_LUT.iter().enumerate() {
        for (k, &got) in row.iter().enumerate() {
            let expected = if (b >> k) & 1 == 1 { -1 } else { 0 };
            assert_eq!(got, expected, "MASK_LUT[{b}][{k}]");
        }
    }
}
