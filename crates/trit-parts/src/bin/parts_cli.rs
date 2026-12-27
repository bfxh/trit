//! 多后端推理命令：`parts-cli infer --dir <夹具> --backends refcpu,wgpu`
//!
//! 判据（与 `docs/plans/MULTI-CHIP.md` §5 一致）：
//! - G1 逐元素：各后端与参考的 `max|Δlogit|` 记录在案；
//! - G2 任务：平面 argmax 一致率 ≥ 0.995 才算通过。

use std::path::PathBuf;
use std::time::Instant;

use trit_parts::model::{Backend, RefCpu, TriModel, compare, compare_nhwc};
#[cfg(feature = "gpu")]
use trit_parts::parts::PartList;
#[cfg(feature = "gpu")]
use trit_parts::tpm::TpmModel;
use trit_parts::weights::Tensors;

fn read_f32(path: &std::path::Path) -> Vec<f32> {
    let raw = std::fs::read(path).unwrap_or_else(|e| {
        trit_log::error!("{}: {e}", path.display());
        std::process::exit(1);
    });
    raw.as_chunks::<4>()
        .0
        .iter()
        .map(|c| f32::from_le_bytes(*c))
        .collect()
}

fn main() {
    let argv: Vec<String> = std::env::args().skip(1).collect();
    let cmd = argv.first().map(String::as_str).unwrap_or("");
    if !matches!(cmd, "infer" | "export" | "run" | "batch" | "pipeline") {
        eprintln!(
            "用法:
  parts-cli infer --dir <夹具> [--backends refcpu,wgpu]
  parts-cli export --state <state.bin> --out <model.tpm> [--channels 16]
  parts-cli run --model <model.tpm> --image <png> --manifest <parts.json> --out <dir>
  parts-cli pipeline --model <tpm> --manifest <json> --image <png> --out <dir> [--bank <ood>] [--framing <tpf>] [--depth <npy> --meta <json>]"
        );
        std::process::exit(2);
    }
    if cmd == "export" {
        export(&argv);
        return;
    }
    if cmd == "run" {
        run(&argv);
        return;
    }
    if cmd == "batch" {
        batch(&argv);
        return;
    }
    if cmd == "pipeline" {
        pipeline(&argv);
        return;
    }
    let mut dir = PathBuf::from("../trit-data/parts-parity");
    let mut backends = String::from("refcpu,wgpu");
    let mut i = 1;
    while i < argv.len() {
        match argv[i].as_str() {
            "--dir" => {
                dir = PathBuf::from(&argv[i + 1]);
                i += 2;
            }
            "--backends" => {
                backends = argv[i + 1].clone();
                i += 2;
            }
            other => {
                eprintln!("未知参数 {other}");
                std::process::exit(2);
            }
        }
    }

    let t = Tensors::load(&dir).unwrap_or_else(|e| {
        trit_log::error!("权重读取失败: {e}");
        std::process::exit(1);
    });
    let x = read_f32(&dir.join("input.bin"));
    let res = (x.len() / 3).isqrt() as u32;
    let want = read_f32(&dir.join("logits_trit_py.bin")); // PyTorch 同一套三值量化的输出
    println!("输入 {res}²×3，后端 {backends}");

    let mut outs: Vec<(String, Vec<f32>, f64)> = Vec::new();
    for name in backends.split(',').map(str::trim).filter(|s| !s.is_empty()) {
        let t0 = Instant::now();
        let out = match name {
            "refcpu" => {
                let m = TriModel::from_tensors(&t).unwrap_or_else(|e| {
                    trit_log::error!("建模型失败: {e}");
                    std::process::exit(1);
                });
                let mut b = RefCpu::new(m);
                b.forward(&x, res)
            }
            #[cfg(feature = "gpu")]
            "wgpu" => {
                let mut b = trit_parts::backend_wgpu::WgpuBackend::new(&t)
                    .unwrap_or_else(|e| panic!("wgpu 后端不可用: {e}"));
                b.forward(&x, res)
            }
            #[cfg(not(feature = "gpu"))]
            "wgpu" => Err("本构建未启用 gpu feature".into()),
            other => Err(format!("未知后端 {other}")),
        };
        let ms = t0.elapsed().as_secs_f64() * 1000.0;
        match out {
            Ok(v) => {
                let (agree, maxd) = compare(&v, &want, res);
                println!(
                    "[{name}] {ms:8.1} ms  平面 argmax {agree:.6}  与 PyTorch 三值 max|Δ| {maxd:.3e}"
                );
                outs.push((name.to_string(), v, ms));
            }
            Err(e) => trit_log::warn!("[{name}] 跳过：{e}"),
        }
    }

    // 后端互相对拍（G1/G2）
    if outs.len() >= 2 {
        let (n0, v0, _) = &outs[0];
        for (n1, v1, _) in &outs[1..] {
            let (agree, maxd) = compare_nhwc(v1, v0, res);
            println!("[{n0} ↔ {n1}] 平面 argmax {agree:.6}  max|Δ| {maxd:.3e}");
            if agree < 0.995 {
                trit_log::error!("G2 判红：{n0} 与 {n1} 的 argmax 一致率 {agree:.6} < 0.995");
                std::process::exit(1);
            }
        }
    }
}

