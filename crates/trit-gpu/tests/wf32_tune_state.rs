//! 设备状态感知的 WF32 调优策略：规则/指纹/缓存单测 + 真机按决策核与网格对拍。
#![cfg(feature = "gpu")]

use std::path::PathBuf;
use trit_gpu::matmul_wf32::Wf32Gpu;
use trit_gpu::matmul_wf32_plan::{Wf32Kernel, Wf32Plan};
use trit_gpu::pack_rows;
use trit_gpu::wf32_tune_state::{
    DeviceState, ReadbackPolicy, TuneCache, TuneRecord, candidates, decide, decide_with_cache,
    grid_for, pick_measured,
};

fn base() -> DeviceState {
    DeviceState::new("RTX 4060 Ti", "Vulkan", "610.88")
}

#[test]
fn device_state_buckets_and_fingerprint() {
    let st = base().with_memory_pressure(85).with_queue_depth(9);
    assert_eq!(st.memory_bucket(), 4);
    assert_eq!(st.queue_bucket(), 4);
    assert!(st.is_pressured());
    assert!(!base().with_memory_pressure(79).is_pressured());
    assert!(base().with_memory_pressure(80).is_pressured());
    assert_eq!(base().with_memory_pressure(100).memory_bucket(), 5);
    // 同桶不同压力共享指纹。
    let a = base().with_memory_pressure(10);
    let b = base().with_memory_pressure(15);
    let c = base().with_memory_pressure(25);
    assert_eq!(a.fingerprint(), b.fingerprint());
    assert_ne!(a.fingerprint(), c.fingerprint());
    // 不同设备/驱动/上传带宽档位不同指纹。
    assert_ne!(
        base().fingerprint(),
        DeviceState::new("别的卡", "Vulkan", "610.88").fingerprint()
    );
    assert_eq!(
        base().fingerprint(),
        base().with_upload_mbps(399).fingerprint()
    );
    assert_ne!(
        base().fingerprint(),
        base().with_upload_mbps(400).fingerprint()
    );
    assert_eq!(
        base().with_upload_mbps(400).fingerprint(),
        base().with_upload_mbps(900).fingerprint()
    );
    assert_ne!(
        base().fingerprint(),
        base().with_training(true).fingerprint()
    );
    assert!(base().fingerprint_hex().starts_with("v1:"));
    // 状态字段数值相等时指纹确定。
    assert_eq!(base().fingerprint(), base().fingerprint());
}

#[test]
fn decide_follows_rule_order() {
    let d = decide(16, 16, 64, &base().with_sparsity(90));
    assert_eq!(d.kernel, Wf32Kernel::Sparse);
    assert_eq!(d.reason, "high_sparsity");
    assert_eq!(d.readback, ReadbackPolicy::Inline);
    assert_eq!(d.grid, grid_for(Wf32Kernel::Sparse, 16, 16));

    // 稀疏要求 n≥8 且 m*n≥64：不满足时回落到普通规则。
    let small = decide(16, 7, 64, &base().with_sparsity(90));
    assert_eq!(small.kernel, Wf32Kernel::Reg4);
    let tiny = decide(4, 8, 64, &base().with_sparsity(90));
    assert_eq!(tiny.kernel, Wf32Kernel::Reg4);

    // 显存吃紧时再稀疏也走 Tiled（大形状）。
    let pressed = base().with_sparsity(90).with_memory_pressure(85);
    let dp = decide(16, 16, 64, &pressed);
    assert_eq!(dp.kernel, Wf32Kernel::Tiled);
    assert_eq!(dp.reason, "memory_pressure_tiled");
    assert_eq!(dp.grid, (1, 1, 1));
    // 吃紧但形状不够大 → 不吃 Tiled 规则。
    assert_eq!(decide(8, 8, 64, &pressed).kernel, Wf32Kernel::Reg4);

    // n < 4 永远 Scalar，即使显存吃紧。
    let narrow = decide(64, 3, 64, &pressed);
    assert_eq!(narrow.kernel, Wf32Kernel::Scalar);
    assert_eq!(narrow.reason, "narrow_n");

    // 深队列 + 窄 n → Reg4。
    let deep = base().with_queue_depth(3);
    let dd = decide(8, 8, 64, &deep);
    assert_eq!(dd.kernel, Wf32Kernel::Reg4);
    assert_eq!(dd.reason, "deep_queue_reg4");
    assert_eq!(dd.readback, ReadbackPolicy::Deferred);
    // 深队列但 n≥64 → 不命中深队列规则，按形状走 Tiled。
    let wide = decide(32, 64, 64, &deep);
    assert_eq!(wide.kernel, Wf32Kernel::Tiled);
    assert_eq!(wide.reason, "large_tile");
    assert_eq!(wide.grid, (4, 2, 1));

    // 形状规则。
    assert_eq!(decide(32, 32, 64, &base()).reason, "large_tile");
    assert_eq!(decide(2, 4, 64, &base()).reason, "reg4_columns");
    assert_eq!(decide(2, 4, 64, &base()).grid, (1, 1, 1));
    // 网格：非零且覆盖。
    for kernel in [
        Wf32Kernel::Scalar,
        Wf32Kernel::Reg4,
        Wf32Kernel::Tiled,
        Wf32Kernel::Sparse,
    ] {
        let (x, y, z) = grid_for(kernel, 17, 9);
        assert!(x >= 1 && y >= 1 && z == 1, "{kernel:?} grid 非法");
    }
}

