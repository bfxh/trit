//! 判定与读数：把 `Σ_s u_s ⊗ v_s ⊗ w_s == 矩阵乘法张量` 逐三元组算成「等于 1 / 不等于 1」。
//!
//! 恒等式写法：对每个 `(i, j, l)`（`i < m`、`j < n`、`l < k`），
//! `Σ_s u_s[i, j] · v_s[j, l] · w_s[i, l]` 必须精确等于 1。只要有任意一个三元组
//! 不等于 1，方案就不是这套尺寸的矩阵乘法——不接受「近似成立」。
//!
//! 加法口径（写进证书，免得和文献对不上时各说各话）：
//! - `linear_adds`：每项里合成 `⟨u, A⟩` 与 `⟨v, B⟩` 所需的加，`nnz − 1`；
//! - `output_adds`：每个输出元素把各项累加起来的加，`Σ nnz(w) − 有项的输出个数`；
//! - `additions`：两者之和。Strassen 在这个口径下是 7 乘 + 18 加，与文献一致。

use thiserror::Error;

use crate::rat::Rat;
use crate::scheme::{Scheme, TensorError};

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

/// 第一个不成立的三元组。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BadTriple {
    /// A 的行号。
    pub i: usize,
    /// 内积维下标。
    pub j: usize,
    /// C 的列号。
    pub l: usize,
    /// 实际算出来的值。
    pub got: Rat,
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
    let triples = scheme.m * scheme.n * scheme.k;
    let work = triples.saturating_mul(scheme.rank());
    if work > MAX_WORK {
        return Err(CertifyError::Budget {
            triples,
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
                    first_bad = Some(BadTriple { i, j, l, got: acc });
                    break 'outer;
                }
            }
        }
    }

    let stats = Stats::measure(scheme);
    Ok(Certificate {
        m: scheme.m,
        n: scheme.n,
        k: scheme.k,
        rank: scheme.rank(),
        ok: first_bad.is_none(),
        checked,
        total: triples,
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
mod tests {
    use super::*;
    use crate::scheme::Scheme;

    const STRASSEN: &str = include_str!("../schemes/strassen_2x2x2.json");
    const NAIVE: &str = include_str!("../schemes/naive_2x2x2.json");

    fn strassen() -> Scheme {
        Scheme::from_json(STRASSEN).expect("样例合法")
    }

    #[test]
    fn strassen_passes_with_literature_counts() {
        let cert = certify(&strassen()).expect("不溢出");
        assert!(cert.ok);
        assert_eq!(cert.rank, 7);
        assert_eq!(cert.additions, 18);
        assert_eq!(cert.max_coeff_bits, 1);
        assert!((cert.ratio - 0.875).abs() < 1e-12);
        let exponent = cert.exponent.expect("n > 1");
        assert!((exponent - 2.807_354_922).abs() < 1e-9, "{exponent}");
    }

    #[test]
    fn naive_passes_with_one_add_per_output() {
        let cert = certify(&Scheme::from_json(NAIVE).expect("样例合法")).expect("不溢出");
        assert!(cert.ok);
        assert_eq!(cert.rank, 8);
        assert_eq!(cert.additions, 4);
        assert_eq!(cert.output_adds, 4);
    }

    #[test]
    fn tampering_is_caught_at_the_first_triple() {
        let mut scheme = strassen();
        scheme.terms[0].w[0] = Rat::new(2, 1).expect("合法");
        let cert = certify(&scheme).expect("不溢出");
        assert!(!cert.ok);
        let bad = cert.first_bad.expect("应当有坏点");
        assert_eq!((bad.i, bad.j, bad.l), (0, 0, 0));
        assert_eq!(cert.checked, 1);
    }

    #[test]
    fn a_dropped_term_breaks_the_identity() {
        let mut scheme = Scheme::from_json(NAIVE).expect("样例合法");
        scheme.terms.pop();
        let cert = certify(&scheme).expect("不溢出");
        assert!(!cert.ok);
        let bad = cert.first_bad.expect("应当有坏点");
        assert_eq!((bad.i, bad.j, bad.l), (1, 1, 1));
        assert_eq!(cert.checked, 8);
    }

    #[test]
    fn kron_levels_keep_the_exponent() {
        let base = strassen();
        let square = base.kron(&base).expect("复合合法");
        let cert = certify(&square).expect("不溢出");
        assert!(cert.ok);
        assert_eq!(cert.rank, 49);
        assert!((cert.exponent.expect("n > 1") - 2.807_354_922).abs() < 1e-9);
        let cube = square.kron(&base).expect("复合合法");
        let cert = certify(&cube).expect("不溢出");
        assert!(cert.ok);
        assert_eq!(cert.rank, 343);
        assert_eq!((cert.m, cert.n, cert.k), (8, 8, 8));
    }
}
