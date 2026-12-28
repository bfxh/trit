//! dh=64 注意力特化 shader 的选择。

/// 按头维度选择 DirectAttn WGSL 源。
#[allow(dead_code)]
pub fn source(dh: u32) -> &'static str {
    if dh == 64 {
        include_str!("../../trit-gpu/src/resident_attn64.wgsl")
    } else {
        include_str!("../../trit-gpu/src/resident_attn.wgsl")
    }
}