#[test]
fn readback_policy_and_candidates() {
    assert_eq!(decide(8, 8, 8, &base()).readback, ReadbackPolicy::Inline);
    assert_eq!(
        decide(8, 8, 8, &base().with_training(true)).readback,
        ReadbackPolicy::Deferred
    );
    assert_eq!(
        decide(8, 8, 8, &base().with_queue_depth(2)).readback,
        ReadbackPolicy::Deferred
    );
    assert_eq!(
        decide(8, 8, 8, &base().with_queue_depth(1)).readback,
        ReadbackPolicy::Inline
    );
    assert_eq!(
        decide(8, 8, 8, &base().with_upload_mbps(200)).readback,
        ReadbackPolicy::Deferred
    );
    assert_eq!(
        decide(8, 8, 8, &base().with_upload_mbps(400)).readback,
        ReadbackPolicy::Inline
    );
    let c = candidates(16, 16, &base().with_sparsity(90));
    assert_eq!(c[0], Wf32Kernel::Sparse);
    assert!(
        c.contains(&Wf32Kernel::Tiled)
            && c.contains(&Wf32Kernel::Reg4)
            && c.contains(&Wf32Kernel::Scalar)
    );
    let dense = candidates(16, 16, &base());
    assert_eq!(dense[0], Wf32Kernel::Tiled);
    assert!(
        !dense.contains(&Wf32Kernel::Sparse),
        "低稀疏不该把 Sparse 当候选"
    );
}

#[test]
fn tune_cache_roundtrip_and_override() {
    let st = base().with_memory_pressure(10);
    let fp = st.fingerprint();
    let mut cache = TuneCache::new();
    assert!(cache.is_empty());
    cache.record(TuneRecord {
        fingerprint: fp,
        m: 32,
        n: 32,
        k: 64,
        kernel: Wf32Kernel::Reg4,
        median_ms: 0.1234,
        reps: 5,
        reason: "measured".into(),
    });
    assert_eq!(cache.len(), 1);
    assert_eq!(cache.lookup(fp, 32, 32, 64), Some(Wf32Kernel::Reg4));
    assert_eq!(cache.lookup(fp, 32, 32, 65), None);
    assert_eq!(cache.lookup(fp + 1, 32, 32, 64), None);
    // 同键覆盖。
    cache.record(TuneRecord {
        fingerprint: fp,
        m: 32,
        n: 32,
        k: 64,
        kernel: Wf32Kernel::Tiled,
        median_ms: 0.1111,
        reps: 7,
        reason: "remeasured".into(),
    });
    assert_eq!(cache.len(), 1);
    assert_eq!(cache.lookup(fp, 32, 32, 64), Some(Wf32Kernel::Tiled));

    // 文本往返。
    let text = cache.to_text();
    assert!(text.starts_with("v1|"));
    let back = TuneCache::from_text(&text);
    assert_eq!(back.len(), 1);
    assert_eq!(back.lookup(fp, 32, 32, 64), Some(Wf32Kernel::Tiled));
    assert_eq!(back.records()[0].median_ms, 0.1111);
    assert_eq!(back.records()[0].reason, "remeasured");
    // 坏行忽略。
    let junk = format!(
        "garbage\nv9|{fp:016x}|1|1|1|Scalar|1.0|1|x\nv1|{fp:016x}|1|1|1|Nope|1.0|1|x\nv1|{fp:016x}|1|1|1|Scalar|notnum|1|x\n{text}"
    );
    let filtered = TuneCache::from_text(&junk);
    assert_eq!(filtered.len(), 1);
    assert_eq!(filtered.lookup(fp, 32, 32, 64), Some(Wf32Kernel::Tiled));

    // 落盘往返。
    let path: PathBuf =
        std::env::temp_dir().join(format!("trit_tune_cache_{}.txt", std::process::id()));
    cache.save_to(&path).expect("save tune cache");
    let loaded = TuneCache::load(&path);
    assert_eq!(loaded.lookup(fp, 32, 32, 64), Some(Wf32Kernel::Tiled));
    let _ = std::fs::remove_file(&path);
    // 不存在的文件加载为空缓存但仍记住路径。
    let missing = TuneCache::load(&path.join("nope"));
    assert!(missing.is_empty());

    // 缓存命中覆盖策略决策，网格随核重算。
    let auto = decide(32, 32, 64, &st);
    assert_eq!(auto.kernel, Wf32Kernel::Tiled);
    let hit = decide_with_cache(32, 32, 64, &st, &cache);
    assert_eq!(hit.kernel, Wf32Kernel::Tiled);
    assert_eq!(hit.reason, "tune_cache");
    assert_eq!(hit.grid, grid_for(Wf32Kernel::Tiled, 32, 32));
    let miss = decide_with_cache(32, 32, 64, &base().with_memory_pressure(30), &cache);
    assert_eq!(miss.reason, "large_tile");
    cache.clear();
    assert!(cache.is_empty());
}

