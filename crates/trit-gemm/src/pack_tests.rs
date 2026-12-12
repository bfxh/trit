use super::*;

#[test]
fn row_and_col_layouts_agree_on_dots() {
    // 3×2 的 A 与 2×2 的 B 手工算：C = [[1·1+0·0, 1·0+0·(-1)], ...]
    let a = pack_rows(1, 3, &[1, 0, -1]).expect("合法");
    let b = pack_cols(3, 1, &[1, -1, 1]).expect("合法");
    let (ap, an) = a.row_words(0);
    let (bp, bn) = b.col_words(0);
    assert_eq!(ap.len(), 1);
    assert_eq!(an.len(), 1);
    assert_eq!(bp.len(), 1);
    assert_eq!(bn.len(), 1);
    // 1·1 + 0·(-1) + (-1)·1 = 0
    let matches = ((ap[0] & bp[0]) | (an[0] & bn[0])).count_ones();
    let mismatches = ((ap[0] & bn[0]) | (an[0] & bp[0])).count_ones();
    assert_eq!(i64::from(matches) - i64::from(mismatches), 0);
}

#[test]
fn rejects_wrong_length_and_values() {
    assert_eq!(
        pack_rows(2, 2, &[0, 0, 0]),
        Err(GemmError::Shape {
            expected: 4,
            got: 3
        })
    );
    assert_eq!(pack_rows(1, 1, &[2]), Err(GemmError::Value(2)));
}

#[test]
fn padding_bits_stay_zero() {
    let packed = pack_rows(1, 65, &[1; 65]).expect("合法");
    assert_eq!(packed.words(), 2);
    // 第 2 个字的最高位（第 64 个 trit 之后）必须是 0，否则尾部会静默参与点积。
    assert_eq!(packed.pos[1] >> 1, 0);
}

#[test]
fn pack_cols_handles_wide_matrices() {
    let packed = pack_cols(1, 4, &[1, -1, 0, 1]).expect("宽矩阵列打包合法");
    assert_eq!(packed.words(), 1);
    assert_eq!(packed.col_words(0), (&[1u64][..], &[0u64][..]));
    assert_eq!(packed.col_words(1), (&[0u64][..], &[1u64][..]));
    assert_eq!(packed.col_words(2), (&[0u64][..], &[0u64][..]));
    assert_eq!(packed.col_words(3), (&[1u64][..], &[0u64][..]));
}

#[test]
fn pack_rejects_overflowing_dimensions() {
    assert!(matches!(
        pack_rows(usize::MAX, 2, &[]),
        Err(GemmError::Shape { .. })
    ));
    assert!(matches!(
        pack_cols(usize::MAX, 2, &[]),
        Err(GemmError::Shape { .. })
    ));
}
