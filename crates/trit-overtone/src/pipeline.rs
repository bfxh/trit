//! Shared audio pipeline used by the CLI and the Android JNI bridge.

use candle_core::{DType, Error, Result};
use std::env;
use std::fs;
use std::path::Path;
use std::process::Command;
use std::time::Instant;

use crate::{audio_io, model, spectral};

#[derive(Clone)]
pub struct Options {
    pub steps: usize,
    pub seed: u64,
    pub max_seconds: Option<f64>,
    pub dtype: DType,
    pub chunk_seconds: f64,
    pub overlap: f64,
    /// Number of chunks processed concurrently. 0 = auto.
    pub jobs: usize,
    /// Use the built-in pure-Rust decode/encode path instead of ffmpeg.
    pub builtin_codec: bool,
}

impl Default for Options {
    fn default() -> Self {
        Self {
            steps: 2,
            seed: 42,
            max_seconds: None,
            dtype: DType::F32,
            chunk_seconds: 2.72,
            overlap: 0.25,
            jobs: 0,
            builtin_codec: false,
        }
    }
}

pub fn parse_dtype(s: &str) -> Result<DType> {
    match s.to_ascii_lowercase().as_str() {
        "f32" | "fp32" | "float32" => Ok(DType::F32),
        "f16" | "fp16" | "half" | "float16" => Ok(DType::F16),
        "bf16" | "bfloat16" => Ok(DType::BF16),
        other => Err(Error::Msg(format!(
            "unknown dtype {other} (expected f32, f16 or bf16)"
        ))),
    }
}

fn reflect_index(j: isize, len: usize) -> usize {
    if len == 1 {
        return 0;
    }
    let period = 2 * (len as isize - 1);
    let mut m = j.rem_euclid(period);
    if m >= len as isize {
        m = period - m;
    }
    m as usize
}

fn reflect_pad_right(x: &[f32], pad: usize) -> Vec<f32> {
    let mut out = Vec::with_capacity(x.len() + pad);
    for j in 0..(x.len() + pad) as isize {
        out.push(x[reflect_index(j, x.len())]);
    }
    out
}

pub fn decode_audio(path: &str) -> Result<(Vec<f32>, Vec<f32>)> {
    decode_audio_with(path, false)
}

pub fn decode_audio_with(path: &str, builtin: bool) -> Result<(Vec<f32>, Vec<f32>)> {
    if builtin || cfg!(target_os = "android") {
        return audio_io::decode_audio(path);
    }
    let out = Command::new("ffmpeg")
        .args(["-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", "48000", "-"])
        .output()
        .map_err(|e| Error::Msg(format!("failed to launch ffmpeg: {e}")))?;
    if !out.status.success() {
        return Err(Error::Msg(format!(
            "ffmpeg decode failed: {}",
            String::from_utf8_lossy(&out.stderr)
        )));
    }
    let samples: Vec<f32> = out
        .stdout
        .chunks_exact(4)
        .map(|c| f32::from_le_bytes([c[0], c[1], c[2], c[3]]))
        .collect();
    let mut left = Vec::with_capacity(samples.len() / 2);
    let mut right = Vec::with_capacity(samples.len() / 2);
    for pair in samples.chunks_exact(2) {
        left.push(pair[0]);
        right.push(pair[1]);
    }
    Ok((left, right))
}

pub fn encode_audio(path: &str, left: &[f32], right: &[f32]) -> Result<()> {
    encode_audio_with(path, left, right, false)
}

pub fn encode_audio_with(path: &str, left: &[f32], right: &[f32], builtin: bool) -> Result<()> {
    if builtin || cfg!(target_os = "android") {
        return audio_io::encode_audio(path, left, right);
    }
    let mut raw = Vec::with_capacity(left.len() * 8);
    for i in 0..left.len() {
        raw.extend_from_slice(&left[i].to_le_bytes());
        raw.extend_from_slice(&right[i].to_le_bytes());
    }
    let tmp = env::temp_dir().join(format!("overtone-rs-{}.f32le", std::process::id()));
    trit_fsguard::save::write(&tmp, &raw, "temporary f32le").map_err(Error::Msg)?;
    let ext = Path::new(path)
        .extension()
        .and_then(|s| s.to_str())
        .unwrap_or("flac")
        .to_lowercase();
    let mut cmd = Command::new("ffmpeg");
    cmd.args(["-y", "-v", "error", "-f", "f32le", "-ar", "48000", "-ac", "2", "-i"])
        .arg(&tmp);
    if ext == "wav" {
        cmd.args(["-c:a", "pcm_f32le"]);
    } else {
        cmd.args(["-c:a", "flac", "-sample_fmt", "s32"]);
    }
    cmd.arg(path);
    let status = cmd.output().map_err(|e| Error::Msg(e.to_string()))?;
    let _ = fs::remove_file(&tmp);
    if !status.status.success() {
        return Err(Error::Msg(format!(
            "ffmpeg encode failed: {}",
            String::from_utf8_lossy(&status.stderr)
        )));
    }
    Ok(())
}

