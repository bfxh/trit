//! 打包三值内核（Packed8 / SparseList）对拍与稀疏度性能对照；没有可用 adapter 时跳过。
#![cfg(feature = "gpu")]

use std::time::Instant;
use trit_gpu::matmul_wf32::Wf32Gpu;
use trit_gpu::matmul_wf32_plan::{Wf32Kernel, Wf32Plan};
use trit_gpu::pack_rows;
use trit_gpu::wf32_packed::{
    PackedKernel, PackedPlan, build_sparse_index, pack_2bit_rows, words16,
};

fn trits(rows: usize, k: usize, seed: usize, zero_pct: usize) -> Vec<i32> {
    (0..rows * k)
        .map(|i| {
            let h = (i * 1103515245 + seed * 12345) % 100;
            if h < zero_pct {
                0
            } else if h % 2 == 0 {
                1
            } else {
                -1
            }
        })
        .collect()
}

fn cpu_ref(m: usize, n: usize, k: usize, a: &[i32], b_row: &[f32]) -> Vec<f32> {
    let mut out = vec![0f32; m * n];
    for r in 0..m {
        for c in 0..n {
            let mut acc = 0f32;
            for kk in 0..k {
                let w = a[r * k + kk];
                if w != 0 {
                    acc += w as f32 * b_row[kk * n + c];
                }
            }
            out[r * n + c] = acc;
        }
    }
    out
}

fn to_col_major(k: usize, n: usize, b_row: &[f32]) -> Vec<f32> {
    let kpad = k.div_ceil(32) * 32;
    let mut col = vec![0f32; n * kpad];
    for kk in 0..k {
        for c in 0..n {
            col[c * kpad + kk] = b_row[kk * n + c];
        }
    }
    col
}

fn assert_close(got: &[f32], want: &[f32], ctx: &str) {
    assert_eq!(got.len(), want.len(), "{ctx} 长度");
    for (i, (g, w)) in got.iter().zip(want).enumerate() {
        assert!(
            g.is_finite() && (g - w).abs() <= 1e-4 * (1.0 + w.abs()),
            "{ctx} i={i} got={g} want={w}"
        );
    }
}

#[test]
fn bitplane_and_sparse_index_encoding() {
    for k in [1usize, 5, 15, 16, 17, 31, 32, 33, 64, 100, 257] {
        let m = 7;
        let a = trits(m, k, k + 3, 40);
        let packed = pack_2bit_rows(&a, k);
        let w16 = words16(k);
        assert_eq!(packed.len(), m * w16, "k={k} 打包长度");
        assert_eq!(w16, k.div_ceil(16));
        // 逐 trit 反解：码 1=+1、2=-1、0=0。
        for r in 0..m {
            for c in 0..k {
                let word = packed[r * w16 + c / 16];
                let code = (word >> (2 * (c % 16))) & 3;
                let got = match code {
                    1 => 1,
                    2 => -1,
                    0 => 0,
                    other => panic!("非法 2-bit 码 {other}"),
                };
                assert_eq!(got, a[r * k + c], "k={k} r={r} c={c}");
            }
        }
        // 高位补零：k 未占满的字不能有残留。
        if k % 16 != 0 {
            let last = packed[w16 - 1];
            assert_eq!(last >> (2 * (k % 16)), 0, "k={k} 尾字高位有脏数据");
        }
        // 稀疏索引：row_ptr 单调、idx 指向的列与符号都对。
        let (idx, row_ptr) = build_sparse_index(&a, k);
        assert_eq!(row_ptr.len(), m + 1);
        assert_eq!(row_ptr[0], 0);
        assert_eq!(*row_ptr.last().unwrap() as usize, idx.len());
        for r in 0..m {
            let (lo, hi) = (row_ptr[r] as usize, row_ptr[r + 1] as usize);
            let nz: Vec<usize> = (0..k).filter(|&c| a[r * k + c] != 0).collect();
            assert_eq!(hi - lo, nz.len(), "k={k} row {r} 非零数");
            for (slot, &c) in nz.iter().enumerate() {
                let code = idx[lo + slot];
                assert_eq!(code >> 1, c as u32, "列号");
                let sign = if code & 1 == 1 { 1 } else { -1 };
                assert_eq!(sign, a[r * k + c], "符号");
            }
        }
    }
}

