use crate::rat::Rat;
use crate::scheme::Scheme;
use crate::verify::{BadTriple, CertifyError};

pub(crate) fn estimate_sparse_work(scheme: &Scheme) -> usize {
    scheme.terms.iter().fold(0usize, |acc, term| {
        let term_work = nonzeros(&term.u)
            .saturating_mul(nonzeros(&term.v))
            .saturating_mul(nonzeros(&term.w));
        acc.saturating_add(term_work)
    })
}

pub(crate) fn check_off_diagonal(
    scheme: &Scheme,
    checked: &mut usize,
) -> Result<Option<BadTriple>, CertifyError> {
    let mn = scheme.m * scheme.n;
    let nk = scheme.n * scheme.k;
    let u_nz: Vec<Vec<(usize, Rat)>> = scheme.terms.iter().map(|t| nonzero_entries(&t.u)).collect();
    let v_nz: Vec<Vec<(usize, Rat)>> = scheme.terms.iter().map(|t| nonzero_entries(&t.v)).collect();
    let mut acc = vec![Rat::ZERO; mn * nk];
    for i3 in 0..scheme.m {
        for l3 in 0..scheme.k {
            let c_idx = i3 * scheme.k + l3;
            acc.fill(Rat::ZERO);
            for (s, term) in scheme.terms.iter().enumerate() {
                let c = term.w[c_idx];
                if c.is_zero() {
                    continue;
                }
                for &(a_idx, a) in &u_nz[s] {
                    let ac = a.checked_mul(c).ok_or(CertifyError::Overflow("u·w"))?;
                    let row = a_idx * nk;
                    for &(b_idx, b) in &v_nz[s] {
                        let scaled = ac.checked_mul(b).ok_or(CertifyError::Overflow("(u·w)·v"))?;
                        let slot = row + b_idx;
                        acc[slot] = acc[slot]
                            .checked_add(scaled)
                            .ok_or(CertifyError::Overflow("Σ"))?;
                    }
                }
            }
            for a_idx in 0..mn {
                let (i1, j1) = (a_idx / scheme.n, a_idx % scheme.n);
                let row = a_idx * nk;
                for b_idx in 0..nk {
                    let (j2, l2) = (b_idx / scheme.k, b_idx % scheme.k);
                    if i1 == i3 && j1 == j2 && l2 == l3 {
                        continue;
                    }
                    *checked += 1;
                    let got = acc[row + b_idx];
                    if got != Rat::ZERO {
                        return Ok(Some(BadTriple {
                            i: i3,
                            j: j1,
                            l: l3,
                            got,
                            expected: Rat::ZERO,
                            entry: (i1, j1, j2, l2, i3, l3),
                        }));
                    }
                }
            }
        }
    }
    Ok(None)
}

fn nonzeros(values: &[Rat]) -> usize {
    values.iter().filter(|value| !value.is_zero()).count()
}

fn nonzero_entries(values: &[Rat]) -> Vec<(usize, Rat)> {
    values
        .iter()
        .copied()
        .enumerate()
        .filter(|(_, value)| !value.is_zero())
        .collect()
}
