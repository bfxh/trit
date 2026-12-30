//! 漂移门的测试：绿路径、三个方向的变红、fail-closed（缺 band / 多 band /
//! 阈值非法）。逐特征归因见 `drift_features.rs`，解析见 `drift_parse.rs`。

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

#[test]
fn identical_readings_are_green() {
    let base = report(&[(0.0, 0.14, 0.88, 0.0), (0.2, 0.14, 0.94, 0.14)]);
    let verdict = drift_check(&base, &base, DriftLimits::default());
    assert_eq!(verdict.verdict, "green");
    assert!(verdict.structural.is_empty());
    assert!(verdict.bands.iter().all(|band| band.reasons.is_empty()));
    // Δ 全为零。
    assert!(
        verdict
            .bands
            .iter()
            .all(|band| band.dfpr == 0.0 && band.dtpr == 0.0 && band.dabstain == 0.0)
    );
}

#[test]
fn small_drift_within_limits_stays_green() {
    let base = report(&[(0.2, 0.14, 0.94, 0.14)]);
    let current = report(&[(0.2, 0.20, 0.90, 0.30)]);
    // FPR +0.06 ≤ 0.1、TPR −0.04 ≤ 0.1、弃权 +0.16 ≤ 0.2 ⇒ 仍在容差内。
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "green", "{verdict:?}");
}

#[test]
fn fpr_rise_turns_red() {
    let base = report(&[(0.0, 0.14, 0.88, 0.0)]);
    let current = report(&[(0.0, 0.30, 0.88, 0.0)]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert!(verdict.bands[0].reasons[0].contains("FPR"), "{verdict:?}");
}

#[test]
fn tpr_drop_turns_red() {
    let base = report(&[(0.0, 0.14, 0.94, 0.0)]);
    let current = report(&[(0.0, 0.14, 0.70, 0.0)]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert!(verdict.bands[0].reasons[0].contains("TPR"), "{verdict:?}");
}

#[test]
fn abstain_surge_turns_red() {
    let base = report(&[(0.0, 0.14, 0.88, 0.10)]);
    let current = report(&[(0.0, 0.14, 0.88, 0.50)]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert!(verdict.bands[0].reasons[0].contains("弃权"), "{verdict:?}");
}

#[test]
fn missing_band_fails_closed() {
    let base = report(&[(0.0, 0.14, 0.88, 0.0), (0.2, 0.14, 0.94, 0.14)]);
    let current = report(&[(0.0, 0.14, 0.88, 0.0)]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert!(verdict.structural[0].contains("缺失"), "{verdict:?}");
}

#[test]
fn extra_band_is_config_drift_and_red() {
    let base = report(&[(0.0, 0.14, 0.88, 0.0)]);
    let current = report(&[(0.0, 0.14, 0.88, 0.0), (0.5, 0.10, 0.99, 0.0)]);
    let verdict = drift_check(&base, &current, DriftLimits::default());
    assert_eq!(verdict.verdict, "red");
    assert!(verdict.structural[0].contains("没有的 band"), "{verdict:?}");
}

#[test]
fn negative_limits_are_refused() {
    let base = report(&[(0.0, 0.14, 0.88, 0.0)]);
    let verdict = drift_check(
        &base,
        &base,
        DriftLimits {
            max_fpr_delta: -0.1,
            ..DriftLimits::default()
        },
    );
    assert_eq!(verdict.verdict, "red");
    assert!(verdict.structural[0].contains("阈值"), "{verdict:?}");
    // NaN 阈值同理。
    let verdict = drift_check(
        &base,
        &base,
        DriftLimits {
            max_tpr_delta: f64::NAN,
            ..DriftLimits::default()
        },
    );
    assert_eq!(verdict.verdict, "red");
}
