//! CLI 落盘工具：统一走 `trit-fsguard` 的过闸 + 唯一临时文件原子替换。

pub(crate) fn atomic_write(path: &str, text: &str) -> Result<(), String> {
    atomic_write_bytes(path, text.as_bytes())
}

pub(crate) fn atomic_write_bytes(path: &str, bytes: &[u8]) -> Result<(), String> {
    trit_fsguard::save::write(std::path::Path::new(path), bytes, "输出")
}
