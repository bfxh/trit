//! `trit-coopmat` — the cooperative-matrix ternary GEMM experiment harness.
//!
//! One process, one adapter, one queue, one descriptor set, one input set. The
//! baseline (`main_stripe_shuffle8`, compiled from the repo's own WGSL) and the
//! candidate (a pre-compiled cooperative-matrix module) are timed by the same
//! clock through the same submit path, so a paired comparison cannot be
//! explained by a difference in harness rather than in kernel.
//!
//! Usage:
//!   trit-coopmat run      --shape 512x4096x512 [--order ab|ba] [--spv FILE]
//!                         [--bm N] [--bn N] [--sgr N] [--sgc N]
//!   trit-coopmat verify   --shape 512x4096x512 [--spv FILE] ...
//!   trit-coopmat summarize a.jsonl b.jsonl c.jsonl d.jsonl
//!
//! `--shape` is `MxKxN`, matching `Inputs::generate(m, k, n)`.

mod bench;
mod coopmat_words;
mod pipeline;
mod spv;
mod vk;

use trit_gpu::matmul::Inputs;

use bench::{Order, ROUNDS, WARMUPS};
use pipeline::{Buffers, Entry, Session, BATCH};
use spv::Tile;

fn parse_shape(s: &str) -> Result<(usize, usize, usize), String> {
    let parts: Vec<&str> = s.split(['x', 'X']).collect();
    if parts.len() != 3 {
        return Err(format!("--shape wants MxKxN, got {s}"));
    }
    let mut v = [0usize; 3];
    for (i, p) in parts.iter().enumerate() {
        v[i] = p
            .parse::<usize>()
            .map_err(|_| format!("bad --shape component {p}"))?;
        if v[i] == 0 {
            return Err("--shape components must be positive".into());
        }
    }
    Ok((v[0], v[1], v[2]))
}

struct Args {
    mode: String,
    shape: (usize, usize, usize),
    order: Order,
    spv: Option<String>,
    tile: Tile,
    files: Vec<String>,
}

fn parse_args() -> Result<Args, String> {
    let mut a = Args {
        mode: String::new(),
        shape: (512, 4096, 512),
        order: Order::AB,
        spv: None,
        tile: Tile::DEFAULT,
        files: Vec::new(),
    };
    let mut it = std::env::args().skip(1);
    a.mode = it
        .next()
        .ok_or("missing mode: run | verify | summarize | configs")?;
    while let Some(arg) = it.next() {
        let mut next = || it.next().ok_or_else(|| format!("{arg} needs a value"));
        match arg.as_str() {
            "--shape" => a.shape = parse_shape(&next()?)?,
            "--order" => {
                a.order = match next()?.as_str() {
                    "ab" | "AB" => Order::AB,
                    "ba" | "BA" => Order::BA,
                    o => return Err(format!("--order wants ab|ba, got {o}")),
                }
            }
            "--spv" => a.spv = Some(next()?),
            "--bm" => a.tile.bm = next()?.parse().map_err(|_| "bad --bm")?,
            "--bn" => a.tile.bn = next()?.parse().map_err(|_| "bad --bn")?,
            "--sgr" => a.tile.sgr = next()?.parse().map_err(|_| "bad --sgr")?,
            "--sgc" => a.tile.sgc = next()?.parse().map_err(|_| "bad --sgc")?,
            "--tn" => a.tile.tn = next()?.parse().map_err(|_| "bad --tn")?,
            other => a.files.push(other.to_string()),
        }
    }
    Ok(a)
}

fn candidate_words(a: &Args) -> Result<Vec<u32>, String> {
    let words = match &a.spv {
        Some(path) => {
            let bytes = std::fs::read(path).map_err(|e| format!("read {path}: {e}"))?;
            if bytes.len() % 4 != 0 {
                return Err(format!("{path} is not a whole number of words"));
            }
            bytes
                .as_chunks::<4>()
                .0
                .iter()
                .map(|c| u32::from_le_bytes(*c))
                .collect()
        }
        None => spv::COOPMAT_GEMM.to_vec(),
    };
    let sizes = spv::local_sizes(&words);
    if sizes.len() != 1 {
        return Err(format!(
            "candidate module declares {} LocalSize execution modes, expected 1",
            sizes.len()
        ));
    }
    if sizes[0].0 != a.tile.wgsize() {
        return Err(format!(
            "candidate module LocalSize is {}, but the tile config implies {} \
             (--bm/--bn/--sgr/--sgc/--tn must match the pre-compiled module)",
            sizes[0].0,
            a.tile.wgsize()
        ));
    }
    Ok(words)
}

