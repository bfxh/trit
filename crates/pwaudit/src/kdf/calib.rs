//! 标定：把「一次猜测要多少毫秒」折算成可复算的系数，供 ETA 与闸门使用。
//!
//! 为什么不能只用一个「每成本单位的纳秒数」：argon2 的耗时不是 `m·t` 的纯线性。
//! 一次调用要先按 `m` 分配并清零内存（64 MiB 就是 16k 次缺页），这块是**每次调用**的
//! 固定开销；`m·t` 只决定后面的填充轮数。拿最小实例（`m=8`）去外推，固定开销摊在一个
//! 单位上，系数会被抬高三五倍；反过来只看大 `m` 的单轮，又会把固定开销算进单位成本。
//! 所以 argon2 按清单里出现的 `m` 逐档量两个点（`t=1`、`t=2`），解出「固定开销 + 单位成本」。
//!
//! bcrypt / scrypt 的线性度够好，每族量一次即可；scrypt 的 `r`、`p` 会改变访存形状，
//! 标定实例沿用目标自己的 `r`、`p`，只把 `ln` 压到 12 以内。

use std::time::Instant;

use super::Scheme;

/// 最多标定几个 argon2 的 `m` 档。档太多会把启动时间拖长，超出的目标取最近档。
const ARGON2_TIERS: usize = 4;

/// scrypt 标定实例的 `ln` 上限：`ln=12` 时内存 128·4096·r 字节，单次几毫秒。
const SCRYPT_CALIB_LN: u8 = 12;

/// 一个 argon2 档位的标定结果：`est_ms = fixed_ms + m·t·ns_per_unit/1e6`。
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Argon2Tier {
    pub m_kib: u32,
    pub fixed_ms: f64,
    pub ns_per_unit: f64,
}

/// 每族的标定结果。同一进程内只量一次，数值写进台账 meta。
#[derive(Clone, Default)]
pub struct Calib {
    bcrypt: f64,
    scrypt: f64,
    argon2: Vec<Argon2Tier>,
}

/// 标定用的实例：同族、同参数形状，但把工作量压到能在一两毫秒内跑完。
fn twin(s: &Scheme, t: u32) -> Option<Scheme> {
    match s {
        Scheme::Fast { .. } => None,
        Scheme::Bcrypt { salt, .. } => Some(Scheme::Bcrypt {
            cost: 4,
            salt: *salt,
            tag: String::new(),
        }),
        Scheme::Scrypt {
            log_n, r, p, salt, ..
        } => Some(Scheme::Scrypt {
            log_n: (*log_n).min(SCRYPT_CALIB_LN),
            r: *r,
            p: *p,
            salt: salt.clone(),
            tag: Vec::new(),
        }),
        Scheme::Argon2 {
            variant,
            m_kib,
            salt,
            ..
        } => Some(Scheme::Argon2 {
            variant: *variant,
            m_kib: *m_kib,
            t,
            p: 1,
            salt: salt.clone(),
            tag: Vec::new(),
        }),
    }
}

/// 跑一次，返回毫秒；结果丢弃，只要时间。
fn once(twin: &Scheme) -> f64 {
    let started = Instant::now();
    let _ = twin.matches("\u{0}calib");
    started.elapsed().as_secs_f64() * 1000.0
}

/// 取较快的一次。
fn measure(twin: &Scheme) -> f64 {
    once(twin).min(once(twin))
}

