//! 漂移门的逐特征归因测试（从 `drift.rs` 拆出）。

use trit_net::netsec::drift::{BandReading, CalibrationReport, DriftLimits, drift_check};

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

/// 一条带逐特征读数的测试输入：`(band, fpr, tpr, abstain, hist)`。
type HistEntry = (f64, f64, f64, f64, Vec<[f64; 3]>);

/// 带逐特征三值分布的报告（`hist[feature] = [F, X, T]`）。
fn report_with_hist(entries: &[HistEntry]) -> CalibrationReport {
    CalibrationReport {
        bands: entries
            .iter()
            .map(|(band, fpr, tpr, abstain, hist)| BandReading {
                band: *band,
                fpr: *fpr,
                tpr: *tpr,
                abstain: *abstain,
                feature_hist: Some(hist.clone()),
            })
            .collect(),
    }
}

fn hist(rows: &[[f64; 3]]) -> Vec<[f64; 3]> {
    rows.to_vec()
}

#[test]
fn feature_shift_turns_red() {
    // 特征 0 的 T 态占比 0.20 → 0.55（Δ +0.35 > 0.1）⇒ 红，且理由指向特征 0。
    let base = report_with_hist(&[(
        0.0,
        0.10,
        0.90,
        0.0,
        hist(&[[0.30, 0.50, 0.20], [0.20, 0.30, 0.50]]),
    )]);
    let current = report_with_hist(&[(
        0.0,
        0.10,
        0.90,
        0.0,
        hist(&[[0.05, 0.40, 0.55], [0.20, 0.30, 0.50]]),
    )]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert_eq!(verdict.feature_attribution, "ok");
    let shifts = &verdict.bands[0].feature_shifts;
    assert!(
        shifts.iter().any(|s| s.feature == 0 && s.state == "T"),
        "{verdict:?}"
    );
    assert!(
        verdict.bands[0]
            .reasons
            .iter()
            .any(|r| r.contains("特征 #0")),
        "{verdict:?}"
    );
}

#[test]
fn feature_shift_within_limit_stays_green() {
    // 三态占比各动 ≤0.05（< 0.1）⇒ 仍绿，但归因可用。
    let base = report_with_hist(&[(0.0, 0.10, 0.90, 0.0, hist(&[[0.30, 0.40, 0.30]]))]);
    let current = report_with_hist(&[(0.0, 0.10, 0.90, 0.0, hist(&[[0.33, 0.40, 0.27]]))]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "green", "{verdict:?}");
    assert_eq!(verdict.feature_attribution, "ok");
    assert!(verdict.bands[0].feature_shifts.is_empty());
}

#[test]
fn missing_feature_hist_marks_unavailable_without_red() {
    // 旧基线没有 feature_hist：只做 band 级对账，读数一致 ⇒ 绿，但归因标记不可用。
    let base = report(&[(0.0, 0.10, 0.90, 0.0)]);
    let verdict = drift_check(&base, &base, DriftLimits::default());
    assert_eq!(verdict.verdict, "green");
    assert_eq!(verdict.feature_attribution, "unavailable");
    assert!(verdict.bands[0].feature_shifts.is_empty());
}

#[test]
fn require_feature_hist_turns_red() {
    let base = report(&[(0.0, 0.10, 0.90, 0.0)]);
    let verdict = drift_check(
        &base,
        &base,
        DriftLimits {
            require_feature_hist: true,
            ..DriftLimits::default()
        },
    );
    assert_eq!(verdict.verdict, "red");
    assert!(
        verdict.structural.iter().any(|r| r.contains("逐特征读数")),
        "{verdict:?}"
    );
}

#[test]
fn feature_dim_mismatch_fails_closed() {
    // 基线 2 维、当前 1 维 ⇒ 结构红（不能悄悄只比第一个）。
    let base = report_with_hist(&[(
        0.0,
        0.10,
        0.90,
        0.0,
        hist(&[[0.3, 0.4, 0.3], [0.2, 0.3, 0.5]]),
    )]);
    let current = report_with_hist(&[(0.0, 0.10, 0.90, 0.0, hist(&[[0.3, 0.4, 0.3]]))]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert!(
        verdict.structural.iter().any(|r| r.contains("维数不一致")),
        "{verdict:?}"
    );
}

#[test]
fn feature_delta_threshold_is_configurable() {
    // Δ +0.15：默认阈值 0.1 判红；放宽到 0.2 则绿。
    let base = report_with_hist(&[(0.0, 0.10, 0.90, 0.0, hist(&[[0.30, 0.40, 0.30]]))]);
    let current = report_with_hist(&[(0.0, 0.10, 0.90, 0.0, hist(&[[0.15, 0.40, 0.45]]))]);
    let strict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(strict.verdict, "red");
    let loose = drift_check(
        &base,
        &current,
        DriftLimits {
            max_feature_delta: 0.2,
            ..DriftLimits::default()
        },
    );
    assert_eq!(loose.verdict, "green", "{loose:?}");
}
