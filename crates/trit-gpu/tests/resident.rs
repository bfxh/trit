#![cfg(all(feature = "gpu", not(target_arch = "wasm32")))]
#[path = "resident/bench.rs"]
mod bench;
use trit_gpu::{
    block::Cfg,
    matmul_wf32::Wf32Gpu,
    train_block::{TrainCfg, Trainer},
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

#[test]
fn device_weights_preserve_tape_and_gradients() {
    let Some(gpu) = Wf32Gpu::new() else { return };
    for (t, d, f, h, causal) in [(7, 12, 23, 3, true), (17, 64, 97, 4, false)] {
        let cfg = Cfg {
            tokens: t,
            d_model: d,
            d_ff: f,
            heads: h,
            causal,
        };
        let mut tr = Trainer::new(&gpu, cfg, &TrainCfg::default(), 17).unwrap();
        for step in 0..2 {
            let x: Vec<_> = (0..t * d)
                .map(|i| ((i * 7 + step) % 31) as f32 / 31. - 0.5)
                .collect();
            let p = tr.params();
            let b = tr.block();
            let old = b.forward_stages(&x, &p).0;
            let g = b.backward(&old, &p, &x);
            close(&b.infer(&x, &p), &old.y, "infer");
            let new = b.forward(&x, &p);
            let grad = b.backward(&new, &p, &x);
            macro_rules! compare {($a:ident,$b:ident,$($field:ident),*)=>{$(close(&$a.$field,&$b.$field,stringify!($field));)*}}
            compare!(
                new, old, ln1, q_pre, k_pre, v_pre, attn, o_pre, x1, ln2, f1_pre, h, f3_pre, ffn, y
            );
            compare!(
                grad, g, dx, dwq, dwk, dwv, dwo, dw1, dw3, dsq, dsk, dsv, dso, ds1, ds3
            );
            for layer in 0..2 {
                close(&grad.dgain[layer], &g.dgain[layer], "dgain");
                close(&grad.dbias[layer], &g.dbias[layer], "dbias");
            }
            assert!(tr.train_step(&x, &x).0.is_finite());
        }
    }
}

#[test]
fn async_window_preserves_fifo_training_order() {
    let Some(gpu) = Wf32Gpu::new() else { return };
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
    let batches: Vec<_> = (0..3)
        .map(|step| {
            let x: Vec<_> = (0..cfg.tokens * cfg.d_model)
                .map(|i| ((i * 13 + step * 7) % 37) as f32 / 37. - 0.5)
                .collect();
            let target: Vec<_> = x.iter().map(|v| v * 0.25).collect();
            (x, target)
        })
        .collect();
    let want: Vec<_> = batches.iter().map(|(x, y)| seq.train_step(x, y)).collect();
    let mut got = Vec::new();
    let mut window = pip.training_window(2);
    for (x, y) in &batches {
        if !window.try_submit(x, y) {
            got.push(window.wait_read());
            assert!(window.try_submit(x, y));
        }
    }
    while window.pending() > 0 {
        got.push(window.try_read().unwrap_or_else(|| window.wait_read()));
    }
    assert_eq!(window.try_read(), None);
    window.finish();
    assert_eq!(pip.steps(), seq.steps());
    assert_eq!(got.len(), want.len());
    for (a, (b, _)) in got.iter().zip(&want) {
        assert!((a - b).abs() < 2e-5, "async loss {a} != sequential {b}");
    }
}

#[test]
fn window_gradients_and_checkpoint_resume() {
    let Some(gpu) = Wf32Gpu::new() else { return };
    for (t, d, f, h, causal) in [(7, 12, 23, 3, true), (17, 32, 65, 4, false)] {
        let cfg = Cfg {
            tokens: t,
            d_model: d,
            d_ff: f,
            heads: h,
            causal,
        };
        let tc = TrainCfg {
            warmup: 3,
            total_steps: 11,
            wd: 0.01,
            ..Default::default()
        };
        let mut seq = Trainer::new(&gpu, cfg, &tc, 17).unwrap();
        let mut pip = Trainer::new(&gpu, cfg, &tc, 17).unwrap();
        let x: Vec<_> = (0..t * d)
            .map(|i| ((i * 7 + 11) % 31) as f32 / 31. - 0.5)
            .collect();
        let y: Vec<_> = x.iter().rev().copied().collect();
        seq.train_step(&y, &x);
        pip.train_step(&y, &x);
        let want = seq.train_step(&x, &y).0;
        {
            let mut win = pip.training_window(3);
            assert!(win.try_submit(&x, &y));
            close(&[win.wait_read()], &[want], "partial window");
        }
        for idx in 0..6 {
            let job = trit_gpu::block::DwJob {
                idx,
                dy: vec![],
                x: vec![],
                out: 0,
                in_: 0,
                staged: true,
            };
            close(
                &pip.block().read_dw(&job).unwrap(),
                &seq.block().read_dw(&job).unwrap(),
                &format!("dw{idx}"),
            );
        }
        let compare = |a: &Trainer<'_>, b: &Trainer<'_>| {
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
        };
        compare(&pip, &seq);
        let mut win = pip.training_window(2);
        assert!(win.try_submit(&y, &x));
        assert!(win.try_submit(&x, &y));
        assert!(!win.try_submit(&y, &y));
        drop(win); // Both loss callbacks are outstanding. Updates must still commit.
        seq.train_step(&y, &x);
        seq.train_step(&x, &y);
        assert_eq!(pip.steps(), 4);
        compare(&pip, &seq);
        close(
            &pip.train_step(&x, &y).1,
            &seq.train_step(&x, &y).1,
            "resumed y",
        );
        compare(&pip, &seq);
    }
}
