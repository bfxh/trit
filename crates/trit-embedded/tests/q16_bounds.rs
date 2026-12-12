//! 回归测试：Q16.16 查表不因 i32 中间饱和或 i32::MIN 取负出错，且形状乘法溢出返回错误。

use trit_embedded::{Error, Shape, build_tables_q16, gemv_q16, pack_rows_i8};

fn run_q16(rows: usize, cols: usize, weights: &[i8], x: &[i32]) -> Vec<i32> {
    let shape = Shape::new(rows, cols).expect("合法形状");
    let mut packed = vec![0u8; shape.weights_len()];
    pack_rows_i8(weights, &shape, &mut packed).expect("打包成功");
    let mut tables = vec![0i32; shape.table_len()];
    build_tables_q16(&shape, x, &mut tables).expect("建表成功");
    let mut out = vec![0i32; shape.rows()];
    gemv_q16(&shape, &packed, &tables, &mut out).expect("GEMV 成功");
    out
}

#[test]
fn q16_handles_i32_min_without_overflow_panic() {
    assert_eq!(run_q16(1, 1, &[0], &[i32::MIN]), vec![0]);
    assert_eq!(run_q16(1, 1, &[1], &[i32::MIN]), vec![i32::MIN]);
    assert_eq!(run_q16(1, 1, &[-1], &[i32::MIN]), vec![i32::MAX]);
}

#[test]
fn q16_avoids_intermediate_saturation_error() {
    // |x| > i32::MAX / 2 时，旧实现 xi.saturating_mul(2) 会截断出 57% 误差。
    assert_eq!(run_q16(1, 1, &[1], &[1_500_000_000]), vec![1_500_000_000]);
    assert_eq!(run_q16(1, 1, &[-1], &[1_500_000_000]), vec![-1_500_000_000]);

    // 5 项和超出 i32::MAX 时，全 0 权重的结果仍必须精确为 0。
    let big_x = [600_000_000, 600_000_000, 600_000_000, 600_000_000, 0];
    assert_eq!(run_q16(1, 5, &[0, 0, 0, 0, 0], &big_x), vec![0]);
    assert_eq!(run_q16(1, 5, &[1, -1, 1, -1, 0], &big_x), vec![0]);
}

#[test]
fn pack_rejects_overflowing_shape_dimensions() {
    let huge = Shape::new(usize::MAX, 2).expect("非零维度");
    let mut out = [];
    assert!(matches!(
        pack_rows_i8(&[], &huge, &mut out),
        Err(Error::InputLen { .. })
    ));
}