// ---------------------------------------------------------------- export / run

/// `export --state <TPNT3> --out <TPM1>`：导出部署包（只含 q/scale/γ/β/bias）。
#[cfg(feature = "gpu")]
fn export(argv: &[String]) {
    let mut state = None;
    let mut out = None;
    let mut channels: Option<u32> = None;
    let mut i = 1;
    while i < argv.len() {
        match argv[i].as_str() {
            "--state" => {
                state = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--out" => {
                out = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--channels" => {
                channels = Some(argv[i + 1].parse().unwrap_or_else(|_| {
                    trit_log::error!("--channels 非整数");
                    std::process::exit(2);
                }));
                i += 2;
            }
            other => {
                eprintln!("未知参数 {other}");
                std::process::exit(2);
            }
        }
    }
    let (state, out) = match (state, out) {
        (Some(a), Some(b)) => (a, b),
        _ => {
            eprintln!("export 需要 --state 与 --out");
            std::process::exit(2);
        }
    };
    let (net, step, _) = trit_parts::state::load(&state).unwrap_or_else(|e| {
        trit_log::error!("读存档失败: {e}");
        std::process::exit(1);
    });
    let mut m = trit_parts::tpm::from_net(&net);
    if let Some(c) = channels {
        m = m.truncate_head(c);
    }
    m.save(&out).unwrap_or_else(|e| {
        trit_log::error!("写部署包失败: {e}");
        std::process::exit(1);
    });
    let n: usize = m.layers.iter().map(|l| l.q.len()).sum();
    println!(
        "已导出 {}（step {step}，{} 层，{} 个三值权重）",
        out.display(),
        m.layers.len(),
        n
    );
}

#[cfg(not(feature = "gpu"))]
fn export(_argv: &[String]) {
    trit_log::warn!("本构建未启用 gpu feature，无法读训练存档；请在带 gpu 的构建里导出");
    std::process::exit(2);
}

