//! 第九轮红队回归 R35–R39：直接尺寸构造入口的面积溢出、分配上限与先分配后校验。

use trit_wspace::residual::LowRankResidual;
use trit_wspace::safetensors::{TensorOut, write_tensors};
use trit_wspace::{Layer, Net};

const OVERFLOW_COLS: usize = usize::MAX / 2 + 1;

#[test]
fn r35_residual_build_checks_area_before_shape_and_allocation() {
    let error = LowRankResidual::build(&[], 2, OVERFLOW_COLS, &[], &[], 1, 1)
        .expect_err("rows*cols 溢出必须在残差构造处拒绝");
    assert!(error.to_string().contains("面积溢出"), "{error}");
}

#[test]
fn r36_safetensors_write_tensors_checks_area_before_shape() {
    let tensor = TensorOut {
        name: "t",
        rows: 2,
        cols: OVERFLOW_COLS,
        vector: false,
        values: &[],
    };
    let error = write_tensors("unused-round9.safetensors", &[tensor])
        .expect_err("rows*cols 溢出必须拒绝，不能 panic 或回绕");
    assert!(error.to_string().contains("面积溢出"), "{error}");
}

#[test]
fn r37_layer_from_f32_checks_area_before_shape() {
    let error = Layer::from_f32(2, OVERFLOW_COLS, &[], &[0.0, 0.0])
        .expect_err("rows*cols 溢出必须在三值化前拒绝");
    assert!(error.to_string().contains("面积溢出"), "{error}");
}

#[test]
fn r38_allocating_constructors_cap_direct_dimensions() {
    let error = Layer::new(usize::MAX, 1, &[], &[])
        .expect_err("bias 长度不匹配时不能先按 rows 分配默认 scale");
    assert!(error.to_string().contains("trits"), "{error}");
    let error = Layer::zeros(usize::MAX, 1).expect_err("直接尺寸构造必须拒绝超大分配");
    assert!(error.to_string().contains("分配上限"), "{error}");
    let error = Net::zeros(&[1, 1 << 25]).expect_err("Net::zeros 必须拒绝超大分配");
    assert!(error.to_string().contains("分配上限"), "{error}");
    let error = Net::random(&[1, 1 << 25], 1).expect_err("Net::random 必须拒绝超大分配");
    assert!(error.to_string().contains("分配上限"), "{error}");
    assert_eq!(
        Layer::new(2, 2, &[0; 4], &[0; 2]).expect("合法层").rows(),
        2
    );
    assert_eq!(Net::zeros(&[2, 2]).expect("合法零网").input_dim(), 2);
}

#[test]
fn r39_net_random_checks_area_before_capacity() {
    let error = Net::random(&[2, usize::MAX], 1).expect_err("rows*cols 溢出必须在预留容量前拒绝");
    assert!(error.to_string().contains("面积溢出"), "{error}");
    let net = Net::random(&[2, 3, 2], 9).expect("正常规模仍可建网");
    assert_eq!(net.arch(), vec![2, 3, 2]);
}
