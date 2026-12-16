//! MCP 写并发与大工件基准：`wsp_patch` 多 worker、MB 级 `wsp_read` 解析。
//!
//! 运行：`cargo run -p trit-wspace --release --example mcp_bench_write`
//!
//! 输出一行 JSON。绝对值随机器变化，**比值与量级**才是要守住的结论。
//! 这里只测进程内 stdio；RSS 需要在进程外采样，见 `MCP-PERF.md`。

use std::io::{self, Cursor};
use std::time::Instant;

use serde_json::{Value, json};
use trit_wspace::mcp::{Mcp, serve_concurrent};
use trit_wspace::{Layer, Net, to_wsp};

const WRITE_REQUESTS: usize = 64;
const CONCURRENCY: [usize; 4] = [1, 2, 4, 8];
const LARGE_HIDDEN: usize = 2048;
const LARGE_ROUNDS: usize = 10;

fn small_net() -> Net {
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

fn large_net(hidden: usize) -> Net {
    let weights: Vec<i8> = (0..hidden * hidden)
        .map(|index| ((index * 7 + index / hidden) % 3) as i8 - 1)
        .collect();
    let biases: Vec<i8> = (0..hidden).map(|index| (index % 3) as i8 - 1).collect();
    let readout: Vec<i8> = (0..hidden)
        .map(|index| ((index * 5) % 3) as i8 - 1)
        .collect();
    Net::new(vec![
        Layer::new(hidden, hidden, &weights, &biases).expect("hidden"),
        Layer::new(1, hidden, &readout, &[-1]).expect("output"),
    ])
    .expect("net")
}

fn line(id: usize, name: &str, args: &Value) -> String {
    json!({
        "jsonrpc": "2.0", "id": id, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    })
    .to_string()
}

fn write_round(workers: usize) -> f64 {
    let artifact = to_wsp(&small_net());
    let patch = json!({
        "version": 1,
        "edits": [{"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "0"}]
    });
    let mut lines = String::new();
    for index in 0..WRITE_REQUESTS {
        lines.push_str(&line(
            index,
            "wsp_patch",
            &json!({
                "artifact": artifact,
                "patch": patch,
                "inline_artifact": false,
            }),
        ));
        lines.push('\n');
    }
    let started = Instant::now();
    serve_concurrent(Cursor::new(lines.into_bytes()), io::sink(), workers).expect("serve");
    started.elapsed().as_secs_f64() * 1000.0
}

fn large_read(server: &Mcp, artifact: &str) -> (f64, usize) {
    let started = Instant::now();
    let result = server
        .dispatch(&json!({
            "jsonrpc": "2.0", "id": 1, "method": "tools/call",
            "params": {"name": "wsp_read", "arguments": {
                "artifact": artifact,
                "inline_artifact": false,
            }},
        }))
        .expect("read");
    assert_eq!(result["result"]["isError"], false, "{result}");
    (started.elapsed().as_secs_f64() * 1000.0, artifact.len())
}

fn main() {
    let mut write = serde_json::Map::new();
    for workers in CONCURRENCY {
        let ms = write_round(workers);
        write.insert(
            workers.to_string(),
            json!({
                "total_ms": ms,
                "rps": WRITE_REQUESTS as f64 / (ms / 1000.0),
            }),
        );
    }

    let artifact = to_wsp(&large_net(LARGE_HIDDEN));
    let server = Mcp::new();
    for _ in 0..3 {
        large_read(&server, &artifact);
    }
    let mut samples = Vec::with_capacity(LARGE_ROUNDS);
    for _ in 0..LARGE_ROUNDS {
        samples.push(large_read(&server, &artifact).0);
    }
    samples.sort_by(|left, right| left.total_cmp(right));
    let p50 = samples[samples.len() / 2];
    let p95 = samples[(samples.len() as f64 * 0.95) as usize - 1];
    let bytes = artifact.len();

    let output = json!({
        "fixture": {
            "small_arch": [2, 32, 1],
            "large_arch": [1, LARGE_HIDDEN, LARGE_HIDDEN],
            "large_artifact_bytes": bytes,
            "write_requests": WRITE_REQUESTS,
        },
        "stdio_write_patch": write,
        "large_wsp_read_ms": {
            "p50": p50,
            "p95": p95,
            "mb_per_s_p50": (bytes as f64 / 1_000_000.0) / (p50 / 1000.0),
        },
        "profile": "release",
    });
    println!("{}", serde_json::to_string_pretty(&output).expect("json"));
}
