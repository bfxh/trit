//! 数值轨迹发生器：SIR、有理旋转振子、Lorenz-63 RK4（crate 内部实现）。

use crate::sim::{STEPS, oscillator_param, sir_initial};

const SIR_BETA: f64 = 0.35;
const SIR_GAMMA: f64 = 0.08;
const ROT_C: f64 = 0.6;
const ROT_S: f64 = 0.8;
const LORENZ_DT: f64 = 0.01;
const LORENZ_SUBSTEPS: usize = 8;
const DUFFING_DT: f64 = 0.05;
const DUFFING_SUBSTEPS: usize = 4;

pub(crate) fn simulate_sir(k: usize) -> Vec<Vec<f64>> {
    let (sn, inn, rn) = sir_initial(k);
    simulate_sir_from(sn, inn, rn)
}

pub(crate) fn simulate_sir_from(sn: i64, inn: i64, rn: i64) -> Vec<Vec<f64>> {
    let mut s = sn as f64 / 1000.0;
    let mut i = inn as f64 / 1000.0;
    let mut r = rn as f64 / 1000.0;
    let mut out = Vec::with_capacity(STEPS);
    for step in 0..STEPS {
        out.push(vec![s, i, r]);
        if step + 1 == STEPS {
            break;
        }
        let inf = SIR_BETA * s * i;
        let rec = SIR_GAMMA * i;
        let ns = s - inf;
        let ni = i + inf - rec;
        let nr = r + rec;
        s = ns;
        i = ni;
        r = nr;
    }
    out
}

pub(crate) fn simulate_oscillator(k: usize) -> Vec<Vec<f64>> {
    let (p, q) = oscillator_param(k);
    simulate_oscillator_from(p, q)
}

pub(crate) fn simulate_oscillator_from(p: i64, q: i64) -> Vec<Vec<f64>> {
    let t = p as f64 / q as f64;
    let den = 1.0 + t * t;
    let mut x = (1.0 - t * t) / den;
    let mut y = 2.0 * t / den;
    let mut out = Vec::with_capacity(STEPS);
    for step in 0..STEPS {
        out.push(vec![x, y]);
        if step + 1 == STEPS {
            break;
        }
        let nx = ROT_C * x - ROT_S * y;
        let ny = ROT_S * x + ROT_C * y;
        x = nx;
        y = ny;
    }
    out
}

pub(crate) fn simulate_lorenz(k: usize) -> Vec<Vec<f64>> {
    let mut rng =
        Rng::new(0x9E37_79B9_7F4A_7C15 ^ (k as u64 + 1).wrapping_mul(0xBF58_476D_1CE4_E5B9));
    let state = [
        -8.0 + 16.0 * rng.unit(),
        -8.0 + 16.0 * rng.unit(),
        8.0 + 24.0 * rng.unit(),
    ];
    simulate_lorenz_from(state)
}

pub(crate) fn simulate_lorenz_from(mut state: [f64; 3]) -> Vec<Vec<f64>> {
    let mut out = Vec::with_capacity(STEPS);
    for step in 0..STEPS {
        out.push(state.to_vec());
        if step + 1 == STEPS {
            break;
        }
        for _ in 0..LORENZ_SUBSTEPS {
            state = rk4_step(state);
        }
    }
    out
}

pub(crate) fn simulate_duffing(k: usize) -> Vec<Vec<f64>> {
    let mut rng =
        Rng::new(0x243F_6A88_85A3_08D3 ^ (k as u64 + 1).wrapping_mul(0x94D0_49BB_1331_11EB));
    let state = [-1.5 + 3.0 * rng.unit(), -1.5 + 3.0 * rng.unit()];
    simulate_duffing_from(state)
}

pub(crate) fn simulate_duffing_from(mut state: [f64; 2]) -> Vec<Vec<f64>> {
    let mut out = Vec::with_capacity(STEPS);
    for step in 0..STEPS {
        out.push(state.to_vec());
        if step + 1 == STEPS {
            break;
        }
        for _ in 0..DUFFING_SUBSTEPS {
            state = rk4_step_duffing(state);
        }
    }
    out
}

fn duffing_deriv(s: [f64; 2]) -> [f64; 2] {
    [s[1], -0.2 * s[1] - s[0] - s[0] * s[0] * s[0]]
}

fn rk4_step_duffing(s: [f64; 2]) -> [f64; 2] {
    let k1 = duffing_deriv(s);
    let s2 = add_scaled2(s, k1, DUFFING_DT / 2.0);
    let k2 = duffing_deriv(s2);
    let s3 = add_scaled2(s, k2, DUFFING_DT / 2.0);
    let k3 = duffing_deriv(s3);
    let s4 = add_scaled2(s, k3, DUFFING_DT);
    let k4 = duffing_deriv(s4);
    let mut out = [0.0; 2];
    for d in 0..2 {
        out[d] = s[d] + DUFFING_DT / 6.0 * (k1[d] + 2.0 * k2[d] + 2.0 * k3[d] + k4[d]);
    }
    out
}

fn add_scaled2(s: [f64; 2], k: [f64; 2], h: f64) -> [f64; 2] {
    [s[0] + h * k[0], s[1] + h * k[1]]
}

fn lorenz_deriv(s: [f64; 3]) -> [f64; 3] {
    [
        10.0 * (s[1] - s[0]),
        s[0] * (28.0 - s[2]) - s[1],
        s[0] * s[1] - (8.0 / 3.0) * s[2],
    ]
}

fn rk4_step(s: [f64; 3]) -> [f64; 3] {
    let k1 = lorenz_deriv(s);
    let s2 = add_scaled(s, k1, LORENZ_DT / 2.0);
    let k2 = lorenz_deriv(s2);
    let s3 = add_scaled(s, k2, LORENZ_DT / 2.0);
    let k3 = lorenz_deriv(s3);
    let s4 = add_scaled(s, k3, LORENZ_DT);
    let k4 = lorenz_deriv(s4);
    let mut out = [0.0; 3];
    for d in 0..3 {
        out[d] = s[d] + LORENZ_DT / 6.0 * (k1[d] + 2.0 * k2[d] + 2.0 * k3[d] + k4[d]);
    }
    out
}

fn add_scaled(s: [f64; 3], k: [f64; 3], h: f64) -> [f64; 3] {
    [s[0] + h * k[0], s[1] + h * k[1], s[2] + h * k[2]]
}

struct Rng(u64);

impl Rng {
    fn new(seed: u64) -> Self {
        Self(seed)
    }

    fn next_u64(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }

    fn unit(&mut self) -> f64 {
        ((self.next_u64() >> 11) as f64) / ((1u64 << 53) as f64)
    }
}
