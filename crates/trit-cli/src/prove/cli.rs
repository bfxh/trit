//! `trit prove` 的命令行参数。
//!
//! 从 `main.rs` 搬出来的原因很直接：`main.rs` 贴着 787 行的台账上限，而每个子命令的
//! 参数块都在往那个数字上堆。`#[command(flatten)]` 之后 `main.rs` 只留一个变体头。

use std::path::PathBuf;

use clap::Args;

use crate::output::Format;

/// `trit prove` 的参数。
#[derive(Debug, Args)]
pub(crate) struct ProveArgs {
    /// 左侧表达式，例如 `(x+1)^2`。`--check` 时可省略。
    #[arg(allow_hyphen_values = true)]
    pub(crate) left: Option<String>,
    /// 右侧表达式，例如 `x^2+2*x+1`。`--check` 时可省略。
    #[arg(allow_hyphen_values = true)]
    pub(crate) right: Option<String>,
    /// 用 `GF(2^k)[x]` 后端（默认 `GF(3)[x]`）。
    #[arg(long)]
    pub(crate) gf2: bool,
    /// 用 `Z[x]` 后端：整数展开、逐系数比较。结论最强，但必须展开。
    #[arg(long, conflicts_with = "gf2")]
    pub(crate) int: bool,
    /// `GF(2^k)` 的 `k`（1..=8）。
    #[arg(long, value_name = "K", default_value_t = 8)]
    pub(crate) width: u8,
    /// `GF(2^k)` 的约简多项式（十六进制），例如 `0x11b`。
    #[arg(long, value_name = "HEX")]
    pub(crate) modulus: Option<String>,
    /// 残数预算：`GF(3)` 是模数总次数下限，`GF(2^k)` 是线性模数个数。
    #[arg(long, value_name = "N")]
    pub(crate) budget: Option<usize>,
    /// 输出格式。
    #[arg(long, short = 'f', value_name = "FORMAT", default_value = "table")]
    pub(crate) format: Format,
    /// 把证书写到这个文件（JSON）。
    #[arg(long, value_name = "FILE")]
    pub(crate) cert: Option<PathBuf>,
    /// 只复核一份证书：不重新判定。
    #[arg(long, value_name = "FILE", conflicts_with_all = ["left", "right", "gf2", "int", "modulus", "budget", "cert"])]
    pub(crate) check: Option<PathBuf>,
}
