//! `calib.rs` 的单测（从 calib.rs 拆出：原文件已到行数预算）。

use super::*;
use crate::kdf::Variant;

fn argon(m_kib: u32) -> Scheme {
    Scheme::Argon2 {
        variant: Variant::Id,
        m_kib,
        t: 2,
        p: 1,
        version: 0x13,
        salt: b"somesalt".to_vec(),
        tag: vec![0u8; 32],
    }
}

fn pbkdf2(prf: crate::kdf::Prf, rounds: u32) -> Scheme {
    Scheme::Pbkdf2 {
        prf,
        rounds,
        salt: b"somesalt".to_vec(),
        tag: vec![0u8; prf.hash_len()],
    }
}

fn sample() -> Calib {
    Calib {
        bcrypt: 100.0,
        scrypt: 200.0,
        argon2: vec![
            Argon2Tier {
                m_kib: 4096,
                fixed_ms: 0.02,
                ns_per_unit: 500.0,
            },
            Argon2Tier {
                m_kib: 65536,
                fixed_ms: 18.0,
                ns_per_unit: 580.0,
            },
        ],
        pbkdf2: [3.0, 2.0, 5.0],
    }
}

#[test]
fn exact_tier_wins() {
    assert_eq!(sample().ns_per_unit(&argon(65536)), 580.0);
    assert_eq!(sample().ns_per_unit(&argon(4096)), 500.0);
}

#[test]
fn nearest_tier_is_used_off_grid() {
    // 8192 离 4096 近（差 4096），离 65536 远（差 57344）
    assert_eq!(sample().ns_per_unit(&argon(8192)), 500.0);
    // 49152 离 65536 近（差 16384），离 4096 远（差 45056）
    assert_eq!(sample().ns_per_unit(&argon(49152)), 580.0);
}

#[test]
fn fixed_cost_counts_once_not_per_unit() {
    // m=65536,t=2 → 131072 单位：18.0 + 131072×580/1e6 = 94.02 ms
    let est = sample().est_ms(&argon(65536));
    assert!((est - 94.02).abs() < 0.01, "{est}");
}

#[test]
fn missing_family_degrades_to_zero() {
    let c = Calib {
        bcrypt: 1.0,
        scrypt: 1.0,
        argon2: Vec::new(),
        pbkdf2: [0.0; 3],
    };
    assert_eq!(c.ns_per_unit(&argon(4096)), 0.0);
    assert_eq!(c.est_ms(&argon(4096)), 0.0);
}

#[test]
fn pbkdf2_uses_its_own_prf_slot() {
    use crate::kdf::Prf;
    let c = sample();
    assert_eq!(c.ns_per_unit(&pbkdf2(Prf::Sha1, 1000)), 3.0);
    assert_eq!(c.ns_per_unit(&pbkdf2(Prf::Sha256, 1000)), 2.0);
    assert_eq!(c.ns_per_unit(&pbkdf2(Prf::Sha512, 1000)), 5.0);
    // 1000 轮 × 2.0 ns = 2.0e-3 ms
    assert!((c.est_ms(&pbkdf2(Prf::Sha256, 1000)) - 0.002).abs() < 1e-9);
}

#[test]
fn json_carries_every_tier() {
    let j = sample().as_json();
    assert!(j.contains("\"argon2\":[{"), "{j}");
    assert!(
        j.contains("\"m\":4096,\"fixed_ms\":0.020000,\"ns\":500.000000"),
        "{j}"
    );
    assert!(
        j.contains("\"m\":65536,\"fixed_ms\":18.000000,\"ns\":580.000000"),
        "{j}"
    );
    assert!(j.contains("\"bcrypt\":100.000000"), "{j}");
    assert!(j.contains("\"pbkdf2\":[3.000000,2.000000,5.000000]"), "{j}");
}
