//! MCP 性能基准：验证前向次数、工件/oracle 引用、顺序 vs 并发 stdio。
//!
//! 运行：`cargo run -p trit-wspace --release --example mcp_bench`
//!
//! 输出一行 JSON，便于把读数贴进 `docs/research/MCP-PERF.md`。基准只测
//! 本机单进程；绝对值随机器变化，**比值**才是这里要守住的结论。

use std::io::{self, Cursor, Write};
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::mcp::{Mcp, serve_concurrent};
use trit_wspace::{Layer, Net, Oracle, eval, to_wsp, wire};

const VERIFY_ROUNDS: usize = 30;
const SERVER_REQUESTS: usize = 256;
const CONCURRENCY: [usize; 4] = [1, 2, 4, 8];

fn sample_net() -> Net {
    let hidden = 32;
    let mut first = Vec::with_capacity(hidden * 2);
    for index in 0..hidden * 2 {
        first.push((index % 3) as i8 - 1);
    }
    let mut second = Vec::with_capacity(hidden);
    for index in 0..hidden {
        second.push(((index * 7) % 3) as i8 - 1);
    }
    let biases: Vec<i8> = (0..hidden).map(|index| (index % 3) as i8 - 1).collect();
    Net::new(vec![
        Layer::new(hidden, 2, &first, &biases).expect("hidden"),
        Layer::new(1, hidden, &second, &[-1]).expect("output"),
    ])
    .expect("net")
}

fn timing<F: FnMut()>(rounds: usize, mut body: F) -> (f64, f64, f64) {
    for _ in 0..3 {
        body();
    }
    let mut samples = Vec::with_capacity(rounds);
    for _ in 0..rounds {
        let started = Instant::now();
        body();
        samples.push(started.elapsed().as_secs_f64() * 1000.0);
    }
    samples.sort_by(|left, right| left.total_cmp(right));
    let mean = samples.iter().sum::<f64>() / samples.len() as f64;
    let percentile = |fraction: f64| {
        let index = ((samples.len() as f64 - 1.0) * fraction).round() as usize;
        samples[index]
    };
    (mean, percentile(0.5), percentile(0.95))
}

fn request(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 1, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    server.dispatch(&request).expect("response")["result"].clone()
}

fn payload(result: &Value) -> Value {
    let text = result["content"][0]["text"].as_str().expect("text");
    serde_json::from_str(text).expect("json")
}

/// 只统计写入，不保存响应，避免基准本身分配整段输出。
struct Sink(Arc<AtomicUsize>);

impl Write for Sink {
    fn write(&mut self, buffer: &[u8]) -> io::Result<usize> {
        self.0.fetch_add(buffer.len(), Ordering::Relaxed);
        Ok(buffer.len())
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}

fn server_round(workers: usize) -> (f64, usize) {
    let mut lines = String::new();
    for index in 0..SERVER_REQUESTS {
        lines.push_str(&json!({"jsonrpc": "2.0", "id": index, "method": "tools/list"}).to_string());
        lines.push('\n');
    }
    let bytes = Arc::new(AtomicUsize::new(0));
    let started = Instant::now();
    serve_concurrent(
        Cursor::new(lines.into_bytes()),
        Sink(Arc::clone(&bytes)),
        workers,
    )
    .expect("serve");
    (
        started.elapsed().as_secs_f64() * 1000.0,
        bytes.load(Ordering::Relaxed),
    )
}

fn main() {
    let net = sample_net();
    let oracle = Oracle::sampled_behavior(&net, 2, 512, 7).expect("oracle");
    let artifact = to_wsp(&net);
    let oracle_value = wire::oracle_to_value(&oracle);

    // 旧流程：exact/loss/accuracy/mismatches/classification 各自跑一遍前向。
    let (old_mean, old_p50, old_p95) = timing(VERIFY_ROUNDS, || {
        for _ in 0..6 {
            std::hint::black_box(oracle.outputs_of(&net).expect("outputs"));
        }
    });
    // 新流程：一次 outputs_of 派生全部读数。
    let (new_mean, new_p50, new_p95) = timing(VERIFY_ROUNDS, || {
        std::hint::black_box(eval::evaluate(&net, &oracle).expect("evaluate"));
    });

    let server = Mcp::new();
    let (text_mean, text_p50, text_p95) = timing(VERIFY_ROUNDS, || {
        let result = request(
            &server,
            "wsp_verify",
            json!({"artifact": artifact, "oracle": oracle_value}),
        );
        std::hint::black_box(result);
    });
    let reference = payload(&request(
        &server,
        "wsp_read",
        json!({"artifact": artifact, "inline_artifact": false}),
    ))["artifact_ref"]
        .as_str()
        .expect("artifact ref")
        .to_string();
    let oracle_reference = payload(&request(
        &server,
        "wsp_verify",
        json!({"artifact": reference, "oracle": oracle_value}),
    ))["oracle_ref"]
        .as_str()
        .expect("oracle ref")
        .to_string();
    let (ref_mean, ref_p50, ref_p95) = timing(VERIFY_ROUNDS, || {
        let result = request(
            &server,
            "wsp_verify",
            json!({"artifact": reference, "oracle_ref": oracle_reference}),
        );
        std::hint::black_box(result);
    });

    let mut concurrency = serde_json::Map::new();
    for workers in CONCURRENCY {
        let (ms, bytes) = server_round(workers);
        concurrency.insert(
            workers.to_string(),
            json!({
                "total_ms": ms,
                "rps": SERVER_REQUESTS as f64 / (ms / 1000.0),
                "out_bytes": bytes,
            }),
        );
    }

    let stats = payload(&request(&server, "wsp_stats", json!({})));

    let output = json!({
        "fixture": {
            "arch": [2, 32, 1],
            "oracle_samples": oracle.len(),
            "artifact_bytes": artifact.len(),
            "oracle_json_bytes": oracle_value.to_string().len(),
        },
        "verify_forward": {
            "old_six_passes_ms": {"mean": old_mean, "p50": old_p50, "p95": old_p95},
            "single_pass_ms": {"mean": new_mean, "p50": new_p50, "p95": new_p95},
            "speedup": old_mean / new_mean,
        },
        "mcp_wsp_verify_ms": {
            "inline_text_and_oracle": {"mean": text_mean, "p50": text_p50, "p95": text_p95},
            "artifact_ref_and_oracle_ref": {"mean": ref_mean, "p50": ref_p50, "p95": ref_p95},
            "speedup": text_mean / ref_mean,
        },
        "stdio_tools_list": concurrency,
        "server_stats": stats,
        "profile": "release",
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
