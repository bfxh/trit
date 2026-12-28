//! `trit-ops::shape` 的代码级锚点：把 `gemv_*` 入口形状守卫与
//! `arg_usize` / `arg_pair` / `check_bench_args` 的真实 Rust 行为与
//! `ShapeSpec` / `ShapeRefines` 模型对拍。

use std::panic::{AssertUnwindSafe, catch_unwind};

use trit_ops::bench::{gemv_f32, gemv_q4};
use trit_ops::shape::{MAX_CELLS, MAX_DIM, arg_pair, arg_usize, check_bench_args};

#[test]
fn shape_guards_refine_model() {
    let w = vec![0.0f32; 6];
    let x = vec![0.0f32; 3];
    let mut out = vec![0.0f32; 2];
    gemv_f32(&w, 2, 3, &x, &mut out);

    let q4_w = vec![0u8; 2 * 18];
    let q4_x = vec![0.0f32; 32];
    let mut q4_out = vec![0.0f32; 2];
    gemv_q4(&q4_w, 2, 32, &q4_x, &mut q4_out);

    let bad_out = catch_unwind(AssertUnwindSafe(|| {
        let mut wrong = vec![0.0f32; 1];
        gemv_f32(&[0.0; 6], 2, 3, &[0.0; 3], &mut wrong);
    }));
    assert!(bad_out.is_err(), "out_len != rows 必须 panic");

    let bad_act = catch_unwind(AssertUnwindSafe(|| {
        let mut out = vec![0.0f32; 2];
        gemv_f32(&[0.0; 6], 2, 3, &[0.0; 2], &mut out);
    }));
    assert!(bad_act.is_err(), "activation_len != cols 必须 panic");

    let overflow = catch_unwind(AssertUnwindSafe(|| {
        let mut out = vec![0.0f32; 1];
        gemv_f32(&[0.0; 1], usize::MAX, 2, &[0.0; 1], &mut out);
    }));
    assert!(overflow.is_err(), "rows*cols 溢出必须 panic");

    let bad_q4_cols = catch_unwind(AssertUnwindSafe(|| {
        let mut out = vec![0.0f32; 1];
        gemv_q4(&[0u8; 18], 1, 31, &[0.0; 31], &mut out);
    }));
    assert!(bad_q4_cols.is_err(), "cols 非 32 倍数必须 panic");

    let bad_q4_weight = catch_unwind(AssertUnwindSafe(|| {
        let mut out = vec![0.0f32; 2];
        gemv_q4(&[0u8; 35], 2, 32, &[0.0; 32], &mut out);
    }));
    assert!(bad_q4_weight.is_err(), "Q4_0 权重长度不匹配必须 panic");
}

#[test]
fn bench_args_refine_model() {
    let args = |items: &[&str]| items.iter().map(|s| s.to_string()).collect::<Vec<_>>();

    assert!(check_bench_args(&args(&[])).is_ok());
    assert!(check_bench_args(&args(&["--rows", "65536"])).is_ok());
    assert!(check_bench_args(&args(&["--cols", "65536"])).is_ok());
    assert!(check_bench_args(&args(&["--cols", "65537"])).is_err());
    assert!(check_bench_args(&args(&["--rows", "65537"])).is_err());
    assert!(
        check_bench_args(&args(&["--rows", "4096", "--cols", "2048"])).is_ok(),
        "4096*2048 == MAX_CELLS"
    );
    assert!(
        check_bench_args(&args(&["--rows", "4096", "--cols", "2049"])).is_err(),
        "乘积超过 MAX_CELLS 必须拒绝"
    );
    assert_eq!(MAX_DIM, 65_536);
    assert_eq!(MAX_CELLS, 8_388_608);

    let repeated = args(&["--rows", "1", "--rows", "70000", "--cols", "1"]);
    assert_eq!(arg_usize(&repeated, "--rows"), Some(1));
    assert!(check_bench_args(&repeated).is_ok(), "只检查首次出现的选项");
    assert_eq!(arg_usize(&args(&["--rows"]), "--rows"), None);
    assert_eq!(arg_usize(&args(&["--rows", "x"]), "--rows"), None);
    assert_eq!(arg_usize(&args(&["--rows", " 5"]), "--rows"), None);

    let pair = args(&["--pair", "a", "b", "--pair", "c", "d"]);
    assert_eq!(arg_pair(&pair, "--pair"), Some(("a", "b")));
    assert_eq!(arg_pair(&args(&["--pair", "a"]), "--pair"), None);
    assert_eq!(arg_pair(&args(&[]), "--pair"), None);
}

#[test]
fn shape_lexical_boundaries_match_rust_parser() {
    let args = |items: &[&str]| items.iter().map(|s| s.to_string()).collect::<Vec<_>>();
    // Rust 的 usize 解析接受前导 `+`，模型把词法细节明确留给本锚点。
    assert_eq!(arg_usize(&args(&["--rows", "+5"]), "--rows"), Some(5));
    assert!(check_bench_args(&args(&["--rows", "+5"])).is_ok());
    assert_eq!(arg_usize(&args(&["--rows", "-1"]), "--rows"), None);
}
