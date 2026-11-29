use std::path::Path;

/// 目标盘剩余 GB（Windows 用 PowerShell 取；失败返回 None=不判）。
pub(super) fn free_gb(dir: &Path) -> Option<f64> {
    #[cfg(windows)]
    {
        use std::process::Command;
        let drive = drive_letter(dir)?;
        // 盘符只经环境变量传入固定脚本，绝不拼进 -Command 文本。
        let out = Command::new("powershell")
            .args([
                "-NoProfile",
                "-Command",
                "$d=$env:TRIT_GUARD_DRIVE; if ($d -match '^[A-Za-z]$') { (Get-PSDrive -Name $d | Select-Object -ExpandProperty Free)/1GB }",
            ])
            .env("TRIT_GUARD_DRIVE", drive.to_string())
            .output()
            .ok()?;
        let s = String::from_utf8_lossy(&out.stdout);
        s.trim().parse::<f64>().ok()
    }
    #[cfg(not(windows))]
    {
        let _ = dir;
        None
    }
}

/// 从 `dir` 或当前目录取单个 ASCII 盘符；UNC/异常路径返回 None（宁可不判）。
#[cfg(windows)]
fn drive_letter(dir: &Path) -> Option<char> {
    fn from_path(path: &Path) -> Option<char> {
        let raw = path.components().next()?.as_os_str().to_string_lossy();
        let mut chars = raw.trim_end_matches(':').chars();
        match (chars.next(), chars.next()) {
            (Some(c), None) if c.is_ascii_alphabetic() => Some(c.to_ascii_uppercase()),
            _ => None,
        }
    }
    from_path(dir).or_else(|| std::env::current_dir().ok().and_then(|p| from_path(&p)))
}
