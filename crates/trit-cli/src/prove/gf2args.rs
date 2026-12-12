//! `GF(2^k)` 后端自己的两个参数。
//!
//! 搬到独立结构里是为了给 `--gf3` 腾出 `cli.rs` 的行数——那边贴着 45 行上限。

use clap::Args;

/// `GF(2^k)` 后端的参数。
#[derive(Debug, Args)]
pub(crate) struct Gf2Args {
    /// `GF(2^k)` 的 `k`（1..=8）。
    #[arg(long, value_name = "K", default_value_t = 8)]
    pub(crate) width: u8,
    /// `GF(2^k)` 的约简多项式（十六进制），例如 `0x11b`。
    #[arg(long, value_name = "HEX")]
    pub(crate) modulus: Option<String>,
}
