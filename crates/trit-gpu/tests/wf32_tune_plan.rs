//! 设备状态感知校准接入真实 `Wf32Plan` 的真机测试。

#![cfg(feature = "gpu")]

use trit_gpu::matmul_wf32::Wf32Gpu;
use trit_gpu::matmul_wf32_plan::{Wf32Kernel, Wf32Plan};
use trit_gpu::wf32_tune_state::{DeviceState, TuneCache};

fn rnd(seed: &mut u64) -> f32 {
    let mut x = *seed;
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    *seed = x;
    ((x >> 11) as f64 / (1u64 << 53) as f64) as f32
}

fn tern_sparse(seed: &mut u64, n: usize, zero_pct: u32) -> Vec<i32> {
    (0..n)
        .map(|_| {
            if (rnd(seed) * 100.0) < zero_pct as f32 {
                0
            } else if rnd(seed) < 0.5 {
                1
            } else {
                -1
            }
        })
        .collect()
}

#[test]
fn autotune_with_state_records_and_reuses_plan_cache() {
    let Some(gpu) = Wf32Gpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
    let (m, n, k) = (64usize, 64usize, 64usize);
    let mut seed = 0x7E57_0F5E_ED33u64;
    let w = tern_sparse(&mut seed, m * k, 92);
    let (ap, an) = trit_gpu::pack_rows(&w, k);
    let words = k.div_ceil(32);
    let b: Vec<f32> = (0..n * words * 32)
        .map(|i| ((i * 17 % 23) as f32 - 11.0) * 0.01)
        .collect();
    let plan = Wf32Plan::new(&gpu, m, n, k, &ap, &an, &b);

    let st = DeviceState::new("test-adapter", "vulkan", "1.0")
        .with_sparsity(92)
        .with_training(true)
        .with_queue_depth(3);
    let mut cache = TuneCache::new();
    let k1 = plan.autotune_with_state(&st, 2, &mut cache);
    assert_eq!(cache.len(), 1, "首次校准必须写一条记录");
    let rec = cache.records()[0].clone();
    assert_eq!((rec.m, rec.n, rec.k), (m as u32, n as u32, k as u32));
    assert_eq!(rec.fingerprint, st.fingerprint());
    assert_eq!(rec.kernel, k1);
    assert!(rec.reason.ends_with(":measured"), "reason={}", rec.reason);
    assert_eq!(rec.reps, 2);
    assert!(rec.median_ms.is_finite() && rec.median_ms >= 0.0);

    let out = plan.run(Some(k1));
    let reference = plan.run(Some(Wf32Kernel::Scalar));
    assert_eq!(out.len(), reference.len());
    for (i, (&x, &y)) in out.iter().zip(&reference).enumerate() {
        assert!(
            x.is_finite() && y.is_finite() && (x - y).abs() <= 2e-4 * (1.0 + x.abs()),
            "out[{i}]={x} vs ref={y}"
        );
    }

    // 同状态命中缓存：不再重测、记录不变。
    let k2 = plan.autotune_with_state(&st, 4, &mut cache);
    assert_eq!(k2, k1);
    assert_eq!(cache.len(), 1);
    assert_eq!(cache.records()[0].reps, 2);

    // 落盘再读回：键与核保持一致。
    let path = std::env::temp_dir().join(format!("trit_tune_plan_{}.txt", std::process::id()));
    cache.save_to(&path).expect("save tune cache");
    let loaded = TuneCache::from_text(&std::fs::read_to_string(&path).unwrap_or_default());
    let _ = std::fs::remove_file(&path);
    assert_eq!(loaded.lookup(st.fingerprint(), m, n, k), Some(k1));

    // 状态桶变化（稀疏度 92→10）指纹不同，重新校准并新增一条记录。
    let st2 = st.clone().with_sparsity(10);
    let k3 = plan.autotune_with_state(&st2, 1, &mut cache);
    assert_eq!(cache.len(), 2);
    let out3 = plan.run(Some(k3));
    for (i, (&x, &y)) in out3.iter().zip(&reference).enumerate() {
        assert!(
            x.is_finite() && y.is_finite() && (x - y).abs() <= 2e-4 * (1.0 + x.abs()),
            "st2 out[{i}]={x} vs ref={y}"
        );
    }
}

#[test]
fn autotune_with_state_narrow_and_pressure_rules_relax_into_real_kernels() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    // n=2 窄矩阵 → decide 选 Scalar；显存压力 90 且 16×16 → Tiled。
    for (m, n, k, st, expect_hint) in [
        (
            4usize,
            2usize,
            64usize,
            DeviceState::new("a", "vulkan", "1").with_sparsity(0),
            "narrow_n",
        ),
        (
            32usize,
            32usize,
            64usize,
            DeviceState::new("a", "vulkan", "1").with_memory_pressure(90),
            "memory_pressure_tiled",
        ),
    ] {
        let mut seed = 0x1234_5678u64;
        let w = tern_sparse(&mut seed, m * k, 90);
        let (ap, an) = trit_gpu::pack_rows(&w, k);
        let words = k.div_ceil(32);
        let b: Vec<f32> = (0..n * words * 32)
            .map(|i| ((i * 13 % 19) as f32 - 9.0) * 0.02)
            .collect();
        let plan = Wf32Plan::new(&gpu, m, n, k, &ap, &an, &b);
        let mut cache = TuneCache::new();
        let kernel = plan.autotune_with_state(&st, 1, &mut cache);
        let rec = cache.records()[0].clone();
        assert!(
            rec.reason.starts_with(expect_hint),
            "shape={m}x{n}x{k} reason={} expect hint={expect_hint}",
            rec.reason
        );
        let got = plan.run(Some(kernel));
        let reference = plan.run(Some(Wf32Kernel::Scalar));
        for (i, (&x, &y)) in got.iter().zip(&reference).enumerate() {
            assert!(
                x.is_finite() && y.is_finite() && (x - y).abs() <= 2e-4 * (1.0 + x.abs()),
                "shape={m}x{n}x{k} out[{i}]={x} vs ref={y}"
            );
        }
    }
}
