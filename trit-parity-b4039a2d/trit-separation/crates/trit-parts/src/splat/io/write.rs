//! 写 PLY（从 splat/io.rs 下沉）：读外部文件那边要加溢出检查、得腾预算，
//! 而这里只是按 17 个 float 拼行，拆开之后各留各的上限。

use std::path::Path;

use super::super::Splat;
use super::{PROPS, SH_C0};
fn logit(a: f32) -> f32 {
    let a = a.clamp(1e-4, 1.0 - 1e-4);
    (a / (1.0 - a)).ln()
}
/// 写 PLY。顺序即输入顺序（调用方负责排序，保证可复现）。
pub fn write_ply_3dgs(path: &Path, splats: &[Splat]) -> Result<(), String> {
    let mut out = Vec::new();
    out.extend_from_slice(
        format!(
            "ply\nformat binary_little_endian 1.0\nelement vertex {}\n",
            splats.len()
        )
        .as_bytes(),
    );
    for p in PROPS {
        out.extend_from_slice(format!("property float {p}\n").as_bytes());
    }
    out.extend_from_slice(b"end_header\n");
    for g in splats {
        let mut put = |v: f32| out.extend_from_slice(&v.to_le_bytes());
        put(g.pos[0]);
        put(g.pos[1]);
        put(g.pos[2]);
        put(0.0);
        put(0.0);
        put(0.0);
        for c in g.color {
            put((c - 0.5) / SH_C0);
        }
        put(logit(g.alpha));
        let sc = g.scale.max(1e-6).ln();
        put(sc);
        put(sc);
        put(sc);
        put(1.0);
        put(0.0);
        put(0.0);
        put(0.0);
    }
    trit_fsguard::save::write(path, &out, "PLY")
}
