//! `trit-ops::quant`（`quant.rs`）的代码级锚点：把 `quantize_with_report`
//! 的累加循环、误差报告与退化回退与 `QuantSpec` / `QuantRefines` 的整数模型对拍。

use trit_ops::quant::{Scheme, quantize_with_report};

#[test]
fn quant_report_refines_model() {
    let values = [2.0f32, 1.0, 0.0, -1.0, -2.0];
    let (trits, scale, report) = quantize_with_report(&values, Scheme::AbsMax).expect("有限输入");
    assert_eq!(scale, 2.0);
    assert_eq!(
        trits.iter().map(|t| t.get()).collect::<Vec<_>>(),
        vec![1, 1, 0, -1, -1]
    );

    // 对应整数模型 scale=2：残差平方和 2、原值平方和 10、零计数 1。
    let (err, norm) = (2.0f64, 10.0f64);
    assert!((report.rel_err * report.rel_err - err / norm).abs() < 1e-12);
    assert!((report.zero_ratio - 1.0 / 5.0).abs() < 1e-12);
}

#[test]
fn quant_report_fallbacks_match_model() {
    let (trits, scale, report) = quantize_with_report(&[], Scheme::AbsMax).expect("空输入");
    assert!(trits.is_empty());
    assert!(scale > 0.0);
    assert_eq!(report.rel_err, 0.0);
    assert_eq!(report.zero_ratio, 0.0);

    let (trits, scale, report) =
        quantize_with_report(&[0.0, 0.0], Scheme::AbsMax).expect("全零输入");
    assert_eq!(
        trits.iter().map(|t| t.get()).collect::<Vec<_>>(),
        vec![0, 0]
    );
    assert_eq!(scale, 1e-8);
    assert_eq!(report.rel_err, 0.0);
    assert_eq!(report.zero_ratio, 1.0);

    let values = [0.5f32, 0.0, -0.5];
    let (trits, _, report) = quantize_with_report(&values, Scheme::AbsMax).expect("有限输入");
    let zeros = trits.iter().filter(|t| t.get() == 0).count();
    assert_eq!(zeros, 1);
    assert!((report.zero_ratio - 1.0 / 3.0).abs() < 1e-12);
}
