//! TPO2 加载列数/宽度回归。

use std::path::PathBuf;

use trit_parts::ood::{MlpBank, NIN2};

fn tmp(name: &str) -> PathBuf {
    std::env::temp_dir().join(format!("trit-ood-{}-{name}", std::process::id()))
}

fn write(name: &str, body: &str) -> PathBuf {
    let p = tmp(name);
    std::fs::write(&p, body).expect("写临时 TPO2");
    p
}

#[test]
fn short_normalization_row_is_rejected() {
    let p = write("short-row", "TPO2\n1 0\n0\n");
    assert!(MlpBank::load(&p).is_err());
    let _ = std::fs::remove_file(p);
}

#[test]
fn huge_hidden_is_rejected_before_allocation() {
    let p = write("huge-hidden", "TPO2\n18446744073709551615 0\n");
    assert!(MlpBank::load(&p).is_err());
    let _ = std::fs::remove_file(p);
}

#[test]
fn header_input_dim_must_match() {
    let p = write("bad-nin", "TPO2\n2 0 1\n");
    assert!(MlpBank::load(&p).is_err());
    let _ = std::fs::remove_file(p);
}

#[test]
fn valid_roundtrip_still_loads() {
    let mut m = MlpBank::new(2);
    m.b2 = 0.5;
    m.mu[0] = 1.0;
    m.sd[0] = 2.0;
    let p = tmp("valid.tpo2");
    m.save(&p).expect("写合法 TPO2");
    let got = MlpBank::load(&p).expect("合法 TPO2 应可加载");
    assert_eq!(got.hidden, 2);
    assert_eq!(got.mu[0], 1.0);
    assert_eq!(got.sd[0], 2.0);
    assert_eq!(got.b2, 0.5);
    assert_eq!(got.w1.len(), NIN2 * 2);
    let _ = std::fs::remove_file(p);
}