pub fn enhance_chunk(
    w: &model::Weights,
    cfg: &model::Cfg,
    left: &[f32],
    right: &[f32],
    steps: usize,
    seed: u64,
) -> Result<(Vec<f32>, Vec<f32>)> {
    let enc = spectral::encode(left, right)?;
    let x_hat = model::enhance_spec(w, cfg, &enc.tensor, steps, seed)?;
    let (mut l, mut r) = spectral::decode(&x_hat, left.len())?;
    let inv = 1.0 / enc.gain;
    for v in l.iter_mut() {
        *v *= inv;
    }
    for v in r.iter_mut() {
        *v *= inv;
    }
    Ok((l, r))
}

struct ChunkJob {
    idx: usize,
    pos: usize,
    orig_len: usize,
    seg_l: Vec<f32>,
    seg_r: Vec<f32>,
}

pub fn enhance(
    w: &model::Weights,
    cfg: &model::Cfg,
    left: &[f32],
    right: &[f32],
    steps: usize,
    seed: u64,
    chunk_seconds: f64,
    overlap: f64,
    jobs_arg: usize,
) -> Result<(Vec<f32>, Vec<f32>)> {
    let n = left.len();
    let chunk_frames = ((chunk_seconds * spectral::SAMPLE_RATE as f64
        / spectral::HOP as f64)
        .round() as usize)
        .max(64);
    let chunk_len = (chunk_frames - 1) * spectral::HOP;
    let hop = ((chunk_len as f64 * (1.0 - overlap)) as usize).max(spectral::HOP * 8);
    if n <= chunk_len {
        return enhance_chunk(w, cfg, left, right, steps, seed);
    }

    let fade = chunk_len.saturating_sub(hop);
    let mut win = vec![1f64; chunk_len];
    if fade > 0 {
        let ramp: Vec<f64> = (0..fade)
            .map(|i| {
                let x = std::f64::consts::PI * i as f64 / (fade - 1) as f64;
                0.5 * (1.0 - x.cos())
            })
            .collect();
        win[..fade].copy_from_slice(&ramp);
        for i in 0..fade {
            win[chunk_len - fade + i] = ramp[fade - 1 - i];
        }
    }

    // Build all chunk inputs first; the model weights are read-only and shared.
    let mut chunk_jobs: Vec<ChunkJob> = Vec::new();
    let mut pos = 0usize;
    while pos < n {
        let end = (pos + chunk_len).min(n);
        let orig_len = end - pos;
        let (seg_l, seg_r) = if orig_len < chunk_len {
            let pad = chunk_len - orig_len;
            (
                reflect_pad_right(&left[pos..end], pad),
                reflect_pad_right(&right[pos..end], pad),
            )
        } else {
            (left[pos..end].to_vec(), right[pos..end].to_vec())
        };
        chunk_jobs.push(ChunkJob {
            idx: chunk_jobs.len(),
            pos,
            orig_len,
            seg_l,
            seg_r,
        });
        if end == n {
            break;
        }
        pos += hop;
    }
    let n_chunks = chunk_jobs.len();

    let hw_threads = std::thread::available_parallelism()
        .map(|v| v.get())
        .unwrap_or(1);
    // Base scales best at 2 jobs x half the cores (more jobs than that lose
    // more to per-chunk gemm concurrency than they gain); the small model has
    // a much smaller working set and can use up to 4 jobs.
    let cpu_jobs = if n_chunks <= 1 {
        1
    } else if cfg.is_small {
        if hw_threads >= 16 {
            4
        } else if hw_threads >= 8 {
            2
        } else {
            1
        }
    } else if hw_threads >= 8 {
        2
    } else {
        1
    };
    // Keep peak RSS bounded: each concurrent base chunk needs ~1.5 GiB,
    // a small-model chunk roughly a third of that. Android phones have much
    // tighter per-app memory budgets, so stay conservative there by default
    // (base: 1 job; small: up to 2 jobs) unless the caller passes --jobs.
    let (per_job_mb, reserve_mb, max_auto_jobs): (u64, u64, usize) =
        if cfg!(target_os = "android") {
            if cfg.is_small {
                (700, 1200, 2)
            } else {
                (1700, 1500, 1)
            }
        } else if cfg.is_small {
            (600, 700, 4)
        } else {
            (1600, 700, 2)
        };
    let mem_jobs = match available_memory_mb() {
        Some(avail) => ((avail.saturating_sub(reserve_mb)) / per_job_mb).max(1) as usize,
        None => 1,
    };
    let auto_jobs = cpu_jobs.min(mem_jobs).min(max_auto_jobs);
    let jobs = if jobs_arg > 0 {
        jobs_arg.min(n_chunks).max(1)
    } else {
        auto_jobs.min(n_chunks).max(1)
    };
    let threads_per_job = (hw_threads / jobs).max(1);
    if jobs > 1 {
        eprintln!(
            "chunk parallelism: {jobs} jobs x {threads_per_job} threads ({n_chunks} chunks, avail_mem={}MB, cpu_jobs={cpu_jobs})",
            available_memory_mb().map(|v| v.to_string()).unwrap_or_else(|| "?".to_string())
        );
    }

    let mut results: Vec<Option<Result<(Vec<f32>, Vec<f32>)>>> =
        (0..n_chunks).map(|_| None).collect();

    if jobs <= 1 || n_chunks <= 1 {
        for job in &chunk_jobs {
            let t0 = Instant::now();
            let res = enhance_chunk(w, cfg, &job.seg_l, &job.seg_r, steps, seed + job.idx as u64);
            eprintln!(
                "chunk {}: {} samples in {:.2}s",
                job.idx,
                job.orig_len,
                t0.elapsed().as_secs_f64()
            );
            results[job.idx] = Some(res);
        }
    } else {
        let next = std::sync::atomic::AtomicUsize::new(0);
        {
            let results_mut = std::sync::Mutex::new(&mut results);
            std::thread::scope(|scope| {
            for worker in 0..jobs {
                let next = &next;
                let results_mut = &results_mut;
                let chunk_jobs = &chunk_jobs;
                scope.spawn(move || {
                    let pool = rayon::ThreadPoolBuilder::new()
                        .num_threads(threads_per_job)
                        .thread_name(move |i| format!("overtone-w{worker}-t{i}"))
                        .build();
                    let pool = match pool {
                        Ok(p) => p,
                        Err(e) => {
                            eprintln!("worker {worker}: failed to build thread pool: {e}");
                            return;
                        }
                    };
                    loop {
                        let idx = next.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
                        if idx >= chunk_jobs.len() {
                            break;
                        }
                        let job = &chunk_jobs[idx];
                        let t0 = Instant::now();
                        let res = pool.install(|| {
                            enhance_chunk(
                                w,
                                cfg,
                                &job.seg_l,
                                &job.seg_r,
                                steps,
                                seed + job.idx as u64,
                            )
                        });
                        eprintln!(
                            "chunk {}: {} samples in {:.2}s",
                            job.idx,
                            job.orig_len,
                            t0.elapsed().as_secs_f64()
                        );
                        if let Ok(mut guard) = results_mut.lock() {
                            guard[job.idx] = Some(res);
                        }
                    }
                });
            }
            });
        }
    }

    let mut out_l = vec![0f64; n];
    let mut out_r = vec![0f64; n];
    let mut wsum = vec![0f64; n];
    for job in &chunk_jobs {
        let (yl, yr) = match results[job.idx].take() {
            Some(r) => r?,
            None => return Err(Error::Msg(format!("chunk {} produced no result", job.idx))),
        };
        let mut w_seg = win[..job.orig_len].to_vec();
        if job.pos == 0 {
            for v in w_seg.iter_mut().take(fade.min(job.orig_len)) {
                *v = 1.0;
            }
        }
        if job.pos + job.orig_len == n {
            let k = fade.min(job.orig_len);
            for v in w_seg.iter_mut().skip(job.orig_len - k) {
                *v = 1.0;
            }
        }
        for i in 0..job.orig_len {
            out_l[job.pos + i] += yl[i] as f64 * w_seg[i];
            out_r[job.pos + i] += yr[i] as f64 * w_seg[i];
            wsum[job.pos + i] += w_seg[i];
        }
    }

    let mut l = vec![0f32; n];
    let mut r = vec![0f32; n];
    for i in 0..n {
        let ws = wsum[i].max(1e-8);
        l[i] = (out_l[i] / ws) as f32;
        r[i] = (out_r[i] / ws) as f32;
    }
    Ok((l, r))
}

