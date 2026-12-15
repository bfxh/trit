//! 慢哈希接入层：把清单里的一行（algo + hash）解析成一个可复算的 `Scheme`。
//! 三件事分开：**判定**（`matches` 只比字节）、**成本**（只进 ETA 与闸门）、**可复算**（`params_json` 进台账）。
mod argon2;
mod argon2_phc;
mod base64;
mod bcrypt;
mod blake2b;
mod blowfish;
mod blowfish_tables;
mod calib;
mod crypt7;
mod parse;
mod pbkdf2;
mod scrypt;

use pwaudit::target::Algo;

pub use argon2::Variant;
pub use calib::Calib;
pub use pbkdf2::Prf;

/// 一个目标对应的完整方案：快哈希只有算法，慢哈希还带盐与参数。
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Scheme {
    Fast {
        algo: Algo,
        hex: String,
    },
    Bcrypt {
        cost: u32,
        salt: [u8; 16],
        tag: String,
    },
    Scrypt {
        log_n: u8,
        r: u32,
        p: u32,
        salt: Vec<u8>,
        tag: Vec<u8>,
    },
    Argon2 {
        variant: Variant,
        m_kib: u32,
        t: u32,
        p: u32,
        version: u32,
        salt: Vec<u8>,
        tag: Vec<u8>,
    },
    Pbkdf2 {
        prf: Prf,
        rounds: u32,
        salt: Vec<u8>,
        tag: Vec<u8>,
    },
}

impl Scheme {
    pub fn name(&self) -> &'static str {
        match self {
            Scheme::Fast { algo, .. } => algo.name(),
            Scheme::Bcrypt { .. } => "bcrypt",
            Scheme::Scrypt { .. } => "scrypt",
            Scheme::Argon2 { variant, .. } => variant.name(),
            Scheme::Pbkdf2 { prf, .. } => prf.name(),
        }
    }

    pub fn is_slow(&self) -> bool {
        !matches!(self, Scheme::Fast { .. })
    }

    /// 该口令是否命中——唯一判定入口，只比字节，不看成本。
    pub fn matches(&self, cand: &str) -> bool {
        match self {
            Scheme::Fast { algo, hex } => algo.digest(cand) == *hex,
            Scheme::Bcrypt { cost, salt, tag } => {
                let got = bcrypt::hash(cand, salt, *cost);
                got.eq_ignore_ascii_case(tag)
            }
            Scheme::Scrypt {
                log_n,
                r,
                p,
                salt,
                tag,
            } => {
                let got = scrypt::hash(cand, salt, *log_n, *r, *p, tag.len());
                got == *tag
            }
            Scheme::Argon2 {
                variant,
                m_kib,
                t,
                p,
                version,
                salt,
                tag,
            } => {
                let prm = argon2::Params {
                    t: *t,
                    m_kib: *m_kib,
                    p: *p,
                    variant: *variant,
                };
                argon2::hash(cand.as_bytes(), salt, &prm, tag.len(), *version) == *tag
            }
            Scheme::Pbkdf2 {
                prf,
                rounds,
                salt,
                tag,
            } => pbkdf2::derive(cand, salt, *prf, *rounds, tag.len()) == *tag,
        }
    }

    /// 结构化成本单位：bcrypt 2^cost / scrypt N·r·p / argon2 m·t。
    #[rustfmt::skip]
    pub fn cost_units(&self) -> u64 {
        match self {
            Scheme::Fast { .. } => 1,
            Scheme::Bcrypt { cost, .. } => 1u64 << (*cost).min(63),
            Scheme::Scrypt { log_n, r, p, .. } => (1u64 << (*log_n).min(63)).saturating_mul(*r as u64).saturating_mul(*p as u64),
            Scheme::Argon2 { m_kib, t, .. } => (*m_kib as u64).saturating_mul(*t as u64).max(1),
            Scheme::Pbkdf2 { prf, rounds, tag, .. } => {
                let blocks = tag.len().div_ceil(prf.hash_len()).max(1) as u64;
                (*rounds as u64).saturating_mul(blocks)
            }
        }
    }

    /// 单次计算自身需要的内存（字节）。栅栏与预算都要把这块算进去。
    pub fn mem_bytes(&self) -> u64 {
        match self {
            Scheme::Fast { .. } => 0,
            Scheme::Bcrypt { .. } => 4 * 1024,
            Scheme::Scrypt { log_n, r, p, .. } => {
                let n = 1u64 << (*log_n).min(40);
                128u64
                    .saturating_mul(*r as u64)
                    .saturating_mul(n.saturating_add(*p as u64))
            }
            Scheme::Argon2 { m_kib, p, .. } => (u64::from(*m_kib) << 10) + 1024 * u64::from(*p),
            Scheme::Pbkdf2 { .. } => 0,
        }
    }

    /// 台账里的参数指纹（不含盐与标签，避免把可离线爆破的原料写进台账）。
    pub fn params_json(&self) -> String {
        match self {
            Scheme::Fast { .. } => "null".to_string(),
            Scheme::Bcrypt { cost, .. } => format!("{{\"family\":\"bcrypt\",\"cost\":{cost}}}"),
            Scheme::Scrypt { log_n, r, p, .. } => {
                format!("{{\"family\":\"scrypt\",\"log_n\":{log_n},\"r\":{r},\"p\":{p}}}")
            }
            Scheme::Argon2 {
                variant,
                m_kib,
                t,
                p,
                version,
                ..
            } => {
                let v = if *version == 0x13 {
                    String::new()
                } else {
                    format!(",\"v\":{version}")
                };
                format!(
                    "{{\"family\":\"{}\",\"m_kib\":{m_kib},\"t\":{t},\"p\":{p}{v}}}",
                    variant.name()
                )
            }
            Scheme::Pbkdf2 { prf, rounds, .. } => {
                format!("{{\"family\":\"{}\",\"rounds\":{rounds}}}", prf.name())
            }
        }
    }

    /// 单候选的估计耗时（毫秒）：成本单位 × 标定系数。
    pub fn est_ms(&self, ns_per_unit: f64) -> f64 {
        self.cost_units() as f64 * ns_per_unit / 1e6
    }
}

fn is_slow_name(s: &str) -> bool {
    let l = s.to_ascii_lowercase();
    l.contains("bcrypt") || l.contains("scrypt") || l.contains("argon") || l.contains("pbkdf")
}

#[cfg(test)]
mod tests;