fn emit_device(ctx: &vk::Ctx) {
    println!(
        r#"{{"event":"device","adapter":{:?},"backend":"Vulkan","type":"{:?}","vendor":{},"device":{},"pci_bus_id":{:?},"api_version":"{}.{}.{}","driver":{},"subgroup_size":{},"max_shared_bytes_per_wg":{},"max_invocations_per_wg":{}}}"#,
        ctx.name,
        ctx.device_type,
        ctx.vendor,
        ctx.device_id,
        ctx.pci_bus,
        ash::vk::api_version_major(ctx.api_version),
        ash::vk::api_version_minor(ctx.api_version),
        ash::vk::api_version_patch(ctx.api_version),
        ctx.driver_version,
        ctx.subgroup_size,
        ctx.max_shared,
        ctx.max_invocations
    );
}

fn build(ctx: &vk::Ctx, a: &Args) -> Result<(Inputs, Buffers, Session, [Entry; 2]), String> {
    let (m, k, n) = a.shape;
    let inputs = Inputs::generate(m, k, n);

    let need = |len: usize| ((len.max(1) * 4) as u64).max(16);
    let bufs = Buffers {
        ap: ctx.make_buffer(need(inputs.a_pos.len()))?,
        an: ctx.make_buffer(need(inputs.a_neg.len()))?,
        bp: ctx.make_buffer(need(inputs.b_pos.len()))?,
        bn: ctx.make_buffer(need(inputs.b_neg.len()))?,
        dst: ctx.make_buffer(need(m * n))?,
        params: ctx.make_buffer(16)?,
    };
    bench::load_inputs(ctx, &bufs, &inputs);

    let sess = Session::new(ctx, &bufs)?;

    let base_words = spv::compile_wgsl(spv::baseline_wgsl())?;
    let base = sess.make_entry(
        ctx,
        "main_stripe_shuffle8",
        c"main_stripe_shuffle8",
        &base_words,
        spv::baseline_grid(m as u32, n as u32),
        0,
    )?;

    let cand_words = candidate_words(a)?;
    let cand = sess.make_entry(
        ctx,
        "coopmat_gemm",
        c"main",
        &cand_words,
        a.tile.grid(m as u32, n as u32),
        a.tile.shared_bytes(),
    )?;

    for e in [&base, &cand] {
        println!(
            r#"{{"event":"entry","name":{:?},"grid":[{},{},{}],"shared_bytes":{},"spirv_words":{}}}"#,
            e.name,
            e.grid.0,
            e.grid.1,
            e.grid.2,
            e.shared_bytes,
            if e.name == "coopmat_gemm" {
                cand_words.len()
            } else {
                base_words.len()
            }
        );
    }

    Ok((inputs, bufs, sess, [base, cand]))
}

fn main() {
    let a = match parse_args() {
        Ok(a) => a,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(2);
        }
    };
    if a.mode == "summarize" {
        summarize(&a.files);
        return;
    }

    let ctx = match vk::Ctx::open("4060 Ti") {
        Ok(c) => c,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    };
    emit_device(&ctx);

    if a.mode == "configs" {
        dump_configs(&ctx);
        return;
    }

    let (inputs, bufs, sess, entries) = match build(&ctx, &a) {
        Ok(v) => v,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    };

    println!(
        r#"{{"event":"protocol","schedule":{:?},"m":{},"k":{},"n":{},"macs":{},"warmups":{WARMUPS},"rounds":{ROUNDS},"submits_per_sample":{BATCH},"data":"random-xorshift64-seed-0x9E3779B97F4A7C15","clock":"std::time::Instant around 20 x (record + queue_submit) + one fence-carrying empty submit + wait_for_fences"}}"#,
        a.order.label(),
        inputs.m,
        inputs.k,
        inputs.n,
        inputs.m * inputs.k * inputs.n
    );

    if a.mode == "dump" {
        for e in &entries {
            if let Err(err) = bench::dump(&ctx, &sess, &bufs, &inputs, e) {
                eprintln!("{err}");
                std::process::exit(1);
            }
        }
        return;
    }
    for e in &entries {
        if let Err(err) = bench::verify(&ctx, &sess, &bufs, &inputs, e) {
            eprintln!("{err}");
            std::process::exit(1);
        }
    }
    if a.mode == "verify" {
        return;
    }
    if a.mode != "run" {
        eprintln!("unknown mode {}", a.mode);
        std::process::exit(2);
    }

    if let Err(err) = bench::measure(&ctx, &sess, &bufs, &inputs, &entries, a.order) {
        eprintln!("{err}");
        std::process::exit(1);
    }
}