impl Calib {
    pub fn for_schemes<'a>(schemes: impl Iterator<Item = &'a Scheme>) -> Calib {
        let mut c = Calib::default();
        let mut argon2: Vec<(u32, Scheme)> = Vec::new();
        for s in schemes {
            match s {
                Scheme::Fast { .. } => {}
                Scheme::Bcrypt { .. } => {
                    if c.bcrypt == 0.0
                        && let Some(t) = twin(s, 1)
                    {
                        c.bcrypt = measure(&t) * 1e6 / t.cost_units() as f64;
                    }
                }
                Scheme::Scrypt { .. } => {
                    if c.scrypt == 0.0
                        && let Some(t) = twin(s, 1)
                    {
                        c.scrypt = measure(&t) * 1e6 / t.cost_units() as f64;
                    }
                }
                Scheme::Argon2 { m_kib, .. } => {
                    if !argon2.iter().any(|(m, _)| m == m_kib) {
                        argon2.push((*m_kib, s.clone()));
                    }
                }
            }
        }
        argon2.sort_by_key(|(m, _)| *m);
        argon2.truncate(ARGON2_TIERS);
        for (m, s) in argon2 {
            c.argon2.push(tier_of(m, &s));
        }
        c
    }

    /// 取该方案的档位：先找精确的 `m`，没有再取最近的档。
    fn argon2_tier(&self, m_kib: u32) -> Option<&Argon2Tier> {
        let mut best: Option<(u64, &Argon2Tier)> = None;
        for t in &self.argon2 {
            let gap = (t.m_kib as i64 - m_kib as i64).unsigned_abs();
            if best.is_none_or(|(g, _)| gap < g) {
                best = Some((gap, t));
            }
        }
        best.map(|(_, t)| t)
    }

    pub fn ns_per_unit(&self, s: &Scheme) -> f64 {
        match s {
            Scheme::Bcrypt { .. } => self.bcrypt,
            Scheme::Scrypt { .. } => self.scrypt,
            Scheme::Argon2 { m_kib, .. } => self
                .argon2_tier(*m_kib)
                .map(|t| t.ns_per_unit)
                .unwrap_or(0.0),
            Scheme::Fast { .. } => 0.0,
        }
    }

    /// 单次猜测的估计耗时（毫秒）。
    pub fn est_ms(&self, s: &Scheme) -> f64 {
        match s {
            Scheme::Argon2 { m_kib, .. } => match self.argon2_tier(*m_kib) {
                Some(t) => t.fixed_ms + s.cost_units() as f64 * t.ns_per_unit / 1e6,
                None => 0.0,
            },
            _ => s.est_ms(self.ns_per_unit(s)),
        }
    }

    /// 台账用：把标定结果写进去，别人才能复算 ETA。
    pub fn as_json(&self) -> String {
        let tiers: Vec<String> = self
            .argon2
            .iter()
            .map(|t| {
                format!(
                    "{{\"m\":{},\"fixed_ms\":{:.6},\"ns\":{:.6}}}",
                    t.m_kib, t.fixed_ms, t.ns_per_unit
                )
            })
            .collect();
        format!(
            "{{\"bcrypt\":{:.6},\"scrypt\":{:.6},\"argon2\":[{}]}}",
            self.bcrypt,
            self.scrypt,
            tiers.join(",")
        )
    }
}

/// 用一个 `m` 档量两个点：`t=1` 与 `t=2`。
///
/// `T1 = F + m·c`、`T2 = F + 2·m·c`，于是 `c = (T2−T1)/m`、`F = T1 − m·c`。
/// 噪声可能让 `T2 ≤ T1`，那就退化成「没有固定开销、全算进单位成本」。
fn tier_of(m_kib: u32, s: &Scheme) -> Argon2Tier {
    let (t1, t2) = match (twin(s, 1), twin(s, 2)) {
        (Some(a), Some(b)) => (measure(&a), measure(&b)),
        _ => (0.0, 0.0),
    };
    if t2 <= t1 || t1 <= 0.0 {
        return Argon2Tier {
            m_kib,
            fixed_ms: 0.0,
            ns_per_unit: t1 * 1e6 / m_kib as f64,
        };
    }
    let per_pass_ns = (t2 - t1) * 1e6 / m_kib as f64;
    let fixed_ms = (t1 - per_pass_ns * m_kib as f64 / 1e6).max(0.0);
    Argon2Tier {
        m_kib,
        fixed_ms,
        ns_per_unit: per_pass_ns,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::kdf::Variant;

    fn argon(m_kib: u32) -> Scheme {
        Scheme::Argon2 {
            variant: Variant::Id,
            m_kib,
            t: 2,
            p: 1,
            salt: b"somesalt".to_vec(),
            tag: vec![0u8; 32],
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
        };
        assert_eq!(c.ns_per_unit(&argon(4096)), 0.0);
        assert_eq!(c.est_ms(&argon(4096)), 0.0);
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
    }
}
