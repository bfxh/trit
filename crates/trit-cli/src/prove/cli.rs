//! `trit prove` 的命令行参数。`#[command(flatten)]` 让 `main.rs` 只留一个变体头——那边贴着 787 行上限。
use super::{Gf2Args, LimitArgs, check_batch::ManifestArgs};
use crate::output::Format;
use std::path::PathBuf;
/// `trit prove` 的参数。
#[derive(Debug, clap::Args)]
pub(crate) struct ProveArgs {
    #[arg(allow_hyphen_values = true)]
    pub(crate) left: Option<String>,
    #[arg(allow_hyphen_values = true)]
    pub(crate) right: Option<String>,
    #[arg(long, help = "用 `GF(2^k)[x]` 后端")]
    pub(crate) gf2: bool,
    #[arg(long, help = "用 `GF(3)[x]` 后端（不指定后端时的老默认，现在是自动流水线）", conflicts_with_all = ["gf2", "int", "mod_n"])]
    pub(crate) gf3: bool,
    /// 用 `Z[x]` 后端：整数展开、逐系数比较。结论最强，但必须展开。
    #[arg(long, conflicts_with = "gf2")]
    pub(crate) int: bool,
    #[arg(long = "mod-n", alias = "zn", value_name = "N", value_delimiter = ',', conflicts_with_all = ["gf2", "int"], help = "用 `Z/nZ[x,y,z,…]` 后端：每步取模，不溢出。给多个模数（`--mod-n 5,7`）时逐模判定。")]
    pub(crate) mod_n: Vec<u64>,
    #[arg(long, conflicts_with_all = ["gf2", "gf3", "int", "mod_n"], help = "只跑赋值反例搜索：代小整数，命中即证伪，不展开。`--witness-deep` 让深扫覆盖所有变量。")]
    pub(crate) witness: bool,
    /// 把表达式化为规范有理式；给两个表达式时分别规范化并判定等价 / 不等价。
    #[arg(long, conflicts_with_all = ["gf2", "gf3", "int", "mod_n", "witness", "witness_deep", "cert_digest", "check", "manifest"])]
    pub(crate) normalize: bool,
    #[arg(long = "witness-deep", requires = "witness")]
    pub(crate) witness_deep: bool,
    #[command(flatten)]
    pub(crate) gf2_args: Gf2Args,
    #[command(flatten)]
    pub(crate) limits: LimitArgs,
    #[arg(long, short = 'f', value_name = "FORMAT", default_value = "table")]
    pub(crate) format: Format,
    #[arg(long, value_name = "FILE")]
    pub(crate) cert: Option<PathBuf>,
    /// 只对模 n 证书有用：每模数存一份「项数:SHA-256」（约 450–750 B），复核重算表再比摘要；gf2/gf3/赋值网格没有项表，组合直接拒。
    #[arg(long, requires = "cert", conflicts_with_all = ["gf2", "gf3", "witness"])]
    pub(crate) cert_digest: bool,
    #[arg(long, value_name = "FILE", num_args = 1.., help = "复核已有证书，可给多份；写 `-` 从标准输入读", conflicts_with_all = ["left", "right", "gf2", "gf3", "int", "mod_n", "modulus", "budget", "cert", "witness_points"])]
    pub(crate) check: Vec<PathBuf>,
    #[command(flatten)]
    pub(crate) manifest: ManifestArgs,
}
