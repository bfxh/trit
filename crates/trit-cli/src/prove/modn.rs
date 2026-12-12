//! `prove --mod-n`：`Z/nZ[x,y,z]` 后端。定位夹在 `--int` 与 `GF(3)` 之间：`--int` 最硬但必须展开、系数越过 `i128` 就报 `Unknown`；`GF(2)`/`GF(3)` 不展开、靠特征小。`Z/nZ` 每步取模，能判 `(x+1)^1000`。
//! 强弱方向决定结论怎么用：`Z` 上成立蕴含在 `Z/nZ` 上成立，所以这里的**证伪可以原样
//! 采信**；反过来不成立，所以「证成」默认只说明模 `n` 相等。例外是系数界小到 `|c_i| < n`
//! 的时候——差只能是零，模结论就升回整数恒等，见 `width`；多个互素模数把这条界撑到
//! 128 位以外，见 `multi`。
//! 除法按交叉相乘归约：`a/b ≡ c/d` 判 `a*d ≡ c*b`。这是**充分**条件——证的是有理
//! 函数恒等，不保证分母不为零处有定义；合数模下有零因子，交叉相乘也不是必要条件。
//! 证书 `kind` 是 `modn-expansion` 而非 `expansion`：`--check` 靠它区分模表与整数表；多模是 `modn-multi`，表按模数序排成数组。
mod ast;
mod b64;
mod cert;
mod cert_build;
pub(crate) mod cert_form;
mod cert_lhs;
mod cert_multi;
mod digest;
mod digest_check;
mod fail;
mod judge;
pub(crate) mod multi;
mod proven;
mod proven_text;
pub(crate) mod refuted;
mod run;
mod show;
mod table;
mod verdict;
pub(crate) mod wide;
mod width;

pub(super) use show::{describe, terms_json};
pub(in crate::prove) use verdict::{ModJudged, ModVerdict};
pub(crate) use {cert::check_modn, cert_build::expansion, judge::judge, run::run_mod};
