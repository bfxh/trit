//! 判定与读数：把 `Σ_s u_s ⊗ v_s ⊗ w_s == 矩阵乘法张量` 逐 Brent 方程精确判定。
//!
//! 完整 Brent 恒等式：对全部 `m²·n²·k²` 个六元组 `(i1, j1, j2, l2, i3, l3)`，
//! `Σ_s u_s[i1, j1] · v_s[j2, l2] · w_s[i3, l3] == δ(i1, i3)·δ(j1, j2)·δ(l2, l3)`。
//! 既查 `m·n·k` 条对角项等于 1，也查其余 `m²·n²·k² − m·n·k` 条交叉项等于 0。
//!
//! 加法口径（写进证书，免得和文献对不上时各说各话）：
//! - `linear_adds`：每项里合成 `⟨u, A⟩` 与 `⟨v, B⟩` 所需的加，`nnz − 1`；
//! - `output_adds`：每个输出元素把各项累加起来的加，`Σ nnz(w) − 有项的输出个数`；
//! - `additions`：两者之和。Strassen 在这个口径下是 7 乘 + 18 加，与文献一致。

use thiserror::Error;

use crate::rat::Rat;
use crate::scheme::{Scheme, TensorError};
#[path = "verify_brent.rs"]
mod brent;

/// 一次验证最多允许的「三元组 × 项数」次数。
pub const MAX_WORK: usize = 100_000_000;

/// 证书错误。
#[derive(Debug, Error)]
pub enum CertifyError {
    /// 方案本身非法。
    #[error("{0}")]
    Scheme(#[from] TensorError),
    /// 规模超出预算。
    #[error("验证预算不足：{triples} 个三元组 × {terms} 项 = {work}")]
    Budget {
        /// 三元组个数。
        triples: usize,
        /// 项数。
        terms: usize,
        /// 乘积。
        work: usize,
    },
    /// 有理数运算溢出。
    #[error("有理数溢出（{0}）")]
    Overflow(&'static str),
}

/// 第一个不成立的 Brent 方程。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BadTriple {
    /// A/C 的行号（非对角时为 `i3`）。
    pub i: usize,
    /// 内积维下标（非对角时为 `j1`）。
    pub j: usize,
    /// B/C 的列号（非对角时为 `l3`）。
    pub l: usize,
    /// 实际算出来的值。
    pub got: Rat,
    /// 期望值（对角项为 `1`，非对角交叉项为 `0`）。
    pub expected: Rat,
    /// 完整六元组 `(i1, j1, j2, l2, i3, l3)`。
    pub entry: (usize, usize, usize, usize, usize, usize),
}

/// 一次验证的完整读数。
#[derive(Debug, Clone, PartialEq)]
pub struct Certificate {
    /// A 的行数。
    pub m: usize,
    /// 内积维。
    pub n: usize,
    /// B 的列数。
    pub k: usize,
    /// 乘法个数。
    pub rank: usize,
    /// 恒等式是否处处成立。
    pub ok: bool,
    /// 已检查的三元组个数（失败时停在第一个坏点）。
    pub checked: usize,
    /// 三元组总数。
    pub total: usize,
    /// 第一个坏点。
    pub first_bad: Option<BadTriple>,
    /// 加法总数（线性组合 + 输出累加）。
    pub additions: usize,
    /// 线性组合里的加。
    pub linear_adds: usize,
    /// 输出累加里的加。
    pub output_adds: usize,
    /// 系数最大位宽（分子、分母取大）。
    pub max_coeff_bits: u32,
    /// `rank / (m·n·k)`。
    pub ratio: f64,
    /// `log_n(rank)`；`n = 1` 时没有意义。
    pub exponent: Option<f64>,
}

impl Certificate {
    /// 转成 JSON 证书，字段名与 `verify --json` 输出一致。
    #[must_use]
    pub fn to_json(&self) -> serde_json::Value {
        let first_bad = self.first_bad.as_ref().map(|bad| {
            serde_json::json!({
                "i": bad.i,
                "j": bad.j,
                "l": bad.l,
                "got": bad.got.to_string(),
                "expected": bad.expected.to_string(),
                "entry": [
                    bad.entry.0,
                    bad.entry.1,
                    bad.entry.2,
                    bad.entry.3,
                    bad.entry.4,
                    bad.entry.5,
                ],
            })
        });
        serde_json::json!({
            "ok": self.ok,
            "m": self.m,
            "n": self.n,
            "k": self.k,
            "rank": self.rank,
            "checked": self.checked,
            "total": self.total,
            "additions": self.additions,
            "linear_adds": self.linear_adds,
            "output_adds": self.output_adds,
            "max_coeff_bits": self.max_coeff_bits,
            "ratio": self.ratio,
            "exponent": self.exponent,
            "naive_rank": self.m * self.n * self.k,
            "first_bad": first_bad,
        })
    }
}

/// 验证一个方案，并给出读数。
pub fn certify(scheme: &Scheme) -> Result<Certificate, CertifyError> {
    let mn = scheme.m * scheme.n;
    let nk = scheme.n * scheme.k;
    let mk = scheme.m * scheme.k;
    let triples = scheme.m * scheme.n * scheme.k;
    let total = mn
        .checked_mul(nk)
        .and_then(|value| value.checked_mul(mk))
        .ok_or(CertifyError::Budget {
            triples: usize::MAX,
            terms: scheme.rank(),
            work: usize::MAX,
        })?;
    let sparse_work = brent::estimate_sparse_work(scheme);
    let diag_work = triples.saturating_mul(scheme.rank());
    let work = diag_work.max(sparse_work).max(total);
    if work > MAX_WORK {
        return Err(CertifyError::Budget {
            triples: total,
            terms: scheme.rank(),
            work,
        });
    }

    let mut first_bad = None;
    let mut checked = 0;
    'outer: for i in 0..scheme.m {
        for j in 0..scheme.n {
            for l in 0..scheme.k {
                let mut acc = Rat::ZERO;
                for term in &scheme.terms {
                    let a = term.u[i * scheme.n + j];
                    if a.is_zero() {
                        continue;
                    }
                    let b = term.v[j * scheme.k + l];
                    if b.is_zero() {
                        continue;
                    }
                    let c = term.w[i * scheme.k + l];
                    if c.is_zero() {
                        continue;
                    }
                    let product = a.checked_mul(b).ok_or(CertifyError::Overflow("u·v"))?;
                    let scaled = product
                        .checked_mul(c)
                        .ok_or(CertifyError::Overflow("(u·v)·w"))?;
                    acc = acc.checked_add(scaled).ok_or(CertifyError::Overflow("Σ"))?;
                }
                checked += 1;
                if acc != Rat::ONE {
                    first_bad = Some(BadTriple {
                        i,
                        j,
                        l,
                        got: acc,
                        expected: Rat::ONE,
                        entry: (i, j, j, l, i, l),
                    });
                    break 'outer;
                }
            }
        }
    }

