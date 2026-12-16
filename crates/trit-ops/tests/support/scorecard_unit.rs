//! 成绩单的判定面：中位数口径、倍率挑选、半 IQR、日历换算、参数取值。
//!
//! 这些测试同时是 `scripts/mutants/trit-ops.json` 里那几条变异的杀手——
//! 改坏任何一处口径，这里就红。

use super::fingerprint::civil_from_days;
use super::*;

fn m(name: &str, ns: f64, bytes_per_weight: f64) -> Measurement {
    Measurement {
        name: name.to_string(),
        ns,
        gmac_s: 1.0 / ns,
        gbs: bytes_per_weight / ns,
        bytes_per_weight,
        max_err: 0.0,
    }
}

#[test]
fn median_ignores_outlier_round_and_recomputes_rates() {
    // 三轮里中间那轮是毛刺：中位数必须取到 2.0 ns，不是 1.0（最快）也不是 9.0（最慢）。
    let hist = vec![
        vec![m("f32", 1.0, 4.0), m("trit", 4.0, 0.25)],
        vec![m("f32", 9.0, 4.0), m("trit", 2.0, 0.25)],
        vec![m("f32", 2.0, 4.0), m("trit", 3.0, 0.25)],
    ];
    let med = median_from(&hist, 100.0);
    assert!((med[0].ns - 2.0).abs() < 1e-9, "中位数取错：{}", med[0].ns);
    assert!((med[0].gmac_s - 50.0).abs() < 1e-9);
    // 带宽必须乘字节/权重：100 MAC × 4 B / 2 ns = 200 GB/s。
    assert!(
        (med[0].gbs - 200.0).abs() < 1e-9,
        "带宽没乘字节/权重：{}",
        med[0].gbs
    );
    assert!(
        (med[1].gbs - 100.0 * 0.25 / 3.0).abs() < 1e-9,
        "{}",
        med[1].gbs
    );
}

#[test]
fn best_ratio_picks_fastest_non_baseline() {
    let med = vec![
        m("f32", 1.0, 4.0),
        m("f16", 0.5, 2.0),
        m("trit", 0.25, 0.25),
    ];
    let (name, ratio) = best_ratio(&med);
    assert_eq!(name, "trit", "挑错了内核");
    assert!((ratio - 4.0).abs() < 1e-9, "倍数取错：{ratio}");
}

#[test]
fn spread_reports_half_iqr_percent() {
    // gmac = 1..5 五轮：p25 = 2、p75 = 4、中位 = 3 ⇒ 半 IQR = (4-2)/3 * 50 = 33.3%。
    let hist: Vec<Vec<Measurement>> = (1..=5)
        .map(|v| vec![m("f32", 1.0 / f64::from(v), 4.0)])
        .collect();
    let s = spread(&hist, 0);
    assert_eq!(s, "±33.3%", "半 IQR 口径变了：{s}");
}

#[test]
fn spread_needs_three_rounds() {
    let hist: Vec<Vec<Measurement>> = (1..=2).map(|v| vec![m("f32", f64::from(v), 4.0)]).collect();
    assert_eq!(spread(&hist, 0), "—", "两轮不该给出波动率");
}

#[test]
fn civil_from_days_matches_calendar() {
    assert_eq!(civil_from_days(0), (1970, 1, 1));
    assert_eq!(civil_from_days(11_016), (2000, 2, 29), "闰年判断错了");
    assert_eq!(civil_from_days(20_794), (2026, 12, 7));
}

#[test]
fn arg_value_returns_following_token() {
    let args = vec!["--rounds".to_string(), "5".to_string(), "--out".to_string()];
    assert_eq!(arg_value(&args, "--rounds").as_deref(), Some("5"));
    assert_eq!(arg_value(&args, "--out"), None, "缺值必须留空");
    assert_eq!(arg_value(&args, "--missing"), None);
}
