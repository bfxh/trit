//! The measurement protocol: poison, timed batch, full-matrix checked readback.
//!
//! Shape is deliberately the repo's `Plan::bench_ordered` — `WARMUPS` untimed
//! submits per entry, then `ROUNDS` rounds of `BATCH` submits followed by one
//! blocking wait, with a poison fill before every timed batch and a full
//! readback comparison after it. Both entries go through the identical path;
//! the only thing that differs between them is the pipeline.

use trit_gpu::matmul::Inputs;

use crate::pipeline::{Buffers, Entry, Session, BATCH};
use crate::vk::Ctx;

pub const WARMUPS: usize = 20;
pub const ROUNDS: usize = 5;

/// Ablation runs deliberately produce garbage, so they need the exactness
/// check out of the way. Never set for a gate run.
pub fn skip_verify() -> bool {
    std::env::var("TRIT_SKIP_VERIFY").is_ok()
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Order {
    /// baseline first in every round
    AB,
    /// candidate first in every round
    BA,
}

impl Order {
    pub fn label(self) -> &'static str {
        match self {
            Order::AB => "ab",
            Order::BA => "ba",
        }
    }
    /// Position of the baseline in round `round`.
    fn baseline_position(self) -> usize {
        match self {
            Order::AB => 0,
            Order::BA => 1,
        }
    }
}

pub fn load_inputs(ctx: &Ctx, bufs: &Buffers, inputs: &Inputs) {
    ctx.write_u32(&bufs.ap, &inputs.a_pos);
    ctx.write_u32(&bufs.an, &inputs.a_neg);
    ctx.write_u32(&bufs.bp, &inputs.b_pos);
    ctx.write_u32(&bufs.bn, &inputs.b_neg);
    let params = [inputs.m as u32, inputs.n as u32, inputs.words as u32];
    ctx.write_u32(&bufs.params, &params);
}

/// Fills the whole output with `i32::MIN` so a skipped or partial store cannot
/// inherit another entry's answer.
pub fn poison(ctx: &Ctx, bufs: &Buffers, elements: usize) {
    let fill = vec![0x8000_0000u32; elements];
    ctx.write_u32(&bufs.dst, &fill);
}

pub fn read_all(ctx: &Ctx, bufs: &Buffers, inputs: &Inputs) -> Vec<u32> {
    let mut got = vec![0u32; inputs.m * inputs.n];
    ctx.read_u32(&bufs.dst, &mut got);
    got
}

/// One dispatch of `entry` over a poisoned output, with the whole matrix
/// emitted as JSON so a mismatch pattern can be analysed offline.
pub fn dump(
    ctx: &Ctx,
    sess: &Session,
    bufs: &Buffers,
    inputs: &Inputs,
    entry: &Entry,
) -> Result<(), String> {
    poison(ctx, bufs, inputs.m * inputs.n);
    sess.run_once(ctx, entry)?;
    let got = read_all(ctx, bufs, inputs);
    let g: Vec<String> = got.iter().map(|v| (*v as i32).to_string()).collect();
    let w: Vec<String> = inputs.expected.iter().map(|v| v.to_string()).collect();
    println!(
        r#"{{"event":"dump","entry":{:?},"m":{},"k":{},"n":{},"got":[{}],"want":[{}]}}"#,
        entry.name,
        inputs.m,
        inputs.k,
        inputs.n,
        g.join(","),
        w.join(",")
    );
    Ok(())
}

/// Full-matrix elementwise comparison against the CPU bit-parallel oracle.
/// Returns `(mismatches, first_mismatch_description)`.
pub fn checked_read(ctx: &Ctx, bufs: &Buffers, inputs: &Inputs) -> (usize, Option<String>) {
    let got = read_all(ctx, bufs, inputs);
    let mut mismatches = 0usize;
    let mut first = None;
    for (i, g) in got.iter().enumerate() {
        let v = i64::from(*g as i32);
        if v != inputs.expected[i] {
            mismatches += 1;
            if first.is_none() {
                first = Some(format!(
                    "C[{},{}] got {v} want {}",
                    i / inputs.n,
                    i % inputs.n,
                    inputs.expected[i]
                ));
            }
        }
    }
    (mismatches, first)
}

