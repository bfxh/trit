//! `trit-symbolic` 精确验算：有理数守恒、多项式恒等式、二次方程与 2×2 方程求解。

use crate::sim::{TEST_TRAJ, TRAIN_TRAJ, VAL_TRAJ, oscillator_param, sir_initial};
use trit_symbolic::{Poly, Rat, TritInt, solve_linear_2x2, solve_quadratic};

/// 检查次数 / 失败次数。
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct CountReport {
    /// 检查次数。
    pub checks: usize,
    /// 失败次数。
    pub failures: usize,
}

impl CountReport {
    /// 是否全部通过。
    #[must_use]
    pub fn passed(&self) -> bool {
        self.failures == 0
    }
}

/// 探针输出的 SIR 状态 -> 精确有理数守恒修复。
#[derive(Clone, Debug, Default)]
pub struct RepairReport {
    /// 检查样本数。
    pub checked: usize,
    /// 量化后已经精确满足 `S+I+R=1` 的样本数。
    pub already_exact: usize,
    /// 用 `R=1-S-I` 修复后全部满足约束的样本数。
    pub repaired_ok: usize,
    /// 修复造成的最大绝对改动。
    pub max_abs_shift: f64,
}

/// 精确符号审计报告。
#[derive(Clone, Debug)]
pub struct SymbolicReport {
    /// SIR 精确有理数轨迹的 `S+I+R=1` 检查。
    pub sir_sum: CountReport,
    /// 振子 `x²+y²=1` 精确有理数不变量检查。
    pub oscillator_invariant: CountReport,
    /// 振子由 `x` 与能量反解 `y` 的二次方程检查。
    pub oscillator_quadratic: CountReport,
    /// 旋转矩阵逆求解的 2×2 线性方程检查。
    pub oscillator_linear: CountReport,
    /// 振子不变量多项式恒等式检查。
    pub polynomial_identity: CountReport,
    /// 探针预测的 SIR 守恒修复。
    pub repair: RepairReport,
}

fn rat(n: i64) -> Rat<TritInt> {
    Rat::from_i64(n)
}

fn frac(n: i64, d: i64) -> Rat<TritInt> {
    Rat::new(TritInt::from_i64(n), TritInt::from_i64(d)).expect("非零分母")
}

/// 不依赖约分状态的“恰好为 1”：num == den 即比值 1。
fn is_one(r: &Rat<TritInt>) -> bool {
    r.num() == r.den()
}

/// 生成 SIR 的精确有理数轨迹（与 `sim::simulate_sir` 同一组初值和参数）。
fn exact_sir(k: usize, steps: usize) -> Vec<[Rat<TritInt>; 3]> {
    let (sn, inn, rn) = sir_initial(k);
    let mut s = frac(sn, 1000);
    let mut i = frac(inn, 1000);
    let mut r = frac(rn, 1000);
    let beta = frac(7, 20); // 0.35
    let gamma = frac(2, 25); // 0.08
    let mut out = Vec::with_capacity(steps);
    for step in 0..steps {
        out.push([s.clone(), i.clone(), r.clone()]);
        if step + 1 == steps {
            break;
        }
        let inf = beta.mul(&s).mul(&i);
        let rec = gamma.mul(&i);
        let ns = s.sub(&inf);
        let ni = i.add(&inf).sub(&rec);
        let nr = r.add(&rec);
        s = ns;
        i = ni;
        r = nr;
    }
    out
}

/// 生成有理旋转振子的精确轨迹。
fn exact_oscillator(k: usize, steps: usize) -> Vec<[Rat<TritInt>; 2]> {
    let (p, q) = oscillator_param(k);
    let den = q * q + p * p;
    let mut x = frac(q * q - p * p, den);
    let mut y = frac(2 * p * q, den);
    let c = frac(3, 5);
    let s = frac(4, 5);
    let mut out = Vec::with_capacity(steps);
    for step in 0..steps {
        out.push([x.clone(), y.clone()]);
        if step + 1 == steps {
            break;
        }
        let nx = c.mul(&x).sub(&s.mul(&y));
        let ny = s.mul(&x).add(&c.mul(&y));
        x = nx;
        y = ny;
    }
    out
}