/// `run --model <TPM1> --image <png> --manifest <json> --out <dir>`：
/// 单帧推理 → 清单约束解码 → 写 `ids.bin`（u32 LE）与 `ids.pgm`（16 位灰度，可直接看）。
#[cfg(feature = "gpu")]
fn run(argv: &[String]) {
    use trit_parts::data::read_rgb;

    let mut model = None;
    let mut image = None;
    let mut manifest = None;
    let mut outdir = PathBuf::from(".");
    let mut backend = String::from("wgpu");
    let mut max_part: f64 = 0.6;
    let mut min_part: f64 = 0.003;
    let mut i = 1;
    while i < argv.len() {
        match argv[i].as_str() {
            "--model" => {
                model = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--image" => {
                image = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--manifest" => {
                manifest = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--out" => {
                outdir = PathBuf::from(&argv[i + 1]);
                i += 2;
            }
            "--backend" => {
                backend = argv[i + 1].clone();
                i += 2;
            }
            "--max-part" => {
                max_part = argv[i + 1].parse().unwrap_or(max_part);
                i += 2;
            }
            "--min-part" => {
                min_part = argv[i + 1].parse().unwrap_or(min_part);
                i += 2;
            }
            other => {
                eprintln!("未知参数 {other}");
                std::process::exit(2);
            }
        }
    }
    let (model, image, manifest) = match (model, image, manifest) {
        (Some(a), Some(b), Some(c)) => (a, b, c),
        _ => {
            eprintln!("run 需要 --model / --image / --manifest");
            std::process::exit(2);
        }
    };
    let tpm = TpmModel::load(&model).unwrap_or_else(|e| {
        trit_log::error!("读部署包失败: {e}");
        std::process::exit(1);
    });
    let pl = PartList::load(&manifest).unwrap_or_else(|e| {
        trit_log::error!("读清单失败: {e}");
        std::process::exit(1);
    });
    // 推理只吃 RGB：不要求 seg 标签（用户给的图必然没有）
    let (w, _h, rgb) = read_rgb(&image).unwrap_or_else(|e| {
        trit_log::error!("读图失败: {e}");
        std::process::exit(1);
    });
    let res = w as u32;

    let t0 = std::time::Instant::now();
    let out = match backend.as_str() {
        "refcpu" => {
            let mut b = RefCpu::new(tpm.to_tri());
            b.forward(&rgb, res)
        }
        _ => {
            let mut b = trit_parts::backend_wgpu::WgpuBackend::from_tpm(&tpm)
                .unwrap_or_else(|e| panic!("wgpu 后端不可用: {e}"));
            b.forward(&rgb, res)
        }
    }
    .unwrap_or_else(|e| {
        trit_log::error!("推理失败: {e}");
        std::process::exit(1);
    });
    let ms = t0.elapsed().as_secs_f64() * 1000.0;

    let hw = trit_parts::dims::pixels(res as usize, res as usize);
    assert_eq!(out.len() % hw, 0, "输出长度不是 hw 的整数倍");
    let ch = out.len() / hw;
    assert!(ch > pl.k * 3, "输出通道 {ch} 少于 k*3+1");
    if std::env::var("DEBUG_CLI").is_ok() {
        let vpos = (0..hw).filter(|&p| out[p * ch + pl.k * 3] > 0.0).count();
        println!(
            "dbg: out.len {} (hw*ch {}), valid>0 {}，首像素 logits {:?}",
            out.len(),
            hw * ch,
            vpos,
            &out[0..ch.min(out.len())]
        );
    }
    let mut ids = vec![0u32; hw];
    let mut parts = 0usize;
    let mut unk = 0usize;
    for p in 0..hw {
        let vpred = out[p * ch + pl.k * 3] > 0.0;
        if !vpred {
            continue;
        }
        parts += 1;
        let id = pl.decode_constrained(&out[p * ch..p * ch + pl.k * 3]);
        ids[p] = id;
        if !pl.contains(id) {
            unk += 1;
        }
    }
    let frac = parts as f64 / hw as f64;
    if frac > max_part || frac < min_part {
        let (f, lo, hi) = (frac, min_part, max_part);
        trit_log::error!(
            "⚠️ 域外嫌疑：部件占比 {f:.3} 不在 [{lo:.3}, {hi:.3}]；输出仍写出，勿直接下游使用"
        );
    }
    trit_fsguard::dir::ensure_dir(&outdir, "输出目录").ok();
    let bin: Vec<u8> = ids.iter().flat_map(|v| v.to_le_bytes()).collect();
    trit_fsguard::save::write(outdir.join("ids.bin"), bin, "输出").ok();
    let mut pgm = format!(
        "P5
{res} {res}
65535
"
    )
    .into_bytes();
    for &id in &ids {
        pgm.extend_from_slice(&(id as u16).to_be_bytes());
    }
    trit_fsguard::save::write(outdir.join("ids.pgm"), pgm, "输出").ok();
    println!(
        "{}  {}²  后端 {backend}  {ms:.1} ms  部件像素 {parts}（{:.2}%）  不同 id {}  清单外 {unk}",
        image.display(),
        res,
        100.0 * parts as f64 / hw as f64,
        {
            let mut u: Vec<u32> = ids.iter().copied().filter(|&v| v > 0).collect();
            u.sort_unstable();
            u.dedup();
            u.len()
        }
    );
    println!(
        "输出：{} 与 {}",
        outdir.join("ids.bin").display(),
        outdir.join("ids.pgm").display()
    );
}