pub fn verify(
    ctx: &Ctx,
    sess: &Session,
    bufs: &Buffers,
    inputs: &Inputs,
    entry: &Entry,
) -> Result<(), String> {
    poison(ctx, bufs, inputs.m * inputs.n);
    sess.run_once(ctx, entry)?;
    let (mismatches, first) = checked_read(ctx, bufs, inputs);
    println!(
        r#"{{"event":"exact","entry":{:?},"m":{},"k":{},"n":{},"data":"random","elements":{},"mismatches":{},"first_mismatch":{:?}}}"#,
        entry.name,
        inputs.m,
        inputs.k,
        inputs.n,
        inputs.m * inputs.n,
        mismatches,
        first.unwrap_or_default()
    );
    if mismatches != 0 && !skip_verify() {
        return Err(format!(
            "{} produced {mismatches} mismatches on {}x{}x{}",
            entry.name, inputs.m, inputs.k, inputs.n
        ));
    }
    Ok(())
}

fn median(v: &mut [f64]) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

pub fn measure(
    ctx: &Ctx,
    sess: &Session,
    bufs: &Buffers,
    inputs: &Inputs,
    entries: &[Entry; 2],
    order: Order,
) -> Result<(), String> {
    let macs = (inputs.m * inputs.k * inputs.n) as f64;

    // Warmups are untimed and run per entry, exactly as `bench_ordered` does.
    for e in entries {
        poison(ctx, bufs, inputs.m * inputs.n);
        for _ in 0..WARMUPS {
            sess.run_once(ctx, e)?;
        }
        let (mismatches, _) = checked_read(ctx, bufs, inputs);
        if mismatches != 0 && !skip_verify() {
            return Err(format!("{} failed its warmup check", e.name));
        }
    }

    let mut times = [Vec::new(), Vec::new()];
    let mut changes = Vec::new();
    for round in 0..ROUNDS {
        let mut per_round = [0.0f64; 2];
        for pos in 0..2usize {
            let idx = if pos == order.baseline_position() {
                0
            } else {
                1
            };
            let e = &entries[idx];
            poison(ctx, bufs, inputs.m * inputs.n);
            let ns = sess.batch_ns(ctx, e)?;
            let (mismatches, first) = checked_read(ctx, bufs, inputs);
            if mismatches != 0 && !skip_verify() {
                return Err(format!(
                    "{} produced {mismatches} mismatches in round {round}: {}",
                    e.name,
                    first.unwrap_or_default()
                ));
            }
            let ns_per_mac = ns / macs;
            times[idx].push(ns_per_mac);
            per_round[idx] = ns_per_mac;
            println!(
                r#"{{"event":"sample","round":{round},"position":{pos},"entry":{:?},"m":{},"k":{},"n":{},"ns_per_mac":{:.9},"ps_per_mac":{:.6},"us_per_matmul":{:.4},"exact":true}}"#,
                e.name,
                inputs.m,
                inputs.k,
                inputs.n,
                ns_per_mac,
                ns_per_mac * 1000.0,
                ns / 1000.0
            );
        }
        let change = (per_round[1] - per_round[0]) / per_round[0] * 100.0;
        changes.push(change);
        println!(
            r#"{{"event":"pair","round":{round},"order":{:?},"baseline_ns_per_mac":{:.9},"candidate_ns_per_mac":{:.9},"paired_time_change_percent":{:.4},"candidate_faster":{}}}"#,
            order.label(),
            per_round[0],
            per_round[1],
            change,
            per_round[1] < per_round[0]
        );
    }

    let mut medians = [0.0f64; 2];
    for i in 0..2 {
        let mut v = times[i].clone();
        medians[i] = median(&mut v);
        println!(
            r#"{{"event":"median","entry":{:?},"m":{},"k":{},"n":{},"ns_per_mac":{:.9},"ps_per_mac":{:.6},"us_per_matmul":{:.4},"shared_bytes":{}}}"#,
            entries[i].name,
            inputs.m,
            inputs.k,
            inputs.n,
            medians[i],
            medians[i] * 1000.0,
            medians[i] * macs / 1000.0,
            entries[i].shared_bytes
        );
    }

    println!(
        r#"{{"event":"process_complete","pid":{},"order":{:?},"submits_per_sample":{BATCH},"pairs":{},"wins":{},"median_paired_time_change_percent":{:.4},"median_speedup":{:.4}}}"#,
        std::process::id(),
        order.label(),
        changes.len(),
        changes.iter().filter(|c| **c < 0.0).count(),
        median(&mut changes),
        medians[0] / medians[1]
    );

    Ok(())
}
