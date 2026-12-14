//! 慢哈希接入层：把清单里的一行（algo + hash）解析成一个可复算的 `Scheme`。
//!
//! 三件事必须分开：**判定**（`matches`，只比字节）、**成本**（`cost_units` / `mem_bytes`，
//! 只用于 ETA 与闸门，不参与判定）、**可复算**（`params_json` 写进台账，供外部脚本重算）。

mod argon2;
mod base64;
mod bcrypt;
mod blake2b;
mod blowfish;
mod blowfish_tables;
mod scrypt;

#[cfg(test)]
mod tests;

use pwaudit::target::Algo;

pub use argon2::Variant;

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
        salt: Vec<u8>,
        tag: Vec<u8>,
    },
}

impl Scheme {
    /// 从清单的 (algo, hash) 两列解析。错误串就是台账里的 `reason`。
    pub fn parse(algo: &str, hash: &str) -> Result<Scheme, &'static str> {
        let h = hash.trim();
        if h.starts_with('$') {
            let family = algo.trim().to_ascii_lowercase();
            let s = parse_phc(h)?;
            let want = match &s {
                Scheme::Bcrypt { .. } => "bcrypt",
                Scheme::Scrypt { .. } => "scrypt",
                Scheme::Argon2 { variant, .. } => variant.name(),
                Scheme::Fast { .. } => "fast",
            };
            if !family.is_empty()
                && family != want
                && !(family == "bcrypt" && want == "bcrypt")
                && !(family == "argon2" && want.starts_with("argon2"))
            {
                return Err("algo_hash_mismatch");
            }
            return Ok(s);
        }
        match Algo::parse(algo) {
            Some(a) => {
                let lowered = h.to_ascii_lowercase();
                if lowered.len() != a.hex_len() || !lowered.chars().all(|c| c.is_ascii_hexdigit()) {
                    return Err("bad_input");
                }
                Ok(Scheme::Fast {
                    algo: a,
                    hex: lowered,
                })
            }
            None => {
                if is_slow_name(algo) {
                    // 只说 "bcrypt" 却没给 PHC 串：缺盐缺代价，无法复算。
                    Err("unsupported_kdf")
                } else {
                    Err("unknown_algo")
                }
            }
        }
    }

    pub fn name(&self) -> &'static str {
        match self {
            Scheme::Fast { algo, .. } => algo.name(),
            Scheme::Bcrypt { .. } => "bcrypt",
            Scheme::Scrypt { .. } => "scrypt",
            Scheme::Argon2 { variant, .. } => variant.name(),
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
                salt,
                tag,
            } => {
                let prm = argon2::Params {
                    t: *t,
                    m_kib: *m_kib,
                    p: *p,
                    variant: *variant,
                };
                argon2::hash(cand.as_bytes(), salt, &prm, tag.len()) == *tag
            }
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
                ..
            } => format!(
                "{{\"family\":\"{}\",\"m_kib\":{m_kib},\"t\":{t},\"p\":{p}}}",
                variant.name()
            ),
        }
    }

    /// 单候选的估计耗时（毫秒）：成本单位 × 标定系数。
    pub fn est_ms(&self, ns_per_unit: f64) -> f64 {
        self.cost_units() as f64 * ns_per_unit / 1e6
    }

    /// 该族的最小合法实例，用来标定「一个成本单位等于多少纳秒」。
    fn cheap_twin(&self) -> Option<Scheme> {
        match self {
            Scheme::Fast { .. } => None,
            Scheme::Bcrypt { salt, .. } => Some(Scheme::Bcrypt {
                cost: 4,
                salt: *salt,
                tag: String::new(),
            }),
            Scheme::Scrypt { salt, .. } => Some(Scheme::Scrypt {
                log_n: 8,
                r: 1,
                p: 1,
                salt: salt.clone(),
                tag: Vec::new(),
            }),
            Scheme::Argon2 { variant, salt, .. } => Some(Scheme::Argon2 {
                variant: *variant,
                m_kib: 8,
                t: 1,
                p: 1,
                salt: salt.clone(),
                tag: Vec::new(),
            }),
        }
    }

    /// 实测：跑两次最小实例，取较快的那个，折算成 ns/成本单位。
    pub fn calibrate_ns_per_unit(&self) -> f64 {
        let twin = match self.cheap_twin() {
            Some(t) => t,
            None => return 0.0,
        };
        let mut best = f64::MAX;
        for _ in 0..2 {
            let started = std::time::Instant::now();
            // 空参数只为了驱动一次完整计算；结果丢弃。
            let _ = twin.matches("\u{0}calib");
            let ns = started.elapsed().as_nanos() as f64;
            best = best.min(ns);
        }
        best / twin.cost_units() as f64
    }
}

/// 每个算法族的标定系数（ns / 成本单位）。同一族只量一次，进程内复用。
#[derive(Clone, Copy, Default)]
pub struct Calib {
    bcrypt: f64,
    scrypt: f64,
    argon2: f64,
}

