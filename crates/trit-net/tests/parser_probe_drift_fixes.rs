//! Regression tests for parser, probe, drift, feature, and attack-graph guards.

use std::io::Write as _;
use std::net::TcpListener;
use std::time::{Duration, Instant};

use trit_core::value::Ternary;
use trit_net::netsec::attack::{AttackError, AttackGraph, Evidence};
use trit_net::netsec::drift::{BandReading, CalibrationReport, DriftLimits, drift_check};
use trit_net::netsec::features::{Bias, Rule, ternarize};
use trit_net::netsec::flow::N;
use trit_net::netsec::packet::{self, Skip};
use trit_net::netsec::pcap::LinkType;
use trit_net::netsec::probe::{Allowlist, ProbeConfig, run};

#[test]
fn ternarize_ignores_out_of_bounds_feature_rule() {
    let values = [0.0; N];
    let rules = [
        Rule {
            feature: 0,
            low: 0.0,
            high: 0.0,
            bias: Bias::High,
        },
        Rule {
            feature: N + 5,
            low: 0.0,
            high: 1.0,
            bias: Bias::High,
        },
    ];
    let out = ternarize(&values, &rules);
    assert_eq!(out.len(), N);
    assert_eq!(out[0], Ternary::True);
}

#[test]
fn attack_graph_from_jsonl_rejects_u32_max_node_id() {
    let line = format!(
        "{{\"kind\":\"node\",\"id\":{},\"label\":\"max\",\"evidence\":\"T\",\"note\":\"\"}}",
        u32::MAX
    );
    let err = AttackGraph::from_jsonl(&line).unwrap_err();
    assert!(matches!(err, AttackError::Json(_)), "unexpected: {err:?}");
}

#[test]
fn probe_zero_banner_timeout_skips_banner_read() {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    listener.set_nonblocking(true).unwrap();
    let port = listener.local_addr().unwrap().port();
    let server = std::thread::spawn(move || {
        let start = Instant::now();
        while start.elapsed() < Duration::from_secs(2) {
            if let Ok((mut stream, _)) = listener.accept() {
                std::thread::sleep(Duration::from_millis(120));
                let _ = stream.write_all(b"LATE-BANNER\n");
                return;
            }
            std::thread::sleep(Duration::from_millis(10));
        }
    });
    let json = format!("{{\"targets\":[{{\"ip\":\"127.0.0.1\",\"ports\":[{port}]}}]}}");
    let allow = Allowlist::from_json(&json).unwrap();
    let config = ProbeConfig {
        connect_timeout: Duration::from_secs(2),
        banner_timeout: Duration::ZERO,
        delay: Duration::ZERO,
        deadline: Duration::from_secs(5),
    };
    let report = run(&allow, &config).unwrap();
    let _ = server.join();
    assert_eq!(report.findings.len(), 1);
    assert_eq!(report.findings[0].evidence, Evidence::Confirmed);
    assert!(
        !report.findings[0].note.contains("LATE-BANNER"),
        "banner read should be skipped when banner_timeout is zero: {:?}",
        report.findings[0]
    );
}

#[test]
fn drift_check_fails_closed_on_duplicate_bands() {
    let make = |bands: &[(f64, f64)]| CalibrationReport {
        bands: bands
            .iter()
            .map(|&(band, fpr)| BandReading {
                band,
                fpr,
                tpr: 0.9,
                abstain: 0.0,
                feature_hist: None,
            })
            .collect(),
    };
    let base = make(&[(0.2, 0.1)]);
    let dup_cur = make(&[(0.2, 0.1), (0.2, 0.95)]);
    let v1 = drift_check(&base, &dup_cur, DriftLimits::default());
    assert_eq!(v1.verdict, "red", "{v1:?}");
    assert!(!v1.structural.is_empty(), "{v1:?}");

    let dup_base = make(&[(0.2, 0.1), (0.2, 0.2)]);
    let v2 = drift_check(&dup_base, &base, DriftLimits::default());
    assert_eq!(v2.verdict, "red", "{v2:?}");
    assert!(!v2.structural.is_empty(), "{v2:?}");
}

#[test]
fn ipv6_rejects_bad_version_and_ext_past_declared_length() {
    let mut frame = vec![0u8; 14 + 40 + 8];
    frame[12..14].copy_from_slice(&0x86DDu16.to_be_bytes());
    // Wrong version nibble (4 instead of 6) with declared length 8, next=17 (UDP).
    frame[14] = 0x40;
    frame[14 + 4..14 + 6].copy_from_slice(&8u16.to_be_bytes());
    frame[14 + 6] = 17;
    assert_eq!(
        packet::decode(LinkType::Ethernet, &frame).unwrap_err(),
        Skip::Malformed("ipv6-version")
    );

    // Valid version 6, next=44 (Fragment header, needs 8 bytes), but declared payload_len = 4
    // even though trailing Ethernet padding makes buffer 8 bytes longer.
    frame[14] = 0x60;
    frame[14 + 4..14 + 6].copy_from_slice(&4u16.to_be_bytes());
    frame[14 + 6] = 44;
    assert_eq!(
        packet::decode(LinkType::Ethernet, &frame).unwrap_err(),
        Skip::Malformed("ipv6-fragment")
    );
}
