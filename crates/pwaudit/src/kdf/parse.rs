//! 清单文本 → `Scheme`：PHC / mc3 串与 hex 摘要两条入口都在这。
use super::argon2::Variant;
use super::{Scheme, argon2_phc, base64, bcrypt, crypt7, pbkdf2};
use pwaudit::target::Algo;
impl Scheme {
    /// 从清单的 (algo, hash) 两列解析。错误串就是台账里的 `reason`。
    pub fn parse(algo: &str, hash: &str) -> Result<Scheme, &'static str> {
        let h = hash.trim();
        if h.starts_with('$') || pbkdf2::looks_aliased(h) {
            let family = algo.trim().to_ascii_lowercase().replace('_', "-");
            let family = family.trim_matches(|c| c == '{' || c == '}');
            let s = parse_phc(h)?;
            let want = match &s {
                Scheme::Bcrypt { .. } => "bcrypt",
                Scheme::Scrypt { .. } => "scrypt",
                Scheme::Argon2 { variant, .. } => variant.name(),
                Scheme::Pbkdf2 { prf, .. } => prf.name(),
                Scheme::Fast { .. } => "fast",
            };
            let mismatch = !family.is_empty()
                && family != want
                && !(family == "argon2" && want.starts_with("argon2"))
                && !(family == "pbkdf2" && want.starts_with("pbkdf2"));
            if mismatch {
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
                if super::is_slow_name(algo) {
                    Err("unsupported_kdf")
                } else {
                    Err("unknown_algo")
                }
            }
        }
    }
}
/// 解析模块化 crypt 串；只认本仓实测过的族（bcrypt / scrypt PHC / `$7$` / argon2 / passlib pbkdf2）。
fn parse_phc(s: &str) -> Result<Scheme, &'static str> {
    if !s.starts_with('$') {
        return pbkdf2::parse_django(s)
            .or_else(|| pbkdf2::parse_ldap(s))
            .unwrap_or(Err("unsupported_kdf"));
    }
    if s.starts_with("$2a$") || s.starts_with("$2b$") || s.starts_with("$2y$") {
        let (cost, salt, tag) = bcrypt::parse(s).ok_or("bad_input")?;
        return Ok(Scheme::Bcrypt { cost, salt, tag });
    }
    if let Some(rest) = s.strip_prefix("$scrypt$") {
        return parse_scrypt(rest);
    }
    if let Some(rest) = s.strip_prefix("$7$") {
        return crypt7::parse(rest);
    }
    if s.starts_with("$pbkdf2") {
        return pbkdf2::parse(s);
    }
    for (prefix, variant) in [
        ("$argon2id$", Variant::Id),
        ("$argon2i$", Variant::I),
        ("$argon2d$", Variant::D),
    ] {
        if let Some(rest) = s.strip_prefix(prefix) {
            return argon2_phc::parse(rest, variant);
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
