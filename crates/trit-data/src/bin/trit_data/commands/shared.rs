#[path = "input.rs"]
pub mod input;
#[path = "out_dir.rs"]
mod out_dir;
pub(crate) use out_dir::ensure_out_dir;
pub(crate) use super::usage::usage;
use std::path::Path;
pub(crate) fn write_lines(path: &Path, lines: &[String]) {
    let body: String = lines.iter().map(|l| format!("{l}\n")).collect();
    trit_fsguard::save::write(path, body, "输出").unwrap_or_else(|e| die(&e));
}
pub(crate) fn created_unix() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}
pub(crate) fn die(msg: &str) -> ! {
    trit_log::error!("{msg}");
    std::process::exit(2);
}