#[cfg(not(feature = "gpu"))]
fn run(_argv: &[String]) {
    trit_log::warn!("本构建未启用 gpu feature；请用带 gpu 的构建，或 --backend refcpu");
    std::process::exit(2);
}

/// `batch --model <TPM1> --dir <rgb 目录> --manifest <json> --out <dir>`：
/// 整目录批量推理（管线用）。每帧写 `<stem>.ids.bin`（u32 LE）。
#[cfg(feature = "gpu")]
fn batch(argv: &[String]) {
    use trit_parts::api::{infer_ids, wgpu_from_tpm};
    use trit_parts::data::read_rgb;

    let mut model = None;
    let mut dir = None;
    let mut manifest = None;
    let mut outdir = PathBuf::from(".");
    let mut i = 1;
    while i < argv.len() {
        match argv[i].as_str() {
            "--model" => {
                model = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--dir" => {
                dir = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--manifest" => {
                manifest = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--out" => {
                outdir = PathBuf::from(&argv[i + 1]);
                i += 2;
            }
            other => {
                eprintln!("未知参数 {other}");
                std::process::exit(2);
            }
        }
    }
    let (model, dir, manifest) = match (model, dir, manifest) {
        (Some(a), Some(b), Some(c)) => (a, b, c),
        _ => {
            eprintln!("batch 需要 --model / --dir / --manifest");
            std::process::exit(2);
        }
    };
    let tpm = TpmModel::load(&model).unwrap_or_else(|e| {
        trit_log::error!("读部署包失败: {e}");
        std::process::exit(1);
    });
    let parts = PartList::load(&manifest).unwrap_or_else(|e| {
        trit_log::error!("读清单失败: {e}");
        std::process::exit(1);
    });
    let mut b = wgpu_from_tpm(&tpm).unwrap_or_else(|e| panic!("wgpu 后端不可用: {e}"));
    std::fs::create_dir_all(&outdir).ok();
    let mut pngs: Vec<PathBuf> = std::fs::read_dir(&dir)
        .map(|it| {
            it.filter_map(|e| e.ok())
                .map(|e| e.path())
                .filter(|p| p.extension().is_some_and(|x| x == "png"))
                .collect()
        })
        .unwrap_or_default();
    pngs.sort();
    let t0 = std::time::Instant::now();
    let (mut frames, mut parts_px) = (0usize, 0usize);
    for p in &pngs {
        let (w, _h, rgb) = match read_rgb(p) {
            Ok(v) => v,
            Err(e) => {
                trit_log::warn!("跳过 {}: {e}", p.display());
                continue;
            }
        };
        let ids = match infer_ids(&mut b, &rgb, w as u32, &parts) {
            Ok(v) => v,
            Err(e) => {
                trit_log::error!("推理失败 {}: {e}", p.display());
                continue;
            }
        };
        parts_px += ids.iter().filter(|&&v| v > 0).count();
        let bin: Vec<u8> = ids.iter().flat_map(|v| v.to_le_bytes()).collect();
        let stem = p
            .file_stem()
            .unwrap_or_default()
            .to_string_lossy()
            .to_string();
        trit_fsguard::save::write(outdir.join(format!("{stem}.ids.bin")), bin, "输出").ok();
        frames += 1;
    }
    let ms = t0.elapsed().as_secs_f64() * 1000.0;
    println!(
        "批处理 {frames} 帧（{:.1} ms/帧），部件像素合计 {parts_px}，输出 {}",
        if frames > 0 { ms / frames as f64 } else { 0.0 },
        outdir.display()
    );
}

#[cfg(not(feature = "gpu"))]
fn batch(_argv: &[String]) {
    trit_log::warn!("本构建未启用 gpu feature");
    std::process::exit(2);
}

