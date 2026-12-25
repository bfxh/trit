//! 进制调参基准：LSD 基数排序的每趟位宽（1–16 bit）与固定扇出 trie 的分支因子
//! （`2^1`–`2^8`）在当前机器缓存层级上的实测扫参。
//!
//! 运行（release）：
//! `cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- sort|trie|all`
//!
//! 口径：
//! - 排序：均匀随机 u32，每轮先把输入复制进工作缓冲区（复制在计时外），计时段只含
//!   直方图、前缀和、重排三段的 LSD passes；基线是同长度 `sort_unstable()`。
//! - trie：32 位键、每层取 `k` bit，层内固定 `2^k` 个子槽位；建树包含节点池分配，
//!   查询为 N 个命中键 + N 个非键交替探针。节点字节 = `(节点数 + 1) × 2^k × 4`
//!   （含 0 号空槽，不含 `Vec` 预留容量与分配器头）。
//! - 每个格点取多轮中位数（轮数随 N 递减，见 `rounds_for`），不设阈值、不做统计检验。
//!   单机、单线程读数；换机器/换编译器可能改变最优格点。

mod radix_sort;
mod sort_bench;
mod trie;
mod trie_bench;

fn main() {
    let mode = std::env::args().nth(1).unwrap_or_else(|| "all".to_string());
    let only: Option<usize> = std::env::args().nth(2).and_then(|arg| arg.parse().ok());
    match mode.as_str() {
        "sort" => sort_bench::run(only),
        "trie" => trie_bench::run(only),
        "all" => {
            sort_bench::run(only);
            trie_bench::run(only);
        }
        other => {
            eprintln!("用法: radix-tune [sort|trie|all]，未识别参数: {other}");
            std::process::exit(2);
        }
    }
}
