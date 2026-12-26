#![cfg(feature = "gpu")]
//! 主机版 Adam（`host_adam`）与 GPU 版 Adam（`adam`）的对拍。
//!
//! 两者算式完全一样，唯一差别是 WGSL 编译器可以把 `a*b + c` 合成一条 fma，
//! 而主机侧分两次舍入。所以这里要看的不是「是否逐位相同」，而是**差多少**：
//! 单步之内应当只有最后一位的差别（rel < 1e-6），步数一多才会被优化轨迹放大。

use trit_gpu::adam::Adam;
use trit_gpu::host_adam::HostAdam;
use trit_gpu::matmul_wf32::Wf32Gpu;

fn rnd(seed: &mut u64) -> f32 {
    *seed = seed
        .wrapping_mul(6364136223846793005)
        .wrapping_add(1442695040888963407);
    let u = ((*seed >> 33) as u32) as f32 / (u32::MAX >> 1) as f32;
    (u - 1.0) * 2.0
}

fn run(n: usize, steps: usize) {
    let gpu = Wf32Gpu::new().expect("没有 GPU");
    let mut seed = 12345u64;
    let w0: Vec<f32> = (0..n).map(|_| rnd(&mut seed) * 0.5).collect();
    let gs: Vec<Vec<f32>> = (0..steps)
        .map(|_| (0..n).map(|_| rnd(&mut seed) * 0.01).collect())
        .collect();

    let mut h = HostAdam::new(n, 0.02, 0.9, 0.999, 1e-8, 0.0);
    let mut dev =
        Adam::new(gpu.device(), gpu.queue(), n, 0.02, 0.9, 0.999, 1e-8, 0.0).expect("adam");

    let mut wh = w0.clone();
    let mut wd = w0.clone();
    let mut first = true;
    for g in &gs {
        wh = h.step(&wh, g);
        wd = dev.step(&wd, g);
        if first {
            let mx = wh
                .iter()
                .zip(&wd)
                .map(|(a, b)| (a - b).abs())
                .fold(0.0f32, f32::max);
            let scl = wh.iter().map(|v| v.abs()).fold(0.0f32, f32::max).max(1e-30);
            println!("n={n:5} 第 1 步 max|Δ| {:.3e}（相对 {:.3e}）", mx, mx / scl);
            first = false;
        }
    }
    let mx = wh
        .iter()
        .zip(&wd)
        .map(|(a, b)| (a - b).abs())
        .fold(0.0f32, f32::max);
    let scl = wd.iter().map(|v| v.abs()).fold(0.0f32, f32::max).max(1e-30);
    println!(
        "n={n:5} {steps:3} 步后 max|Δ| {:.3e}（相对 {:.3e}）",
        mx,
        mx / scl
    );
}

#[test]
fn host_vs_device() {
    run(512, 1);
    run(512, 20);
    run(1376, 1);
    run(1376, 20);
}
