//! Duffing 振子数值轨迹。

use super::{Rng, STEPS};

const DUFFING_DT: f64 = 0.05;
const DUFFING_SUBSTEPS: usize = 4;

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
