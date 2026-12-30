//! 按 `--sh-degree` 逐通道截断 channel-major `f_rest`（0/1/2/3 阶）。

use trit_splat::ply::RawGaussian;

/// 按 `--sh-degree` 逐通道截断每点的 channel-major `f_rest`（0/1/2/3 阶）。
pub fn truncate_sh(gaussians: &mut [RawGaussian], sh_degree: usize) {
    let new_k = match sh_degree {
        0 => 0,
        1 => 3,
        2 => 8,
        _ => return,
    };
    for g in gaussians {
        let old_k = g.f_rest.len() / 3;
        if old_k > new_k {
            let mut kept = Vec::with_capacity(new_k * 3);
            for c in 0..3 {
                kept.extend_from_slice(&g.f_rest[c * old_k..c * old_k + new_k]);
            }
            g.f_rest = kept;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::truncate_sh;
    use trit_splat::ply::RawGaussian;

    #[test]
    fn truncate_sh_preserves_channel_major_layout() {
        // SH3: 每通道 15 个系数，R = 0..15, G = 100..115, B = 200..215
        let mut f_rest = Vec::with_capacity(45);
        for c in 0..3 {
            for i in 0..15 {
                f_rest.push((c * 100 + i) as f32);
            }
        }
        let mut g = vec![RawGaussian {
            position: [0.0; 3],
            f_dc: [0.0; 3],
            f_rest,
            opacity_logit: 0.0,
            scale_log: [0.0; 3],
            rot_xyzw: [0.0, 0.0, 0.0, 1.0],
        }];
        truncate_sh(&mut g, 1);
        assert_eq!(
            g[0].f_rest,
            vec![0.0, 1.0, 2.0, 100.0, 101.0, 102.0, 200.0, 201.0, 202.0]
        );
    }
}