impl Calib {
    pub fn for_schemes<'a>(schemes: impl Iterator<Item = &'a Scheme>) -> Calib {
        let mut c = Calib::default();
        for s in schemes {
            let slot = match s {
                Scheme::Bcrypt { .. } => &mut c.bcrypt,
                Scheme::Scrypt { .. } => &mut c.scrypt,
                Scheme::Argon2 { .. } => &mut c.argon2,
                Scheme::Fast { .. } => continue,
            };
            if *slot == 0.0 {
                *slot = s.calibrate_ns_per_unit();
            }
        }
        c
    }

    pub fn ns_per_unit(&self, s: &Scheme) -> f64 {
        match s {
            Scheme::Bcrypt { .. } => self.bcrypt,
            Scheme::Scrypt { .. } => self.scrypt,
            Scheme::Argon2 { .. } => self.argon2,
            Scheme::Fast { .. } => 0.0,
        }
    }

    pub fn est_ms(&self, s: &Scheme) -> f64 {
        s.est_ms(self.ns_per_unit(s))
    }

    /// 台账用：把标定系数写进去，别人才能复算 ETA。
    pub fn as_json(self) -> String {
        format!(
            "{{\"bcrypt\":{:.6},\"scrypt\":{:.6},\"argon2\":{:.6}}}",
            self.bcrypt, self.scrypt, self.argon2
        )
    }
}

fn is_slow_name(s: &str) -> bool {
    let l = s.to_ascii_lowercase();
    l.contains("bcrypt") || l.contains("scrypt") || l.contains("argon") || l.contains("pbkdf")
}

/// 解析模块化 crypt 串；只认本仓实测过的三种族。
fn parse_phc(s: &str) -> Result<Scheme, &'static str> {
    if s.starts_with("$2a$") || s.starts_with("$2b$") || s.starts_with("$2y$") {
        let (cost, salt, tag) = bcrypt::parse(s).ok_or("bad_input")?;
        return Ok(Scheme::Bcrypt { cost, salt, tag });
    }
    if let Some(rest) = s.strip_prefix("$scrypt$") {
        return parse_scrypt(rest);
    }
    for (prefix, variant) in [
        ("$argon2id$", Variant::Id),
        ("$argon2i$", Variant::I),
        ("$argon2d$", Variant::D),
    ] {
        if let Some(rest) = s.strip_prefix(prefix) {
            return parse_argon2(rest, variant);
        }
    }
    Err("unsupported_kdf")
}

fn parse_scrypt(rest: &str) -> Result<Scheme, &'static str> {
    let parts: Vec<&str> = rest.split('$').collect();
    if parts.len() != 3 {
        return Err("bad_input");
    }
    let (mut log_n, mut r, mut p) = (None, None, None);
    for kv in parts[0].split(',') {
        let (k, v) = kv.split_once('=').ok_or("bad_input")?;
        let n: u32 = v.parse().map_err(|_| "bad_input")?;
        match k {
            "ln" => log_n = Some(n as u8),
            "N" | "n" => {
                if !n.is_power_of_two() {
                    return Err("bad_input");
                }
                log_n = Some(n.trailing_zeros() as u8);
            }
            "r" => r = Some(n),
            "p" => p = Some(n),
            _ => return Err("unsupported_param"),
        }
    }
    let log_n = log_n.ok_or("bad_input")?;
    let r = r.unwrap_or(8);
    let p = p.unwrap_or(1);
    if !(1..=30).contains(&log_n) || r == 0 || p == 0 || r > 64 || p > 64 {
        return Err("bad_input");
    }
    let salt = base64::phc_decode(parts[1]).ok_or("bad_input")?;
    let tag = base64::phc_decode(parts[2]).ok_or("bad_input")?;
    if salt.is_empty() || tag.is_empty() || tag.len() > 1024 {
        return Err("bad_input");
    }
    Ok(Scheme::Scrypt {
        log_n,
        r,
        p,
        salt,
        tag,
    })
}

fn parse_argon2(rest: &str, variant: Variant) -> Result<Scheme, &'static str> {
    let parts: Vec<&str> = rest.split('$').collect();
    // 允许省略 v=：`m=..,t=..,p=..$salt$tag` 或 `v=19$m=..$salt$tag`
    let (params, salt_s, tag_s) = match parts.len() {
        3 => (parts[0], parts[1], parts[2]),
        4 => {
            if parts[0] != "v=19" {
                return Err("unsupported_version");
            }
            (parts[1], parts[2], parts[3])
        }
        _ => return Err("bad_input"),
    };
    let (mut m, mut t, mut p) = (None, None, None);
    for kv in params.split(',') {
        let (k, v) = kv.split_once('=').ok_or("bad_input")?;
        let n: u32 = v.parse().map_err(|_| "bad_input")?;
        match k {
            "m" => m = Some(n),
            "t" => t = Some(n),
            "p" => p = Some(n),
            _ => return Err("unsupported_param"),
        }
    }
    let m_kib = m.ok_or("bad_input")?;
    let t = t.ok_or("bad_input")?;
    let p = p.ok_or("bad_input")?;
    if m_kib < 8 * p || t == 0 || p == 0 || p > 64 || m_kib > 8 * 1024 * 1024 {
        return Err("bad_input");
    }
    let salt = base64::phc_decode(salt_s).ok_or("bad_input")?;
    let tag = base64::phc_decode(tag_s).ok_or("bad_input")?;
    if salt.is_empty() || tag.is_empty() || tag.len() > 1024 {
        return Err("bad_input");
    }
    Ok(Scheme::Argon2 {
        variant,
        m_kib,
        t,
        p,
        salt,
        tag,
    })
}
