//! 完整 block 的真训练。两个测试各判一件事，缺一不可。
//!
//! `ln_target_reachable`——**决定性**测试。目标由同一份参数、只把 LN 的 gain/bias 挪一下
//! 生成，于是最优解在学生的参数化里**精确可达**（lat/s 一点不动，只动 LN）。这种目标下
//! 反向链、直通估计器、Adam 三者任一有错，loss 都下不去。它不考验量化，只考验「学习机制」。
//!
//! `random_teacher_descends`——**现实性**测试。目标是另一个随机三值 block 的输出，学生从
//! 另一起点拟合。这个任务的最优解只能靠离散跳变逼近：前向对 2048 个 latent 是分段常数，
//! 连续可调的自由度只有 96 个 scale 加 64 个 LN 参数。所以它不该收敛到 0，判据只要求
//! 真降两个量级，用来证明「大规模、六个投影、两条残差都在动」。

#![cfg(feature = "gpu")]

use std::time::Instant;
use trit_gpu::block::{Block, Cfg, Params};
use trit_gpu::matmul_wf32::Wf32Gpu;
use trit_gpu::train_block::{TrainCfg, Trainer};

const T: usize = 8;
const D: usize = 16;
const F: usize = 32;
const H: usize = 2;

fn rnd(seed: &mut u64, n: usize, scale: f32) -> Vec<f32> {
    (0..n)
        .map(|_| {
            let mut x = *seed;
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            *seed = x;
            ((x >> 11) as f64 / (1u64 << 53) as f64 * 2.0 - 1.0) as f32 * scale
        })
        .collect()
}

fn cfg() -> Cfg {
    Cfg {
        tokens: T,
        d_model: D,
        d_ff: F,
        heads: H,
        causal: true,
    }
}

#[test]
fn ln_target_reachable() {
    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过");
            return;
        }
    };
    let mut s = 0x1EA5_7000u64;
    let x = rnd(&mut s, T * D, 1.0);

    // 冻结三值权重与 scale，只让 LN 动：最优解精确可达、曲面平滑
    let tc = TrainCfg {
        lr_w: 0.0,
        lr_s: 0.0,
        lr_ln: 0.02,
        total_steps: 2000,
        ..TrainCfg::default()
    };
    let mut student = match Trainer::new(&gpu, cfg(), &tc, 4242) {
        Some(t) => t,
        None => return,
    };

    // 目标：同一份参数，只把 LN 挪一下。学生必须能精确走到这里。
    let mut tp: Params = student.params();
    for j in 0..D {
        tp.gain1[j] *= 1.0 + 0.15 * ((j % 3) as f32 - 1.0);
        tp.bias1[j] += 0.05 * ((j % 4) as f32 - 1.5);
        tp.gain2[j] *= 1.0 - 0.12 * ((j % 5) as f32 - 2.0);
        tp.bias2[j] -= 0.04 * ((j % 2) as f32);
    }
    let blk = match Block::new(&gpu, cfg(), &tp) {
        Some(b) => b,
        None => return,
    };
    let target = blk.forward(&x, &tp).y;

    let l0 = student.eval(&x, &target);
    println!("[LN 目标] 初始 loss {l0:.6e}");

    for step in 1..=2000 {
        let (l, _) = student.train_step(&x, &target);
        if matches!(step, 1 | 10 | 50 | 200 | 600 | 1000 | 1500 | 2000) {
            println!("  step {step:>3}: {l:.6e}");
        }
    }
    let ev = student.eval(&x, &target);
    println!("[LN 目标] {l0:.6e} -> {ev:.6e}，降 {:.0} 倍", l0 / ev);
    // 加了余弦衰减之后是单调下降：600 步 4.79e-6、1000 步 6.86e-7、1500 步 1.91e-7、
    // 2000 步 1.49e-7。对比恒定学习率在 600 步 3.6e-6、900 步反而回到 2.3e-5。
    // 这里锁 1e-6（六个量级），留约 7 倍余量。
    assert!(ev < l0 * 1e-6, "LN 目标没收敛：{l0:.3e} -> {ev:.3e}");
}

#[test]
fn random_teacher_descends() {
    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过");
            return;
        }
    };
    let mut s = 0x7EA3_11A9u64;
    let x = rnd(&mut s, T * D, 1.0);

    let teacher = match Trainer::new(&gpu, cfg(), &TrainCfg::default(), 12345) {
        Some(t) => t,
        None => return,
    };
    let target = teacher.forward(&x).y;

    let tc = TrainCfg {
        lr_w: 0.04,
        lr_s: 0.01,
        lr_ln: 0.02,
        ..TrainCfg::default()
    };
    let mut student = match Trainer::new(&gpu, cfg(), &tc, 98765) {
        Some(t) => t,
        None => return,
    };
    let (tn, ts, tl) = student.param_count();
    println!("学生参数量：三值 {tn}  步长 {ts}  LN {tl}");

    let l0 = student.eval(&x, &target);
    println!("初始 loss {l0:.6e}");

    let t0 = Instant::now();
    for step in 1..=1000 {
        let (l, _) = student.train_step(&x, &target);
        if matches!(
            step,
            1 | 3 | 5 | 10 | 20 | 50 | 100 | 200 | 400 | 700 | 1000
        ) {
            println!("step {step:>4}: loss {l:.6e}");
        }
    }
    let dt = t0.elapsed().as_secs_f64();
    let ev = student.eval(&x, &target);
    println!(
        "1000 步 {dt:.3}s，{:.2} ms/步，{} token/s（T={T}, D={D}）",
        dt / 1000.0 * 1e3,
        (1000.0 * T as f64 / dt) as u64
    );
    println!("loss {l0:.6e} -> {ev:.6e}，降 {:.0} 倍", l0 / ev);

    assert!(ev < l0 * 1e-2, "没降下来：{l0:.3e} -> {ev:.3e}");
}
