use super::*;

fn pack_rows(vals: &[i32], k: usize) -> (Vec<u32>, Vec<u32>) {
    let words = k.div_ceil(32);
    let rows = vals.len() / k;
    let mut pos = vec![0u32; rows * words];
    let mut neg = vec![0u32; rows * words];
    for r in 0..rows {
        for c in 0..k {
            match vals[r * k + c] {
                1 => pos[r * words + c / 32] |= 1u32 << (c % 32),
                -1 => neg[r * words + c / 32] |= 1u32 << (c % 32),
                _ => {}
            }
        }
    }
    (pos, neg)
}

#[test]
fn gpu_wf32_matches_cpu() {
    let (m, n, k) = (7usize, 9usize, 100usize);
    let words = k.div_ceil(32);
    let a: Vec<i32> = (0..m * k).map(|i| ((i * 7 + 1) % 3) as i32 - 1).collect();
    let b: Vec<f32> = (0..n * words * 32)
        .map(|i| ((i * 13 % 17) as f32) / 17.0)
        .collect();
    let (a_pos, a_neg) = pack_rows(&a, k);
    let Some(out) = matmul_wf32(m, n, k, &a_pos, &a_neg, &b) else {
        trit_log::warn!("无 GPU adapter，跳过");
        return;
    };
    for r in 0..m {
        for c in 0..n {
            let mut want = 0f32;
            for kk in 0..k {
                want += a[r * k + kk] as f32 * b[c * words * 32 + kk];
            }
            let got = out[r * n + c];
            assert!(
                (got - want).abs() < 1e-4,
                "r={r} c={c} got={got} want={want}"
            );
        }
    }
}

#[test]
fn gpu_wf32_reg4_matches_cpu_and_scalar() {
    let Some(gpu) = Wf32Gpu::new() else {
        trit_log::warn!("无 GPU adapter，跳过");
        return;
    };
    for (m, n, k) in [(7usize, 9usize, 100usize), (5, 8, 37), (4, 64, 100)] {
        let words = k.div_ceil(32);
        let a: Vec<i32> = (0..m * k).map(|i| ((i * 7 + 1) % 3) as i32 - 1).collect();
        let b: Vec<f32> = (0..n * words * 32)
            .map(|i| ((i * 13 % 17) as f32) / 17.0)
            .collect();
        let (a_pos, a_neg) = pack_rows(&a, k);
        let old = gpu.run(m, n, k, &a_pos, &a_neg, &b);
        let new = gpu.run_reg4(m, n, k, &a_pos, &a_neg, &b);
        let tiled = gpu.run_tiled(m, n, k, &a_pos, &a_neg, &b);
        assert_eq!(old.len(), m * n);
        assert_eq!(new.len(), m * n);
        assert_eq!(tiled.len(), m * n);
        for r in 0..m {
            for c in 0..n {
                let mut want = 0f32;
                for kk in 0..k {
                    want += a[r * k + kk] as f32 * b[c * words * 32 + kk];
                }
                let o = old[r * n + c];
                let v = new[r * n + c];
                let t = tiled[r * n + c];
                assert!((o - want).abs() < 1e-4, "old r={r} c={c} {o} != {want}");
                assert!((v - want).abs() < 1e-4, "reg4 r={r} c={c} {v} != {want}");
                assert!((t - want).abs() < 1e-4, "tiled r={r} c={c} {t} != {want}");
            }
        }
    }
}