#[test]
fn packed_kernels_match_cpu_reference() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("无 GPU adapter，跳过");
        return;
    };
    for (m, n, k, zero_pct) in [
        (1usize, 4usize, 1usize, 50),
        (3, 7, 5, 40),
        (5, 13, 33, 30),
        (7, 9, 100, 20),
        (16, 16, 64, 60),
        (9, 25, 130, 90),
    ] {
        let a = trits(m, k, m * 31 + k, zero_pct);
        let b_row: Vec<f32> = (0..k * n)
            .map(|i| ((i * 13 + 5) % 19) as f32 / 19.0 - 0.5)
            .collect();
        let b_col = to_col_major(k, n, &b_row);
        let want = cpu_ref(m, n, k, &a, &b_row);
        let plan = PackedPlan::new(&gpu, m, n, k);
        assert_eq!(plan.shape(), (m, n, k));
        assert_eq!(plan.words16(), words16(k));
        plan.set_weights(&a);
        plan.set_b_row(&b_row);
        plan.set_b_col(&b_col);
        for kernel in [PackedKernel::Packed8, PackedKernel::SparseList] {
            let got = plan.run(kernel);
            assert_close(&got, &want, &format!("{kernel:?} m={m} n={n} k={k}"));
        }
        // 网格公式：非零、覆盖全部输出。
        let (gx, gy, gz) = plan.grid(PackedKernel::Packed8);
        assert!(gx >= 1 && gy == 1 && gz == 1);
        let (sx, ..) = plan.grid(PackedKernel::SparseList);
        assert!(sx >= 1);
    }
}

#[test]
fn packed_matches_wf32_plan() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    for (m, n, k) in [(7usize, 9usize, 100usize), (16, 16, 64), (4, 12, 40)] {
        let a = trits(m, k, 77 + m, 50);
        let (ap, an) = pack_rows(&a, k);
        let b_row: Vec<f32> = (0..k * n)
            .map(|i| ((i * 7 + 3) % 13) as f32 / 13.0 - 0.5)
            .collect();
        let b_col = to_col_major(k, n, &b_row);
        let wf = Wf32Plan::new(&gpu, m, n, k, &ap, &an, &b_col);
        let want = wf.run(Some(Wf32Kernel::Scalar));
        let plan = PackedPlan::new(&gpu, m, n, k);
        plan.set_weights(&a);
        plan.set_b_row(&b_row);
        plan.set_b_col(&b_col);
        for kernel in [PackedKernel::Packed8, PackedKernel::SparseList] {
            assert_close(&plan.run(kernel), &want, &format!("{kernel:?} vs wf32"));
        }
    }
}

fn time_packed(gpu: &Wf32Gpu, plan: &PackedPlan<'_>, kernel: PackedKernel, reps: usize) -> f64 {
    let mut enc = gpu
        .device()
        .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
    plan.encode(&mut enc, kernel);
    gpu.queue().submit([enc.finish()]);
    gpu.device()
        .poll(wgpu::PollType::wait_indefinitely())
        .expect("warmup poll");
    let mut best = f64::INFINITY;
    for _ in 0..reps {
        let t0 = Instant::now();
        let mut enc = gpu
            .device()
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        plan.encode(&mut enc, kernel);
        gpu.queue().submit([enc.finish()]);
        gpu.device()
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("bench poll");
        best = best.min(t0.elapsed().as_secs_f64() * 1e3);
    }
    best
}

fn time_wf32(plan: &Wf32Plan<'_>, kernel: Wf32Kernel, reps: usize) -> f64 {
    plan.run(Some(kernel));
    let mut best = f64::INFINITY;
    for _ in 0..reps {
        let t0 = Instant::now();
        let out = plan.run(Some(kernel));
        assert!(!out.is_empty());
        best = best.min(t0.elapsed().as_secs_f64() * 1e3);
    }
    best
}

#[test]
fn sparse_kernels_scale_with_sparsity() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let (m, n, k) = (64usize, 64usize, 256usize);
    let b_row: Vec<f32> = (0..k * n)
        .map(|i| ((i * 11 + 7) % 23) as f32 / 23.0 - 0.5)
        .collect();
    let b_col = to_col_major(k, n, &b_row);
    println!("shape m={m} n={n} k={k}（毫秒，最小 5 次，含 poll）");
    println!("zero% | Packed8 | SparseList | wf32 Sparse");
    for zero_pct in [50usize, 90, 97] {
        let a = trits(m, k, zero_pct, zero_pct);
        let (ap, an) = pack_rows(&a, k);
        let want = cpu_ref(m, n, k, &a, &b_row);
        let packed = PackedPlan::new(&gpu, m, n, k);
        packed.set_weights(&a);
        packed.set_b_row(&b_row);
        packed.set_b_col(&b_col);
        let wf = Wf32Plan::new(&gpu, m, n, k, &ap, &an, &b_col);
        for kernel in [PackedKernel::Packed8, PackedKernel::SparseList] {
            assert_close(
                &packed.run(kernel),
                &want,
                &format!("zero={zero_pct} {kernel:?}"),
            );
        }
        let t8 = time_packed(&gpu, &packed, PackedKernel::Packed8, 5);
        let ts = time_packed(&gpu, &packed, PackedKernel::SparseList, 5);
        let tw = time_wf32(&wf, Wf32Kernel::Sparse, 5);
        println!("{zero_pct:>4}% | {t8:>7.3} | {ts:>10.3} | {tw:>10.3}");
        assert!(t8.is_finite() && ts.is_finite() && tw.is_finite());
    }
}
