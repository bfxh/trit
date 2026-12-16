//! 漂移门的解析与理由累积测试（从 `drift.rs` 拆出）。

use trit_net::netsec::drift::{
    BandReading, CalibrationReport, DriftLimits, drift_check, parse_report,
};

fn report(entries: &[(f64, f64, f64, f64)]) -> CalibrationReport {
    CalibrationReport {
        bands: entries
            .iter()
            .map(|(band, fpr, tpr, abstain)| BandReading {
                band: *band,
                fpr: *fpr,
                tpr: *tpr,
                abstain: *abstain,
                feature_hist: None,
            })
            .collect(),
    }
}

#[test]
fn parse_rejects_bad_json_and_non_finite_readings() {
    assert!(parse_report("not json").is_err());
    assert!(parse_report("{}").is_err(), "缺 bands 数组必须报错");
    // 读数含非有限值：JSON 里写不成 NaN，但字符串数字/缺字段会走 serde 错误；
    // 显式构造非有限值的路径由门本身对 fpr/tpr/abstain 的有限性检查兜底。
    let bad = r#"{"bands":[{"band":0.0,"fpr":"oops","tpr":0.9,"abstain":0.0}]}"#;
    assert!(parse_report(bad).is_err());
    let good = r#"{"bands":[{"band":0.0,"fpr":0.14,"tpr":0.88,"abstain":0.0}],
                    "epochs":300,"hidden":16}"#;
    let report = parse_report(good).expect("多余字段应被忽略（向前兼容）");
    assert_eq!(report.bands.len(), 1);
}

#[test]
fn mixed_reasons_accumulate_per_band() {
    // 一个 band 同时触两条理由，另一个 band 绿。
    let base = report(&[(0.0, 0.10, 0.95, 0.0), (0.2, 0.10, 0.95, 0.0)]);
    let current = report(&[(0.0, 0.30, 0.70, 0.0), (0.2, 0.10, 0.95, 0.0)]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert_eq!(verdict.bands[0].reasons.len(), 2, "{verdict:?}");
    assert!(verdict.bands[1].reasons.is_empty());
}
