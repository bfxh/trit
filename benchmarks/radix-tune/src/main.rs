//! 进制调参基准：LSD 基数排序位宽、固定扇出 trie 分支因子、倾斜/重复分布
//! 与稀疏/压缩 trie（ART、Patricia）对照；CLI 与口径见 `cli.rs` 和 README。

mod cli;
mod radix_sort;
mod sort_bench;
mod sort_dist_bench;
mod sparse_trie;
mod trie;
mod trie_bench;
mod trie_compare;

fn main() {
    cli::run();
}
