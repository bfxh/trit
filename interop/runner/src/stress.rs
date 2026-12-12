//! Stream 10,000 reproducible pairs of vectors through the actual Lean executable.
//! A lock-step pipe bounds memory and detects a missing, extra or reordered reply.
use crate::bulk::symbol;
use serde_json::Value;
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::path::Path;
use std::process::{Command, Stdio};
use trit_core::{Ternary, TriVec};

const PAIRS: usize = 10_000;
const SEED: u64 = 0xb017_cafe_d15c_a11e;
fn next(s: &mut u64) -> u64 {
    *s ^= *s << 13;
    *s ^= *s >> 7;
    *s ^= *s << 17;
    *s
}

pub(super) fn compare(lean: &Path) -> Result<(), Box<dyn std::error::Error>> {
    let mut child = Command::new(lean)
        .arg("--bulk-query")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()?;
    let mut wr = BufWriter::new(child.stdin.take().unwrap());
    let mut rd = BufReader::new(child.stdout.take().unwrap());
    let mut seed = SEED;
    let mut bits = 0usize;
    let mut unknowns = 0usize;
    let mut lengths = [false; 131];
    let mut count = 0;
    let result = (|| -> Result<(), Box<dyn std::error::Error>> {
        for _ in 0..PAIRS {
            let len = (next(&mut seed) % 131) as usize;
            lengths[len] = true;
            for _ in 0..2 {
                let xs: Vec<_> = (0..len)
                    .map(|_| {
                        [Ternary::False, Ternary::Unknown, Ternary::True]
                            [(next(&mut seed) % 3) as usize]
                    })
                    .collect();
                let v = TriVec::from_ternary(&xs);
                if v.words() != len.div_ceil(64)
                    || v.unknowns().is_some() != xs.contains(&Ternary::Unknown)
                {
                    return Err(format!("storage shape {count}").into());
                }
                if !len.is_multiple_of(64) {
                    let last = v.ones().last().ok_or("missing last word")?;
                    let tail = *last | v.unknowns().map_or(0, |p| p[p.len() - 1]);
                    if tail >> (len % 64) != 0 {
                        return Err(format!("nonzero padding {count}").into());
                    }
                }
                for &t in &xs {
                    wr.write_all(symbol(t).as_bytes())?;
                }
                writeln!(wr)?;
                wr.flush()?;
                let mut row = String::new();
                rd.read_line(&mut row)?;
                let rec: Value = serde_json::from_str(&row)?;
                let want_id = format!("bulk.random.{count}");
                let vals = rec["expected"].as_array().ok_or("missing expected array")?;
                if rec["id"] != want_id
                    || vals.len() != len
                    || rec.as_object().is_none_or(|m| m.len() != 2)
                {
                    return Err(format!("row {count}: id/length/shape").into());
                }
                for (i, (&t, got)) in xs.iter().zip(vals).enumerate() {
                    let mask = 1u64 << (i % 64);
                    let o = v.ones()[i / 64] & mask != 0;
                    let u = v.unknowns().is_some_and(|p| p[i / 64] & mask != 0);
                    if (o, u) != (t == Ternary::True, t == Ternary::Unknown)
                        || got.as_str() != Some(symbol(v.get(i)))
                        || v.get(i) != t
                    {
                        return Err(format!("DIFF {want_id}[{i}]: Lean={got}, Rust={:?}, scalar={t:?}, planes=({o},{u})",v.get(i)).into());
                    }
                    unknowns += usize::from(t == Ternary::Unknown);
                    bits += 1;
                }
                count += 1;
            }
        }
        if lengths.contains(&false) {
            return Err("missing a length in 0..=130".into());
        }
        Ok(())
    })();
    drop(wr);
    if result.is_err() {
        let _ = child.kill();
        let _ = child.wait();
        return result;
    }
    let extra = rd.fill_buf()?.len();
    drop(rd);
    if extra != 0 {
        let _ = child.kill();
        let _ = child.wait();
        return Err("extra Lean output".into());
    }
    if !child.wait()?.success() {
        return Err("Lean exited unsuccessfully".into());
    }
    println!("bulk random: seed={SEED:#x} pairs={PAIRS} vectors={count} lengths=131 elements={bits} unknown={unknowns} DIFF=0");
    Ok(())
}
