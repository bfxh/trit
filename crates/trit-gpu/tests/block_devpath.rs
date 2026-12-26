//! 设备端量化路径的对拍：三值由 GPU 现场算出来的权重，必须和主机侧量化**完全一致**。
//!
//! 构造方式是决定性的一步：`lat = t·s`（t ∈ {−1,0,1}），于是 `lat/s` 精确回到 t，
//! 两条路径的三值必然相同，任何差异都只能来自「打包/转置写错了位」。
//! 只要这里对上，前向和反向的所有下游数字就都继承了主机路径已经验过的那套判据。

#![cfg(feature = "gpu")]

use trit_gpu::block::{Block, Cfg, Params, ProjW};
use trit_gpu::matmul_wf32::Wf32Gpu;

const T: usize = 6;
const D: usize = 8;
const F: usize = 12;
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

fn tern(seed: &mut u64, n: usize) -> Vec<i32> {
    (0..n)
        .map(|_| {
            let mut x = *seed;
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            *seed = x;
            (x % 3) as i32 - 1
        })
        .collect()
}

fn worst(a: &[f32], b: &[f32]) -> f64 {
    let m = b
        .iter()
        .map(|v| v.abs() as f64)
        .fold(0.0f64, f64::max)
        .max(1e-9);
    a.iter()
        .zip(b)
        .map(|(x, y)| (*x as f64 - *y as f64).abs() / m)
        .fold(0.0f64, f64::max)
}

#[test]
fn device_quant_matches_host() {
    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过");
            return;
        }
    };
    let mut s = 0xD00D_1234u64;
    let cfg = Cfg {
        tokens: T,
        d_model: D,
        d_ff: F,
        heads: H,
        causal: true,
    };

    // 三份投影：(out, in_) 与对应形状的随机三值/scale
    let specs = [(D, D); 4];
    let mut host_p = Vec::new();
    let mut dev_p = Vec::new();
    for (out, in_) in specs.iter().copied().chain([(F, D), (D, F)]) {
        let t = tern(&mut s, out * in_);
        let sc: Vec<f32> = (0..out).map(|j| 0.12 + (j % 5) as f32 * 0.03).collect();
        let lat: Vec<f32> = (0..out * in_).map(|i| t[i] as f32 * sc[i / in_]).collect();
        host_p.push(ProjW::new(t, sc.clone(), out, in_));
        dev_p.push(ProjW::with_lat(lat, sc, out, in_));
    }

    let g1: Vec<f32> = (0..D).map(|j| 0.9 + (j % 3) as f32 * 0.1).collect();
    let b1 = vec![0.01f32; D];
    let g2: Vec<f32> = (0..D).map(|j| 1.1 - (j % 4) as f32 * 0.05).collect();
    let b2 = vec![-0.02f32; D];

    let mk = |p: &mut Vec<ProjW>| -> Params {
        Params {
            wq: p.remove(0),
            wk: p.remove(0),
            wv: p.remove(0),
            wo: p.remove(0),
            w1: p.remove(0),
            w3: p.remove(0),
            gain1: g1.clone(),
            bias1: b1.clone(),
            gain2: g2.clone(),
            bias2: b2.clone(),
        }
    };
    let ph = mk(&mut host_p);
    let pd = mk(&mut dev_p);

    let x = rnd(&mut s, T * D, 1.0);
    let dy = rnd(&mut s, T * D, 0.5);

    let bh = Block::new(&gpu, cfg, &ph).expect("host block");
    let bd = Block::new(&gpu, cfg, &pd).expect("dev block");

    let fh = bh.forward(&x, &ph);
    let fd = bd.forward(&x, &pd);
    let e_y = worst(&fd.y, &fh.y);
    println!("前向 y：{e_y:.3e}");
    assert!(e_y < 1e-6, "设备端前向不符：{e_y:.3e}");

    let gh = bh.backward(&fh, &ph, &dy);
    let gd = bd.backward(&fd, &pd, &dy);
    for (name, a, b) in [
        ("dx", &gd.dx, &gh.dx),
        ("dwq", &gd.dwq, &gh.dwq),
        ("dw1", &gd.dw1, &gh.dw1),
        ("dw3", &gd.dw3, &gh.dw3),
        ("dsq", &gd.dsq, &gh.dsq),
        ("ds1", &gd.ds1, &gh.ds1),
        ("dgain1", &gd.dgain[0], &gh.dgain[0]),
    ] {
        let e = worst(a, b);
        println!("  {name}: {e:.3e}");
        assert!(e < 1e-6, "{name} 不符：{e:.3e}");
    }
    println!("设备端量化路径与主机路径一致");
}