    if first_bad.is_none() {
        first_bad = brent::check_off_diagonal(scheme, &mut checked)?;
    }

    let stats = Stats::measure(scheme);
    Ok(Certificate {
        m: scheme.m,
        n: scheme.n,
        k: scheme.k,
        rank: scheme.rank(),
        ok: first_bad.is_none(),
        checked,
        total,
        first_bad,
        additions: stats.linear_adds + stats.output_adds,
        linear_adds: stats.linear_adds,
        output_adds: stats.output_adds,
        max_coeff_bits: stats.max_coeff_bits,
        ratio: scheme.rank() as f64 / triples as f64,
        exponent: if scheme.n > 1 {
            Some((scheme.rank() as f64).ln() / (scheme.n as f64).ln())
        } else {
            None
        },
    })
}

struct Stats {
    linear_adds: usize,
    output_adds: usize,
    max_coeff_bits: u32,
}

impl Stats {
    fn measure(scheme: &Scheme) -> Self {
        let mut linear_adds = 0;
        let mut output_adds = 0;
        let mut max_coeff_bits = 0;
        let mut covered = vec![false; scheme.m * scheme.k];
        for term in &scheme.terms {
            let (au, av, aw) = (nonzeros(&term.u), nonzeros(&term.v), nonzeros(&term.w));
            if au > 0 {
                linear_adds += au - 1;
            }
            if av > 0 {
                linear_adds += av - 1;
            }
            output_adds += aw;
            for (index, value) in term.w.iter().enumerate() {
                if !value.is_zero() {
                    covered[index] = true;
                    max_coeff_bits = max_coeff_bits.max(value.bits());
                }
            }
            for value in term.u.iter().chain(&term.v) {
                max_coeff_bits = max_coeff_bits.max(value.bits());
            }
        }
        output_adds -= covered.iter().filter(|hit| **hit).count();
        Self {
            linear_adds,
            output_adds,
            max_coeff_bits,
        }
    }
}

fn nonzeros(values: &[Rat]) -> usize {
    values.iter().filter(|value| !value.is_zero()).count()
}

#[cfg(test)]
#[path = "verify_tests.rs"]
mod tests;
