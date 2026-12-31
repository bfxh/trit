//! overtone-rs: a pure-Rust inference port of Overtone (base + small).

use candle_core::Result;
use std::env;

use trit_overtone::pipeline::{self, Options};
use trit_overtone::spectral;

fn main() {
    if let Err(e) = run() {
        eprintln!("error: {e}");
        std::process::exit(1);
    }
}

fn run() -> Result<()> {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.iter().any(|a| a == "--selftest") {
        spectral::selftest()?;
        return Ok(());
    }
    if args.iter().any(|a| a == "--version") {
        println!("trit-overtone {}", trit_overtone::VERSION);
        return Ok(());
    }
    if args.len() < 2 {
        eprintln!(
            "usage: overtone-rs <input> <output.flac|wav> [--weights path[.xz]] [--config path] [--model base|small] [--steps 2] [--seed 42] [--max-seconds N] [--dtype f32|f16|bf16] [--jobs N] [--builtin-codec]"
        );
        return Ok(());
    }
    let input = &args[0];
    let output = &args[1];
    let mut model_size: Option<String> = None;
    let mut weights_override: Option<String> = None;
    let mut config_override: Option<String> = None;
    let mut opts = Options::default();
    let mut i = 2;
    while i < args.len() {
        match args[i].as_str() {
            "--weights" => {
                weights_override = Some(args[i + 1].clone());
                i += 2;
            }
            "--config" => {
                config_override = Some(args[i + 1].clone());
                i += 2;
            }
            "--model" => {
                model_size = Some(args[i + 1].to_ascii_lowercase());
                i += 2;
            }
            "--steps" => {
                opts.steps = args[i + 1]
                    .parse()
                    .map_err(|e: std::num::ParseIntError| candle_core::Error::Msg(e.to_string()))?;
                i += 2;
            }
            "--seed" => {
                opts.seed = args[i + 1]
                    .parse()
                    .map_err(|e: std::num::ParseIntError| candle_core::Error::Msg(e.to_string()))?;
                i += 2;
            }
            "--max-seconds" => {
                opts.max_seconds = Some(
                    args[i + 1]
                        .parse()
                        .map_err(|e: std::num::ParseFloatError| candle_core::Error::Msg(e.to_string()))?,
                );
                i += 2;
            }
            "--dtype" => {
                opts.dtype = pipeline::parse_dtype(&args[i + 1])?;
                i += 2;
            }
            "--jobs" => {
                opts.jobs = args[i + 1]
                    .parse()
                    .map_err(|e: std::num::ParseIntError| candle_core::Error::Msg(e.to_string()))?;
                i += 2;
            }
            "--builtin-codec" => {
                opts.builtin_codec = true;
                i += 1;
            }
            other => {
                return Err(candle_core::Error::Msg(format!("unknown argument: {other}")));
            }
        }
    }
    let tag = model_size.unwrap_or_else(|| "base".to_string());
    let (default_w, default_c) = match tag.as_str() {
        "small" => ("overtone-small.safetensors", "overtone-small.json"),
        "base" => ("overtone-base.safetensors", "overtone-base.json"),
        other => {
            return Err(candle_core::Error::Msg(format!(
                "unknown model {other} (expected base or small)"
            )))
        }
    };
    let weights = weights_override.unwrap_or_else(|| default_w.to_string());
    let config = config_override.unwrap_or_else(|| default_c.to_string());
    pipeline::process_file(input, output, &weights, &config, &opts)
}