/// `pipeline`：一次跑完「域外闸门 → 部件 id 图 →（可选）点云」。
/// 域外时打印拒绝并以退出码 4 返回（`--force` 可强制继续）。
#[cfg(feature = "gpu")]
fn pipeline(argv: &[String]) {
    use trit_parts::api::{decode_ids, forward_logits_feats};
    use trit_parts::data::{read_rgb, resize_rgb};
    use trit_parts::geo::{Camera, clouds, write_ply};
    use trit_parts::net::Net;
    use trit_parts::ood::{Bank, FramingBand, features_from_logits, features_v2, framing_stats};

    let mut model = None;
    let mut manifest = None;
    let mut image = None;
    let mut outdir = PathBuf::from(".");
    let mut bank_p = None;
    let mut depth_p = None;
    let mut meta_p = None;
    let mut force = false;
    let mut threshold = 0.5f32;
    let mut framing_p = None;
    let mut mesh = false;
    let mut cell = 0.01f32;
    let mut i = 1;
    while i < argv.len() {
        match argv[i].as_str() {
            "--model" => {
                model = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--manifest" => {
                manifest = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--image" => {
                image = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--out" => {
                outdir = PathBuf::from(&argv[i + 1]);
                i += 2;
            }
            "--bank" => {
                bank_p = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--depth" => {
                depth_p = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--meta" => {
                meta_p = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--threshold" => {
                threshold = argv[i + 1].parse().unwrap_or(threshold);
                i += 2;
            }
            "--framing" => {
                framing_p = Some(PathBuf::from(&argv[i + 1]));
                i += 2;
            }
            "--force" => {
                force = true;
                i += 1;
            }
            "--mesh" => {
                mesh = true;
                i += 1;
            }
            "--cell" => {
                cell = argv[i + 1].parse().unwrap_or(cell);
                i += 2;
            }
            other => {
                eprintln!("未知参数 {other}");
                std::process::exit(2);
            }
        }
    }
    let (model, manifest, image) = match (model, manifest, image) {
        (Some(a), Some(b), Some(c)) => (a, b, c),
        _ => {
            eprintln!("pipeline 需要 --model / --manifest / --image");
            std::process::exit(2);
        }
    };

    let tpm = TpmModel::load(&model).unwrap_or_else(|e| {
        trit_log::error!("读部署包失败: {e}");
        std::process::exit(1);
    });
    let pl = PartList::load(&manifest).unwrap_or_else(|e| {
        trit_log::error!("读清单失败: {e}");
        std::process::exit(1);
    });
    let (w0, h0, pix) = read_rgb(&image).unwrap_or_else(|e| {
        trit_log::error!("读图失败: {e}");
        std::process::exit(1);
    });
    let res = 384usize;
    let rgb = resize_rgb(w0, h0, &pix, res);

    let gpu = trit_parts::gpu::Gpu::new().expect("GPU 初始化失败");
    let mut net = Net::from_tpm(&tpm);
    net.upload_all(&gpu);
    let t0 = std::time::Instant::now();
    let (logits, z) = forward_logits_feats(&net, &gpu, &rgb, res as u32);
    let ms = t0.elapsed().as_secs_f64() * 1000.0;
    let hw = trit_parts::dims::pixels(res, res);

    if let Some(bp) = &bank_p {
        let bank = Bank::load(bp).unwrap_or_else(|e| {
            trit_log::error!("读闸门失败: {e}");
            std::process::exit(1);
        });
        let feats = if bank.needs_v2() {
            features_v2(&logits, &z, hw, pl.k)
        } else {
            features_from_logits(&logits, &z, hw, pl.k)
        };
        let score = bank.score(&feats);
        println!("域内概率 {score:.4}（阈值 {threshold:.3}）");
        if score < threshold && !force {
            trit_log::error!("⇒ 拒绝（域外）：不写输出。加 --force 可强制继续。");
            std::process::exit(4);
        }
    }

    let ids = decode_ids(&logits, res as u32, &pl);
    trit_fsguard::dir::ensure_dir(&outdir, "输出目录").ok();
    let bin: Vec<u8> = ids.iter().flat_map(|v| v.to_le_bytes()).collect();
    trit_fsguard::save::write(outdir.join("ids.bin"), bin, "输出").ok();
    let parts_px = ids.iter().filter(|&&v| v > 0).count();
    println!(
        "{}  {w0}×{h0} → {res}²  {ms:.1} ms  部件像素 {parts_px}（{:.2}%）",
        image.display(),
        100.0 * parts_px as f64 / hw as f64
    );

    if let Some(fp) = &framing_p {
        let band = FramingBand::load(fp).unwrap_or_else(|e| {
            trit_log::error!("读取景带失败: {e}");
            std::process::exit(1);
        });
        let st = framing_stats(&ids, res, pl.parts.len());
        let bad = band.check(&st);
        println!(
            "取景：占比 {:.4} / 可见部件 {:.3} / 贴边 {:.3}（{}）",
            st.frac,
            st.n_parts,
            st.border,
            if bad.is_empty() {
                "通过".to_string()
            } else {
                format!("越界 {}", bad.join(","))
            }
        );
        if !bad.is_empty() && !force {
            trit_log::warn!("⇒ 拒绝（取景不可用）：不写输出。--force 可强制。");
            std::process::exit(5);
        }
    }

    if let (Some(dp), Some(mp)) = (&depth_p, &meta_p) {
        let (dep, shape) = trit_parts::geo::read_npy_f32(dp).unwrap_or_else(|e| {
            trit_log::error!("读深度失败: {e}");
            std::process::exit(1);
        });
        let cam = Camera::load(mp).unwrap_or_else(|e| {
            trit_log::error!("读相机失败: {e}");
            std::process::exit(1);
        });
        let (h, w) = (shape[0], shape[1]);
        let clouds = clouds(&ids, &dep, &cam, w, h);
        let ply = outdir.join("parts.ply");
        write_ply(&ply, &clouds).unwrap_or_else(|e| {
            trit_log::error!("写 PLY 失败: {e}");
            std::process::exit(1);
        });
        let n: usize = clouds.values().map(Vec::len).sum();
        println!("点云：{} 部件 / {n} 点 → {}", clouds.len(), ply.display());

        if mesh {
            use trit_parts::mesh::{boundary_edges, fill_solid, non_manifold_edges, surface_nets};
            let pts: Vec<[f32; 3]> = clouds.values().flatten().copied().collect();
            let mut g = trit_parts::mesh::Grid::from_points(&pts, cell, 2).unwrap_or_else(|| {
                trit_log::error!("点云为空，无法建网格");
                std::process::exit(1);
            });
            fill_solid(&mut g);
            let m = surface_nets(&g);
            // 顶点着色：投回本视角，前景且深度一致才上色
            let mut colors: Vec<Option<[u8; 3]>> = Vec::with_capacity(m.verts.len());
            let mut colored = 0usize;
            for v in &m.verts {
                let mut c = None;
                if let Some((u, vv, d)) = cam.project(*v)
                    && u >= 0.0
                    && vv >= 0.0
                    && (u as usize) < w
                    && (vv as usize) < h
                {
                    let (xi, yi) = (u as usize, vv as usize);
                    let i = yi * w + xi;
                    if ids[i] != 0 && (d - dep[i] as f64).abs() <= f64::from(2.0 * cell) {
                        let sx = ((xi as f64 * w0 as f64 / w as f64) as usize).min(w0 - 1);
                        let sy = ((yi as f64 * h0 as f64 / h as f64) as usize).min(h0 - 1);
                        let j = (sy * w0 + sx) * 3;
                        c = Some([
                            (pix[j].clamp(0.0, 1.0) * 255.0) as u8,
                            (pix[j + 1].clamp(0.0, 1.0) * 255.0) as u8,
                            (pix[j + 2].clamp(0.0, 1.0) * 255.0) as u8,
                        ]);
                    }
                }
                if c.is_some() {
                    colored += 1;
                }
                colors.push(c);
            }
            let mpth = outdir.join("mesh.ply");
            trit_parts::mesh::write_ply_rgb(&mpth, &m, &colors).unwrap_or_else(|e| {
                trit_log::error!("写网格失败: {e}");
                std::process::exit(1);
            });
            println!(
                "网格：{} 顶点 / {} 面（边界边 {} 非流形 {}）；顶点着色 {:.1}% → {}",
                m.verts.len(),
                m.tris.len(),
                boundary_edges(&m),
                non_manifold_edges(&m),
                100.0 * colored as f32 / m.verts.len().max(1) as f32,
                mpth.display()
            );
        }
    }
    println!("输出目录：{}", outdir.display());
}

#[cfg(not(feature = "gpu"))]
fn pipeline(_argv: &[String]) {
    trit_log::warn!("本构建未启用 gpu feature");
    std::process::exit(2);
}
