//! 常驻训练窗口的 GPU 侧 loss 统计（`StatsWindow`）与延迟 checkpoint（`finish_async`）。
#![cfg(all(feature = "gpu", not(target_arch = "wasm32")))]

use trit_gpu::{
    block::Cfg,
    matmul_wf32::Wf32Gpu,
    train_block::{StatsSnapshot, TrainCfg, Trainer},
};

fn close(a: &[f32], b: &[f32], name: &str) {
    assert_eq!(a.len(), b.len());
    let scale = b.iter().map(|v| v.abs()).fold(1.0, f32::max);
    for (i, (x, y)) in a.iter().zip(b).enumerate() {
        assert!(
            x.is_finite() && y.is_finite() && (x - y).abs() <= scale * 2e-5,
            "{name}[{i}]: {x} vs {y}"
        );
    }
}

fn compare_params(a: &Trainer<'_>, b: &Trainer<'_>) {
    let (a, b) = (a.params(), b.params());
    for (x, y) in [
        (&a.wq, &b.wq),
        (&a.wk, &b.wk),
        (&a.wv, &b.wv),
        (&a.wo, &b.wo),
        (&a.w1, &b.w1),
        (&a.w3, &b.w3),
    ] {
        close(&x.s, &y.s, "scale");
    }
    for (x, y) in [
        (&a.gain1, &b.gain1),
        (&a.bias1, &b.bias1),
        (&a.gain2, &b.gain2),
        (&a.bias2, &b.bias2),
    ] {
        close(x, y, "LN");
    }
}

fn batches(cfg: Cfg) -> Vec<(Vec<f32>, Vec<f32>)> {
    (0..5)
        .map(|step| {
            let x: Vec<f32> = (0..cfg.tokens * cfg.d_model)
                .map(|i| ((i * 13 + step * 7) % 37) as f32 / 37. - 0.5)
                .collect();
            let target: Vec<f32> = x.iter().map(|v| v * 0.25).collect();
            (x, target)
        })
        .collect()
}

fn wait_checkpoint(mut pc: trit_gpu::train_block::PendingCheckpoint<'_, '_>) {
    let mut ready = false;
    for _ in 0..20_000 {
        if pc.is_ready() {
            ready = true;
            break;
        }
        std::thread::yield_now();
    }
    if !ready {
        pc.wait();
    }
}

#[test]
fn stats_window_folds_losses_on_device_and_matches_sequential() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("无 GPU adapter，跳过");
        return;
    };
    let cfg = Cfg {
        tokens: 4,
        d_model: 8,
        d_ff: 12,
        heads: 2,
        causal: true,
    };
    let tc = TrainCfg::default();
    let mut seq = Trainer::new(&gpu, cfg, &tc, 91).unwrap();
    let mut pip = Trainer::new(&gpu, cfg, &tc, 91).unwrap();
    let data = batches(cfg);
    let want: Vec<f32> = data.iter().map(|(x, y)| seq.train_step(x, y).0).collect();

    let mut stats = trit_gpu::train_block::StatsWindow::new(pip.training_window(2), 2);
    let mut snaps: Vec<StatsSnapshot> = Vec::new();
    for (x, y) in &data {
        assert!(stats.try_submit(x, y), "统计窗口不因读回槽位阻塞");
        if let Some(s) = stats.maybe_sync() {
            snaps.push(s);
        }
    }
    // 5 步、每 2 步同步：前 4 步 2 次快照，剩 1 步在 pending 里。
    assert_eq!(snaps.len(), 2);
    assert_eq!(stats.pending(), 1);
    let tail = stats.sync_stats();
    assert_eq!(tail.steps, 1);
    assert!((tail.mean - want[4]).abs() <= 2e-4 * (1.0 + want[4].abs()));
    assert!((tail.rms - want[4].abs()).abs() <= 2e-4 * (1.0 + want[4].abs()));
    for (i, s) in snaps.iter().enumerate() {
        let (a, b) = (want[2 * i], want[2 * i + 1]);
        assert_eq!(s.steps, 2, "快照 {i} 步数");
        let sum = a + b;
        let mean = 0.5 * sum;
        let rms = (0.5 * (a * a + b * b)).sqrt();
        let tol = 2e-4 * (1.0 + sum.abs());
        assert!(
            (s.sum - sum).abs() <= tol,
            "快照 {i} sum {} vs {sum}",
            s.sum
        );
        assert!(
            (s.mean - mean).abs() <= tol,
            "快照 {i} mean {} vs {mean}",
            s.mean
        );
        assert!(
            (s.rms - rms).abs() <= 1e-3 * (1.0 + rms),
            "快照 {i} rms {} vs {rms}",
            s.rms
        );
    }
    assert_eq!(stats.pending(), 0);

    // 延迟 checkpoint：先非阻塞轮询 is_ready，再等待；随后主机 trainer 必须与串行一致。
    let pc = stats.finish_async();
    wait_checkpoint(pc);
    assert_eq!(pip.steps(), seq.steps());
    assert_eq!(pip.steps(), 5);
    compare_params(&pip, &seq);
    // 恢复后的下一步也与串行一致。
    let (x, y) = &data[0];
    let (la, lb) = (pip.train_step(x, y).0, seq.train_step(x, y).0);
    close(&[la], &[lb], "resumed loss");
    compare_params(&pip, &seq);
}

#[test]
fn finish_async_checkpoint_and_drop_fallback_match_sequential() {
    let Some(gpu) = Wf32Gpu::new() else {
        return;
    };
    let cfg = Cfg {
        tokens: 3,
        d_model: 8,
        d_ff: 10,
        heads: 2,
        causal: false,
    };
    let tc = TrainCfg::default();
    let data = batches(cfg);
    // 路径 A：finish_async + wait。
    let mut seq = Trainer::new(&gpu, cfg, &tc, 7).unwrap();
    let mut pip = Trainer::new(&gpu, cfg, &tc, 7).unwrap();
    seq.train_step(&data[0].0, &data[0].1);
    pip.train_step(&data[0].0, &data[0].1);
    {
        let mut win = pip.training_window(2);
        assert!(win.try_submit(&data[1].0, &data[1].1));
        assert!(win.try_submit(&data[2].0, &data[2].1));
        let pc = win.finish_async();
        wait_checkpoint(pc);
    }
    seq.train_step(&data[1].0, &data[1].1);
    seq.train_step(&data[2].0, &data[2].1);
    assert_eq!(pip.steps(), seq.steps());
    compare_params(&pip, &seq);

    // 路径 B：finish_async 后直接 drop，Drop 必须同步兜底。
    let mut seq2 = Trainer::new(&gpu, cfg, &tc, 7).unwrap();
    let mut pip2 = Trainer::new(&gpu, cfg, &tc, 7).unwrap();
    seq2.train_step(&data[0].0, &data[0].1);
    pip2.train_step(&data[0].0, &data[0].1);
    {
        let mut win = pip2.training_window(2);
        assert!(win.try_submit(&data[3].0, &data[3].1));
        let pc = win.finish_async();
        drop(pc);
    }
    seq2.train_step(&data[3].0, &data[3].1);
    assert_eq!(pip2.steps(), seq2.steps());
    compare_params(&pip2, &seq2);
}