/// Every cooperative-matrix shape the adapter advertises. The operand width is
/// what decides whether a 2 bit/trit source has to be expanded 4x or less.
fn dump_configs(ctx: &vk::Ctx) {
    let cm = ash::khr::cooperative_matrix::Instance::new(&ctx.entry, &ctx.instance);
    let props = match unsafe { cm.get_physical_device_cooperative_matrix_properties(ctx.pd) } {
        Ok(p) => p,
        Err(e) => {
            eprintln!("get_physical_device_cooperative_matrix_properties: {e:?}");
            std::process::exit(1);
        }
    };
    for p in &props {
        println!(
            r#"{{"event":"coopmat_config","m":{},"n":{},"k":{},"a_type":{:?},"b_type":{:?},"c_type":{:?},"result_type":{:?},"scope":{:?}}}"#,
            p.m_size, p.n_size, p.k_size, p.a_type, p.b_type, p.c_type, p.result_type, p.scope
        );
    }
    let exts =
        unsafe { ctx.instance.enumerate_device_extension_properties(ctx.pd) }.unwrap_or_default();
    for e in &exts {
        let n = unsafe { std::ffi::CStr::from_ptr(e.extension_name.as_ptr()) }.to_string_lossy();
        if n.contains("cooperative") || n.contains("matrix") {
            println!(r#"{{"event":"device_ext","name":"{n}"}}"#);
        }
    }
    println!(
        r#"{{"event":"coopmat_config_count","count":{}}}"#,
        props.len()
    );
}

/// Aggregates the `pair` events of independent processes into the gate verdict.
/// Wins and the paired median are computed over every pair, not per process, so
/// a fast process cannot carry a slow one.
fn summarize(files: &[String]) {
    let mut changes: Vec<f64> = Vec::new();
    let mut wins = 0usize;
    let mut orders: Vec<String> = Vec::new();
    let mut exact_failures = 0usize;
    for f in files {
        let text = match std::fs::read_to_string(f) {
            Ok(t) => t,
            Err(e) => {
                eprintln!("read {f}: {e}");
                std::process::exit(1);
            }
        };
        for line in text.lines() {
            let Some(v) = parse_json_object(line) else {
                continue;
            };
            match v.get("event").map(String::as_str) {
                Some("pair") => {
                    let c: f64 = v["paired_time_change_percent"].parse().unwrap_or(f64::NAN);
                    changes.push(c);
                    if c < 0.0 {
                        wins += 1;
                    }
                }
                Some("process_complete") => {
                    orders.push(v["order"].clone());
                }
                Some("exact") if v["mismatches"] != "0" => {
                    exact_failures += 1;
                }
                _ => {}
            }
        }
    }
    changes.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let n = changes.len();
    let med = if n == 0 { f64::NAN } else { changes[n / 2] };
    let pass = n == 20 && wins >= 15 && med <= -33.3 && exact_failures == 0;
    println!(
        r#"{{"event":"gate","processes":{},"orders":{:?},"pairs":{n},"wins":{wins},"median_paired_time_change_percent":{med:.4},"exact_failures":{exact_failures},"required_wins":15,"required_median_pct":-33.3,"pass":{pass}}}"#,
        files.len(),
        orders
    );
    if !pass {
        std::process::exit(1);
    }
}

/// Minimal flat-JSON reader: every value this harness emits is a number, a
/// string, a bool or null, so a real parser would be dead weight. Array values
/// are skipped rather than decoded — no event this reads carries one.
fn parse_json_object(line: &str) -> Option<std::collections::HashMap<String, String>> {
    use std::collections::HashMap;
    let t = line.trim();
    if !t.starts_with('{') || !t.ends_with('}') {
        return None;
    }
    let mut out = HashMap::new();
    let mut it = t[1..t.len() - 1].chars().peekable();
    loop {
        while matches!(it.peek(), Some(c) if *c != '"') {
            it.next();
        }
        if it.next().is_none() {
            break;
        }
        let mut key = String::new();
        for c in it.by_ref() {
            if c == '"' {
                break;
            }
            key.push(c);
        }
        while matches!(it.peek(), Some(c) if *c != ':') {
            it.next();
        }
        it.next();
        while matches!(it.peek(), Some(c) if c.is_whitespace()) {
            it.next();
        }
        let mut val = String::new();
        if it.peek() == Some(&'"') {
            it.next();
            for c in it.by_ref() {
                if c == '"' {
                    break;
                }
                val.push(c);
            }
        } else {
            while let Some(c) = it.peek() {
                if *c == ',' || *c == '}' {
                    break;
                }
                val.push(*c);
                it.next();
            }
        }
        out.insert(key, val.trim().to_string());
    }
    Some(out)
}
