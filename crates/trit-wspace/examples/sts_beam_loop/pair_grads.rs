//! 连续松弛结构编辑共享的按配对 margin logistic loss 与梯度（§21 起含 positive 权重）。

const TEMP: f32 = 10.0;
const LOSS_SCALE: f64 = 20.0;

fn par_map<T: Send>(total: usize, f: impl Fn(usize, usize) -> T + Sync) -> Vec<T> {
    let threads = std::thread::available_parallelism()
        .map_or(1, |n| n.get())
        .min(16);
    let chunk = total.div_ceil(threads).max(1);
    std::thread::scope(|scope| {
        let mut handles = Vec::new();
        let mut start = 0;
        while start < total {
            let end = (start + chunk).min(total);
            let fref = &f;
            handles.push(scope.spawn(move || fref(start, end)));
            start = end;
        }
        handles
            .into_iter()
            .map(|h| h.join().expect("pair worker"))
            .collect()
    })
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn pair_grads(
    h: &[f32],
    norms: &[f32],
    signs: &[f32],
    threshold: f64,
    margin_buffer: f64,
    d: usize,
    pos_weight: f64,
) -> (Vec<f32>, f64) {
    let n = signs.len();
    let total_weight: f64 = signs
        .iter()
        .map(|&sign| if sign > 0.0 { pos_weight } else { 1.0 })
        .sum();
    let parts = par_map(n, |k0, k1| {
        let mut gz = vec![0f32; (k1 - k0) * 2 * d];
        let mut loss = 0f64;
        for (k, &sign) in signs.iter().enumerate().take(k1).skip(k0) {
            let (r0, r1) = (2 * k, 2 * k + 1);
            let (na, nb) = (f64::from(norms[r0]), f64::from(norms[r1]));
            let (ha, hb) = (&h[r0 * d..(r0 + 1) * d], &h[r1 * d..(r1 + 1) * d]);
            let dot: f64 = (0..d).map(|j| f64::from(ha[j]) * f64::from(hb[j])).sum();
            let cos = dot / (na * nb);
            let weight = if sign > 0.0 { pos_weight } else { 1.0 };
            let margin = f64::from(sign) * (cos - threshold);
            let u = (margin_buffer - margin) * LOSS_SCALE;
            let sp = if u > 20.0 { u } else { u.exp().ln_1p() };
            loss += weight * sp;
            let sig = if u >= 0.0 {
                1.0 / (1.0 + (-u).exp())
            } else {
                let e = u.exp();
                e / (1.0 + e)
            };
            let gcos = -(LOSS_SCALE / total_weight) * weight * sig * f64::from(sign);
            let row = 2 * (k - k0) * d;
            let (ga, rest) = gz[row..].split_at_mut(d);
            let gb = &mut rest[..d];
            for j in 0..d {
                let a = f64::from(ha[j]);
                let b = f64::from(hb[j]);
                let dha = gcos * (b / (na * nb) - cos * a / (na * na));
                let dhb = gcos * (a / (na * nb) - cos * b / (nb * nb));
                ga[j] = (dha * (1.0 - a * a) / f64::from(TEMP)) as f32;
                gb[j] = (dhb * (1.0 - b * b) / f64::from(TEMP)) as f32;
            }
        }
        (gz, loss)
    });
    let mut gz = Vec::with_capacity(n * 2 * d);
    let mut loss = 0f64;
    for (part, chunk_loss) in parts {
        gz.extend_from_slice(&part);
        loss += chunk_loss;
    }
    (gz, loss / total_weight)
}

#[cfg(test)]
mod tests {
    use super::pair_grads;

    #[test]
    fn positive_weight_scales_weighted_loss_and_gradient() {
        let h = vec![1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 1.0];
        let norms = vec![1.0; 4];
        let signs = vec![1.0, -1.0];
        let (g1, l1) = pair_grads(&h, &norms, &signs, 0.5, 0.05, 2, 1.0);
        let (g3, l3) = pair_grads(&h, &norms, &signs, 0.5, 0.05, 2, 3.0);
        assert!(l3 > l1);
        assert!(g3.iter().zip(&g1).any(|(a, b)| (a - b).abs() > 1e-6));
    }
}