/// Approximate available physical memory in MiB (best effort, portable).
fn available_memory_mb() -> Option<u64> {
    #[cfg(target_os = "linux")]
    {
        let text = fs::read_to_string("/proc/meminfo").ok()?;
        for line in text.lines() {
            if let Some(rest) = line.strip_prefix("MemAvailable:") {
                let kb: u64 = rest.split_whitespace().next()?.parse().ok()?;
                return Some(kb / 1024);
            }
        }
        None
    }
    #[cfg(target_os = "android")]
    {
        let text = fs::read_to_string("/proc/meminfo").ok()?;
        for line in text.lines() {
            if let Some(rest) = line.strip_prefix("MemAvailable:") {
                let kb: u64 = rest.split_whitespace().next()?.parse().ok()?;
                return Some(kb / 1024);
            }
        }
        None
    }
    #[cfg(target_os = "windows")]
    {
        #[repr(C)]
        struct MemoryStatusEx {
            dw_length: u32,
            dw_memory_load: u32,
            ull_total_phys: u64,
            ull_avail_phys: u64,
            ull_total_page_file: u64,
            ull_avail_page_file: u64,
            ull_total_virtual: u64,
            ull_avail_virtual: u64,
            ull_avail_extended_virtual: u64,
        }
        #[link(name = "kernel32")]
        extern "system" {
            fn GlobalMemoryStatusEx(lp_buffer: *mut MemoryStatusEx) -> i32;
        }
        let mut st = MemoryStatusEx {
            dw_length: std::mem::size_of::<MemoryStatusEx>() as u32,
            dw_memory_load: 0,
            ull_total_phys: 0,
            ull_avail_phys: 0,
            ull_total_page_file: 0,
            ull_avail_page_file: 0,
            ull_total_virtual: 0,
            ull_avail_virtual: 0,
            ull_avail_extended_virtual: 0,
        };
        let ok = unsafe { GlobalMemoryStatusEx(&mut st) };
        if ok != 0 {
            Some(st.ull_avail_phys / (1024 * 1024))
        } else {
            None
        }
    }
    #[cfg(not(any(target_os = "linux", target_os = "android", target_os = "windows")))]
    {
        None
    }
}