#[test]
fn pick_measured_filters_invalid_samples() {
    let picks = pick_measured(&[
        (Wf32Kernel::Scalar, 2.0),
        (Wf32Kernel::Reg4, 1.0),
        (Wf32Kernel::Tiled, f64::NAN),
        (Wf32Kernel::Sparse, -1.0),
    ]);
    assert_eq!(picks, Some(Wf32Kernel::Reg4));
    assert_eq!(pick_measured(&[]), None);
    assert_eq!(pick_measured(&[(Wf32Kernel::Scalar, f64::INFINITY)]), None);
}

#[test]
fn decided_kernel_and_grid_match_scalar_on_device() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("无 GPU adapter，跳过");
        return;
    };
    let cases: [(usize, usize, usize, DeviceState); 4] = [
        (32, 32, 64, base()),
        (8, 8, 64, base().with_queue_depth(3)),
        (16, 3, 64, base().with_memory_pressure(90)),
        (16, 16, 64, base().with_sparsity(90)),
    ];
    for (m, n, k, st) in cases {
        let d = decide(m, n, k, &st);
        assert_eq!(
            d.grid,
            grid_for(d.kernel, m, n),
            "决策网格与 grid_for 不一致"
        );
        let zero_pct = st.sparsity_pct as usize;
        let a: Vec<i32> = (0..m * k)
            .map(|i| {
                let h = (i * 131 + 7) % 100;
                if h < zero_pct {
                    0
                } else if h % 2 == 0 {
                    1
                } else {
                    -1
                }
            })
            .collect();
        let words = k.div_ceil(32);
        let mut b = vec![0f32; n * words * 32];
        for c in 0..n {
            for kk in 0..k {
                let x = ((c * 17 + kk * 13 + 3) % 23) as f32 / 23.0 - 0.5;
                b[c * words * 32 + kk] = x;
            }
        }
        let (ap, an) = pack_rows(&a, k);
        let plan = Wf32Plan::new(&gpu, m, n, k, &ap, &an, &b);
        let got = plan.run(Some(d.kernel));
        let mut want = vec![0f32; m * n];
        for r in 0..m {
            for c in 0..n {
                let mut acc = 0f32;
                for kk in 0..k {
                    let w = a[r * k + kk];
                    if w != 0 {
                        acc += w as f32 * b[c * words * 32 + kk];
                    }
                }
                want[r * n + c] = acc;
            }
        }
        for (i, (g, w)) in got.iter().zip(&want).enumerate() {
            assert!(
                g.is_finite() && (g - w).abs() <= 1e-4 * (1.0 + w.abs()),
                "shape=({m},{n},{k}) kernel={:?} reason={} i={i} got={g} want={w}",
                d.kernel,
                d.reason
            );
        }
    }
}