/// 运行全部精确符号审计。
#[must_use]
pub fn run_symbolic_audit(sir_probe_pred: &[Vec<f64>], sir_steps: usize) -> SymbolicReport {
    let total_traj = TRAIN_TRAJ + VAL_TRAJ + TEST_TRAJ;

    // SIR 是有理非线性映射，精确分母每一步平方增长；`Rat` 只在 i128 窗口内约分，
    // 4 个状态（初值 + 3 步）是当前 `Rat<TritInt>` 的精确可约分上限。
    let sir_steps = sir_steps.min(4);
    let mut sir_sum = CountReport::default();
    for k in 0..total_traj {
        for state in exact_sir(k, sir_steps) {
            sir_sum.checks += 1;
            let sum = state[0].add(&state[1]).add(&state[2]);
            if !is_one(&sum) {
                sir_sum.failures += 1;
            }
        }
    }

    let osc_steps = 16usize;
    let mut oscillator_invariant = CountReport::default();
    let mut oscillator_quadratic = CountReport::default();
    for k in 0..total_traj {
        for (step, state) in exact_oscillator(k, osc_steps).into_iter().enumerate() {
            let x = &state[0];
            let y = &state[1];
            oscillator_invariant.checks += 1;
            let q = x.mul(x).add(&y.mul(y));
            if !is_one(&q) {
                oscillator_invariant.failures += 1;
            }
            // 前 8 步用  D²·y² - (D² - N²) = 0  的整数系数二次方程反解 y。
            if step < 8 {
                oscillator_quadratic.checks += 1;
                let n = x.num().to_i64();
                let d = x.den().to_i64();
                match (n, d) {
                    (Some(n), Some(d)) if d != 0 && d.checked_mul(d).is_some() => {
                        let d2 = d * d;
                        let c = -(d2 - n * n);
                        match solve_quadratic(d2, 0, c) {
                            Ok(roots) if roots.iter().any(|r| r == y || r == &y.neg()) => {}
                            _ => oscillator_quadratic.failures += 1,
                        }
                    }
                    _ => oscillator_quadratic.failures += 1,
                }
            }
        }
    }

    // 2×2 线性方程：从旋转后 (3/5,4/5) 反求旋转前 (1,0)：
    // 3x - 4y = 3; 4x + 3y = 4.
    let mut oscillator_linear = CountReport {
        checks: 1,
        ..CountReport::default()
    };
    let linear_ok =
        solve_linear_2x2(3, -4, 3, 4, 3, 4).is_ok_and(|(x, y)| is_one(&x) && y.is_zero());
    if !linear_ok {
        oscillator_linear.failures = 1;
    }

    // 多项式恒等式：Q(R·(t,1)) = t²+1，Q(x,y)=x²+y²。
    let mut polynomial_identity = CountReport::default();
    let c = frac(3, 5);
    let s = frac(4, 5);
    let poly = Poly::<TritInt>::from_i64s(&[1, 0, 1]);
    for t in [-2i64, -1, 0, 1, 2] {
        let tr = rat(t);
        let rx = c.mul(&tr).sub(&s);
        let ry = s.mul(&tr).add(&c);
        let lhs = rx.mul(&rx).add(&ry.mul(&ry));
        let rhs = poly.eval(&tr);
        polynomial_identity.checks += 1;
        if lhs != rhs {
            polynomial_identity.failures += 1;
        }
    }

    let repair = repair_sir_probe(sir_probe_pred);
    SymbolicReport {
        sir_sum,
        oscillator_invariant,
        oscillator_quadratic,
        oscillator_linear,
        polynomial_identity,
        repair,
    }
}

/// 精确有理数修复：把 f64 探针输出量化到 1/1000，再用 `R=1-S-I` 投影回守恒面。
#[must_use]
pub fn repair_sir_probe(pred: &[Vec<f64>]) -> RepairReport {
    let one = rat(1);
    let mut out = RepairReport::default();
    for row in pred {
        if row.len() < 3 {
            continue;
        }
        out.checked += 1;
        let s = quantize_1000(row[0]);
        let i = quantize_1000(row[1]);
        let r = quantize_1000(row[2]);
        let sum = s.add(&i).add(&r);
        if sum == one {
            out.already_exact += 1;
        }
        let r_fix = one.sub(&s).sub(&i);
        let fixed_sum = s.add(&i).add(&r_fix);
        let nonneg = !s.is_negative() && !i.is_negative() && !r_fix.is_negative();
        if fixed_sum == one && nonneg {
            out.repaired_ok += 1;
        }
        let shift = (r_fix.to_f64().unwrap_or(0.0) - r.to_f64().unwrap_or(0.0)).abs();
        out.max_abs_shift = out.max_abs_shift.max(shift);
    }
    out
}

fn quantize_1000(v: f64) -> Rat<TritInt> {
    let n = (v * 1000.0).round() as i64;
    frac(n, 1000)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sir_exact_trajectory_conserves_sum() {
        for k in 0..4 {
            for state in exact_sir(k, 4) {
                let sum = state[0].add(&state[1]).add(&state[2]);
                assert!(is_one(&sum), "sum num!=den");
            }
        }
    }

    #[test]
    fn oscillator_exact_invariants_and_solvers_pass() {
        let report = run_symbolic_audit(&[], 8);
        assert!(report.sir_sum.passed());
        assert!(report.oscillator_invariant.passed());
        assert!(
            report.oscillator_quadratic.passed(),
            "{:?}",
            report.oscillator_quadratic
        );
        assert!(report.oscillator_linear.passed());
        assert!(report.polynomial_identity.passed());
    }

    #[test]
    fn repair_projects_quantized_probe_to_conservation_plane() {
        let pred = vec![vec![0.4, 0.2, 0.5], vec![0.7, 0.4, -0.1]];
        let r = repair_sir_probe(&pred);
        assert_eq!(r.checked, 2);
        assert_eq!(r.already_exact, 1); // 第二行 0.7+0.4-0.1=1，但 R 为负
        assert_eq!(r.repaired_ok, 1);
        assert!(
            (r.max_abs_shift - 0.1).abs() < 1e-9,
            "shift={}",
            r.max_abs_shift
        );
    }
}