/// dW 的显存路径：`backward_collect` 只记 `(dY, X)`，GEMM 由 `encode_dw` 编码、
/// 结果留在显存。这里把它读回来和主机 `dw` 比——必须逐位相同。
#[test]
fn dw_dev_matches_host() {
    let gpu = match Wf32Gpu::new() {
        Some(g) => g,
        None => {
            println!("没有可用 GPU，跳过");
            return;
        }
    };
    let mut s = 0xBEEF_4321u64;
    let cfg = Cfg {
        tokens: T,
        d_model: D,
        d_ff: F,
        heads: H,
        causal: true,
    };

    let mut ps = Vec::new();
    for (out, in_) in [(D, D); 4].iter().copied().chain([(F, D), (D, F)]) {
        let t = tern(&mut s, out * in_);
        let sc: Vec<f32> = (0..out).map(|j| 0.1 + (j % 6) as f32 * 0.02).collect();
        ps.push(ProjW::new(t, sc, out, in_));
    }
    let p = Params {
        wq: ps.remove(0),
        wk: ps.remove(0),
        wv: ps.remove(0),
        wo: ps.remove(0),
        w1: ps.remove(0),
        w3: ps.remove(0),
        gain1: vec![1.0; D],
        bias1: vec![0.0; D],
        gain2: vec![1.0; D],
        bias2: vec![0.0; D],
    };

    let x = rnd(&mut s, T * D, 1.0);
    let dy = rnd(&mut s, T * D, 0.5);
    let b = Block::new(&gpu, cfg, &p).expect("block");
    let f = b.forward(&x, &p);

    let gh = b.backward(&f, &p, &dy);
    let (gd, jobs) = b.backward_collect(&f, &p, &dy);
    assert_eq!(jobs.len(), 6, "应当收集到 6 个 dW");
    assert!(
        gd.dwq.is_empty() && gd.dw3.is_empty(),
        "显存路径不该回读 dW"
    );
    let e_dx = worst(&gd.dx, &gh.dx);
    println!("dx：{e_dx:.3e}");
    assert!(e_dx < 1e-6, "显存路径 dx 不符：{e_dx:.3e}");
    assert!(e_dx < 1e-6, "显存路径 dx 不符：{e_dx:.3e}");

    let mut worst_all = 0f64;
    for job in &jobs {
        let mut enc = gpu
            .device()
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        assert!(b.encode_dw(&mut enc, job).is_some(), "dW 计划缺失");
        gpu.queue().submit([enc.finish()]);
        let got = b.read_dw(job).expect("回读 dW");
        let want = match job.idx {
            0 => &gh.dwq,
            1 => &gh.dwk,
            2 => &gh.dwv,
            3 => &gh.dwo,
            4 => &gh.dw1,
            _ => &gh.dw3,
        };
        assert_eq!(got.len(), want.len(), "idx {} 长度", job.idx);
        let e = worst(&got, want);
        println!("  dW[{}] ({}x{}): {e:.3e}", job.idx, job.out, job.in_);
        worst_all = worst_all.max(e);
    }
    assert!(worst_all < 1e-6, "显存 dW 与主机不符：{worst_all:.3e}");
    println!("显存 dW 路径与主机一致：{worst_all:.3e}");
}