/// Full file-to-file pipeline: load model, decode input, enhance, encode output.
pub fn process_file(
    input: &str,
    output: &str,
    weights_path: &str,
    config_path: &str,
    opts: &Options,
) -> Result<()> {
    let t0 = Instant::now();
    let cfg = model::Cfg::from_file(config_path)?;
    let weights = model::Weights::load_with_dtype(weights_path, opts.dtype)?;
    eprintln!(
        "loaded {} model (weights stored as {:?}) in {:.2}s",
        if cfg.is_small { "small" } else { "base" },
        opts.dtype,
        t0.elapsed().as_secs_f64()
    );

    let t1 = Instant::now();
    let (mut left, mut right) = decode_audio_with(input, opts.builtin_codec)?;
    if let Some(sec) = opts.max_seconds {
        let n = ((sec * spectral::SAMPLE_RATE as f64) as usize).min(left.len());
        left.truncate(n);
        right.truncate(n);
    }
    eprintln!(
        "decoded {} samples ({:.2}s) in {:.2}s",
        left.len(),
        left.len() as f64 / spectral::SAMPLE_RATE as f64,
        t1.elapsed().as_secs_f64()
    );

    let t2 = Instant::now();
    let (out_l, out_r) = enhance(
        &weights,
        &cfg,
        &left,
        &right,
        opts.steps,
        opts.seed,
        opts.chunk_seconds,
        opts.overlap,
        opts.jobs,
    )?;
    eprintln!("enhanced in {:.2}s", t2.elapsed().as_secs_f64());

    let t3 = Instant::now();
    encode_audio_with(output, &out_l, &out_r, opts.builtin_codec)?;
    eprintln!("encoded in {:.2}s -> {output}", t3.elapsed().as_secs_f64());
    Ok(())
}