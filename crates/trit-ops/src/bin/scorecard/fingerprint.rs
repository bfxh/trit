//! 机器指纹：成绩单里「这读数是在哪台机器上测的」那一半。
//!
//! 缺项宁可留白也不编——指纹错一项，整页读数就作废。

use std::time::{SystemTime, UNIX_EPOCH};

/// 跑一条命令取 stdout；失败返回 `None`。
fn cmd_out(program: &str, args: &[&str]) -> Option<String> {
    let out = std::process::Command::new(program)
        .args(args)
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    Some(String::from_utf8_lossy(&out.stdout).into_owned())
}

/// 从注册表读 CPU 商品名（仅 Windows）。
#[cfg(windows)]
fn cpu_from_registry() -> Option<String> {
    let key = r"HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0";
    let text = cmd_out("reg", &["query", key, "/v", "ProcessorNameString"])?;
    let line = text.lines().find(|l| l.contains("ProcessorNameString"))?;
    let (_, value) = line.split_once("REG_SZ")?;
    Some(value.trim().to_string())
}

/// CPU 商品名：Windows 读注册表，Linux 读 `/proc/cpuinfo`。
pub fn cpu_name() -> String {
    #[cfg(windows)]
    {
        if let Some(name) = cpu_from_registry() {
            return name;
        }
        if let Ok(value) = std::env::var("PROCESSOR_IDENTIFIER") {
            return value;
        }
    }
    #[cfg(not(windows))]
    {
        if let Ok(text) = std::fs::read_to_string("/proc/cpuinfo") {
            for line in text.lines() {
                if let Some(value) = line.strip_prefix("model name") {
                    return value.trim_start_matches(':').trim().to_string();
                }
            }
        }
    }
    "未知".to_string()
}

/// rustc 版本与目标三元组。
pub fn toolchain() -> (String, String) {
    if let Some(text) = cmd_out("rustc", &["-vV"]) {
        let field = |key: &str| {
            text.lines()
                .find_map(|l| l.strip_prefix(key).map(|v| v.trim().to_string()))
        };
        let release = field("release:").unwrap_or_else(|| "未知".to_string());
        let host = field("host:").unwrap_or_else(|| "未知".to_string());
        return (release, host);
    }
    (
        "不在 PATH 中".to_string(),
        format!("{}-{}", std::env::consts::ARCH, std::env::consts::OS),
    )
}

/// 当前提交，工作区脏则加 `-dirty`——免得拿未提交的代码当发布读数。
pub fn git_state() -> String {
    let Some(head) = cmd_out("git", &["rev-parse", "--short", "HEAD"]) else {
        return "未知".to_string();
    };
    let dirty = cmd_out("git", &["status", "--porcelain"])
        .map(|s| !s.trim().is_empty())
        .unwrap_or(false);
    let head = head.trim();
    if dirty {
        format!("{head}-dirty")
    } else {
        head.to_string()
    }
}

/// UTC 时间戳，够用即可，不为此引入依赖。
pub fn utc_stamp() -> String {
    let secs = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let (y, m, d) = civil_from_days((secs / 86_400) as i64);
    let rem = secs % 86_400;
    format!(
        "{y:04}-{m:02}-{d:02} {:02}:{:02}:{:02} UTC",
        rem / 3600,
        (rem % 3600) / 60,
        rem % 60
    )
}

/// 自 1970-01-01 起的天数转公历年月日（Howard Hinnant 的算法）。
pub(crate) fn civil_from_days(days: i64) -> (i64, u32, u32) {
    let z = days + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = (doy - (153 * mp + 2) / 5 + 1) as u32;
    let m = if mp < 10 { mp + 3 } else { mp - 9 } as u32;
    if m <= 2 { (y + 1, m, d) } else { (y, m, d) }
}
