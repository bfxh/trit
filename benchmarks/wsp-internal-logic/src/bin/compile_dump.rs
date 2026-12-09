//! `compile` 权重转储（Rust 侧）。
//!
//! 从 stdin 读与 `lean/CompileDump.lean` 相同的 DFA 语料，调用**真实的**
//! `compile.rs::compile`，逐层输出权重/偏置整数流。比对由
//! `scripts/wsp_compile_refine.py` 完成。
//!
//! 本文件是 bin target，用 `#[path]` 直接挂载 `dfa.rs` / `compile.rs` / `word.rs`，
//! 保证检查的是主程序同一份源码，而不是另抄一份。

#![allow(dead_code)]

#[path = "../word.rs"]
mod word;

#[path = "../dfa.rs"]
mod dfa;

#[path = "../compile.rs"]
mod compile;

use std::io::Read;

use dfa::Dfa;

fn main() {
    let mut input = String::new();
    std::io::stdin()
        .read_to_string(&mut input)
        .expect("read stdin");

    let lines: Vec<&str> = input
        .lines()
        .map(str::trim)
        .filter(|line| !line.is_empty())
        .collect();

    let count: usize = lines[0].parse().expect("case count");
    let mut at = 1usize;

    for _ in 0..count {
        let header: Vec<&str> = lines[at].split_whitespace().collect();
        assert_eq!(header[0], "DFA", "bad case header: {}", lines[at]);
        let k: usize = header[1].parse().expect("states");
        let start: usize = header[2].parse().expect("start");
        let max_len: usize = header[3].parse().expect("max_len");

        let accept: Vec<bool> = lines[at + 1].chars().map(|c| c == '1').collect();
        assert_eq!(accept.len(), k, "accept 长度必须等于状态数");

        let mut delta = Vec::with_capacity(k);
        for q in 0..k {
            let row = lines[at + 2 + q];
            let toks: Vec<&str> = row.split_whitespace().collect();
            assert_eq!(toks.len(), 2, "delta 行必须两个目标: {row}");
            let a: usize = toks[0].parse().expect("delta 0");
            let b: usize = toks[1].parse().expect("delta 1");
            delta.push([a, b]);
        }
        at += 2 + k;

        let dfa = Dfa {
            states: k,
            start,
            accept,
            delta,
        };
        let net = compile::compile(&dfa, max_len).expect("compile");

        println!("{}", net.layers().len());
        for layer in net.layers() {
            println!("{} {}", layer.rows(), layer.cols());
            let weights: Vec<String> = layer
                .trits()
                .iter()
                .map(|t| t.to_i8().to_string())
                .collect();
            println!("{}", weights.join(" "));
            let bias: Vec<String> = layer.bias().iter().map(|t| t.to_i8().to_string()).collect();
            println!("{}", bias.join(" "));
        }
    }
}
