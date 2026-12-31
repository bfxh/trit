//! `trit-ops::gemv` 的代码级锚点：把阈值常量、每行存储尺寸、tryte 块编码、
//! 自动选核与非法内核 panic、拆表 `% 9` / `/ 9` 与预计算映射的逐位一致性
//! 同 `GemvSpec` / `GemvRefines` 模型对拍。

use std::panic::{AssertUnwindSafe, catch_unwind};

use trit_ops::Trit;
use trit_ops::gemv::{
    AUTO_LUT_MAX_THREADS, AUTO_LUT_ROWS, Kernel, LUT_SPLIT_ROWS, SPLIT_HIGH_STATES,
    SPLIT_LOW_STATES, SPLIT_STATES, TernaryMatrix, TryteMatrix,
};
use trit_ops::pack::{TRITS_PER_BYTE, TRITS_PER_WORD, TRYTE_STATES};

fn make(rows: usize, cols: usize) -> Vec<Vec<Trit>> {
    (0..rows)
        .map(|r| {
            (0..cols)
                .map(|c| Trit::new(((r * 31 + c * 17 + 5) % 3) as i8 - 1).unwrap())
                .collect()
        })
        .collect()
}

fn reference(rows: &[Vec<Trit>], x: &[f32]) -> Vec<f32> {
    rows.iter()
        .map(|row| row.iter().zip(x).map(|(t, v)| t.get() as f32 * v).sum())
        .collect()
}

fn close(a: &[f32], b: &[f32]) -> bool {
    a.len() == b.len()
        && a.iter()
            .zip(b)
            .all(|(x, y)| (x - y).abs() <= 1e-3 * (1.0 + y.abs()))
}

#[test]
fn gemv_constants_and_shapes_refine_model() {
    assert_eq!(AUTO_LUT_ROWS, 65_536);
    assert_eq!(AUTO_LUT_MAX_THREADS, 8);
    assert_eq!(SPLIT_LOW_STATES, 9);
    assert_eq!(SPLIT_HIGH_STATES, 27);
    assert_eq!(SPLIT_STATES, SPLIT_LOW_STATES + SPLIT_HIGH_STATES);
    assert_eq!(SPLIT_STATES, 36);
    assert_eq!(LUT_SPLIT_ROWS, 2048);
    assert_eq!(TRYTE_STATES, 243);
    assert_eq!(3usize.pow(TRITS_PER_BYTE as u32), TRYTE_STATES);
    assert_eq!(TRITS_PER_WORD, 64);

    let rows64 = make(2, 64);
    let rail = TernaryMatrix::from_rows(&rows64, 64);
    assert_eq!(rail.rows(), 2);
    assert_eq!(rail.cols(), 64);
    assert_eq!(rail.blocks_per_row(), 1);
    assert_eq!(rail.bytes(), 32);
    assert_eq!(rail.row_trits(0), rows64[0]);
    assert_eq!(rail.row_trits(1), rows64[1]);

    let rows65 = make(2, 65);
    let rail65 = TernaryMatrix::from_rows(&rows65, 65);
    assert_eq!(rail65.blocks_per_row(), 2);
    assert_eq!(rail65.bytes(), 64);
    assert_eq!(rail65.row_trits(1), rows65[1]);

    let tryte5 = TryteMatrix::from_rows(&make(2, 5), 5);
    assert_eq!(tryte5.rows(), 2);
    assert_eq!(tryte5.cols(), 5);
    assert_eq!(tryte5.bytes(), 2);
    let tryte7 = TryteMatrix::from_rows(&make(2, 7), 7);
    assert_eq!(
        tryte7.bytes(),
        4,
        "cols=7 时每行 2 字节（尾部 2 trit 仍编码）"
    );
}

#[test]
fn gemv_dispatch_and_split_tables_refine_model() {
    let trits = make(3, 7);
    let x: Vec<f32> = (0..7).map(|i| (i as f32 - 3.0) * 0.25).collect();
    let expected = reference(&trits, &x);

    let rail = TernaryMatrix::from_rows(&trits, 7);
    let mut scalar = vec![0.0f32; 3];
    let mut mask = vec![0.0f32; 3];
    let mut auto = vec![0.0f32; 3];
    rail.gemv(&x, &mut scalar, Kernel::Scalar);
    rail.gemv(&x, &mut mask, Kernel::Mask);
    rail.gemv(&x, &mut auto, Kernel::Auto);
    assert!(close(&scalar, &expected));
    assert!(close(&mask, &expected));
    assert_eq!(auto, mask, "TernaryMatrix::Auto 必须等价于 Mask");

    let rail_lut = catch_unwind(AssertUnwindSafe(|| {
        let mut out = vec![0.0f32; 3];
        rail.gemv(&x, &mut out, Kernel::Lut);
    }));
    assert!(rail_lut.is_err(), "TernaryMatrix::gemv(Lut) 必须 panic");

    let trytes = TryteMatrix::from_rows(&trits, 7);
    let mut lut = vec![0.0f32; 3];
    let mut tryte_auto = vec![0.0f32; 3];
    trytes.gemv_with(&x, &mut lut, Kernel::Lut);
    trytes.gemv_with(&x, &mut tryte_auto, Kernel::Auto);
    assert!(close(&lut, &expected));
    assert_eq!(lut, tryte_auto, "TryteMatrix::Auto 必须等于 Lut");

    for kernel in [Kernel::Scalar, Kernel::Mask] {
        let rejected = catch_unwind(AssertUnwindSafe(|| {
            let mut out = vec![0.0f32; 3];
            trytes.gemv_with(&x, &mut out, kernel);
        }));
        assert!(rejected.is_err(), "TryteMatrix 必须拒绝 {kernel:?}");
    }

    let whole_tables = trytes.build_tables(&x);
    assert_eq!(whole_tables.len(), 2 * TRYTE_STATES);
    let split_tables = trytes.build_tables_split(&x);
    assert_eq!(split_tables.len(), 2 * SPLIT_STATES);

    let mut whole = vec![0.0f32; 3];
    trytes.gemv(&x, &mut whole);
    let mut with_whole = vec![0.0f32; 3];
    trytes.gemv_with_tables(&whole_tables, &mut with_whole);
    assert_eq!(whole, with_whole);

    let mut divmod_out = vec![0.0f32; 3];
    let mut map_out = vec![0.0f32; 3];
    trytes.gemv_with_split_tables(&split_tables, &mut divmod_out);
    trytes.gemv_with_split_tables_map(&split_tables, &mut map_out);
    assert_eq!(divmod_out, map_out, "拆表两条查表路径必须逐位一致");
    assert!(close(&divmod_out, &expected));

    let mut auto_split = vec![0.0f32; 3];
    trytes.gemv_auto(&x, &mut auto_split);
    assert_eq!(auto_split, map_out, "rows < LUT_SPLIT_ROWS 必须走拆表+映射");

    let large = TryteMatrix::from_rows(&vec![vec![Trit::POS; 5]; 2048], 5);
    let mut large_out = vec![0.0f32; 2048];
    large.gemv_auto(&[1.0; 5], &mut large_out);
    assert!(large_out.iter().all(|&v| v == 5.0));
}
