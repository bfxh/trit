//! 单层块对角低秩结构编辑：把 query 权重按行列切成 G×G 块，只训练对角块的低秩增量，
//! 再按整行 absmean 三值化回写 query 层。

use crate::cli::Args;
use crate::policy::Rng;
use crate::search::Ctx;
use serde_json::{Value, json};
use trit_wspace::{Edit, Net, Patch, Trit};

const TEMP: f32 = 10.0;
const LOSS_SCALE: f64 = 20.0;
const INIT_U: f32 = 0.05;
const INIT_V: f32 = 0.5;
const BETA1: f32 = 0.9;
const BETA2: f32 = 0.999;
const EPS: f32 = 1e-8;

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
            .map(|h| h.join().expect("block worker"))
            .collect()
    })
}

fn normal(rng: &mut Rng) -> f32 {
    let u1 = ((rng.next() >> 11) as f64 + 0.5) / 9_007_199_254_740_992.0;
    let u2 = ((rng.next() >> 11) as f64 + 0.5) / 9_007_199_254_740_992.0;
    ((-2.0 * u1.ln()).sqrt() * (std::f64::consts::TAU * u2).cos()) as f32
}

fn base_matrix(net: &Net, d: usize) -> Vec<i8> {
    let layer = &net.layers()[0];
    let mut out = Vec::with_capacity(d * d);
    for row in 0..d {
        for col in 0..d {
            out.push(layer.trit(row, col).expect("trit").to_i8());
        }
    }
    out
}

fn pre_base(ctx: &Ctx, w: &[i8], d: usize) -> Vec<f32> {
    let ns = ctx.tr_pairs.len() * 2;
    let parts = par_map(ns, |s0, s1| {
        let mut out = vec![0f32; (s1 - s0) * d];
        for s in s0..s1 {
            let pair = ctx.tr_pairs[s / 2];
            let sent = if s % 2 == 0 { pair.0 } else { pair.1 };
            let x = &ctx.xi[sent];
            for row in 0..d {
                let wr = &w[row * d..(row + 1) * d];
                let mut acc = i32::from(ctx.bias[row]);
                for col in 0..d {
                    acc += i32::from(x[col]) * i32::from(wr[col]);
                }
                out[(s - s0) * d + row] = acc as f32;
            }
        }
        out
    });
    let mut out = Vec::with_capacity(ns * d);
    for part in parts {
        out.extend_from_slice(&part);
    }
    out
}

#[allow(clippy::too_many_arguments)]
fn forward(
    u: &[f32],
    v: &[f32],
    pre: &[f32],
    xi: &[Vec<i8>],
    sents: &[usize],
    d: usize,
    blocks: usize,
    r: usize,
) -> (Vec<f32>, Vec<f32>, Vec<f32>) {
    let b = d / blocks;
    let ns = sents.len();
    let parts = par_map(ns, |s0, s1| {
        let mut q = vec![0f32; (s1 - s0) * blocks * r];
        let mut h = vec![0f32; (s1 - s0) * d];
        let mut norms = vec![0f32; s1 - s0];
        for s in s0..s1 {
            let x = &xi[sents[s]];
            let qs = &mut q[(s - s0) * blocks * r..(s - s0 + 1) * blocks * r];
            for g in 0..blocks {
                let qg = &mut qs[g * r..(g + 1) * r];
                for j in 0..b {
                    let xv = x[g * b + j];
                    if xv != 0 {
                        let xf = f32::from(xv);
                        let vr = &v[(g * b + j) * r..(g * b + j + 1) * r];
                        for k in 0..r {
                            qg[k] += xf * vr[k];
                        }
                    }
                }
            }
            let hs = &mut h[(s - s0) * d..(s - s0 + 1) * d];
            let mut norm2 = 0f32;
            for g in 0..blocks {
                let qg = &qs[g * r..(g + 1) * r];
                for i in 0..b {
                    let row = g * b + i;
                    let mut z = pre[s * d + row];
                    let ur = &u[row * r..(row + 1) * r];
                    for k in 0..r {
                        z += ur[k] * qg[k];
                    }
                    let hv = (z / TEMP).tanh();
                    hs[row] = hv;
                    norm2 += hv * hv;
                }
            }
            norms[s - s0] = norm2.sqrt().max(1e-6);
        }
        (q, h, norms)
    });
    let mut q = Vec::with_capacity(ns * blocks * r);
    let mut h = Vec::with_capacity(ns * d);
    let mut norms = Vec::with_capacity(ns);
    for (cq, ch, cn) in parts {
        q.extend_from_slice(&cq);
        h.extend_from_slice(&ch);
        norms.extend_from_slice(&cn);
    }
    (q, h, norms)
}

#[allow(clippy::too_many_arguments)]
fn pair_grads(
    h: &[f32],
    norms: &[f32],
    signs: &[f32],
    threshold: f64,
    margin_buffer: f64,
    d: usize,
) -> (Vec<f32>, f64) {
    let n = signs.len();
    let parts = par_map(n, |k0, k1| {
        let mut gz = vec![0f32; (k1 - k0) * 2 * d];
        let mut loss = 0f64;
        for (k, &sign) in signs.iter().enumerate().take(k1).skip(k0) {
            let (r0, r1) = (2 * k, 2 * k + 1);
            let (na, nb) = (f64::from(norms[r0]), f64::from(norms[r1]));
            let (ha, hb) = (&h[r0 * d..(r0 + 1) * d], &h[r1 * d..(r1 + 1) * d]);
            let dot: f64 = (0..d).map(|j| f64::from(ha[j]) * f64::from(hb[j])).sum();
            let cos = dot / (na * nb);
            let margin = f64::from(sign) * (cos - threshold);
            let u = (margin_buffer - margin) * LOSS_SCALE;
            let sp = if u > 20.0 { u } else { u.exp().ln_1p() };
            loss += sp;
            let sig = if u >= 0.0 {
                1.0 / (1.0 + (-u).exp())
            } else {
                let e = u.exp();
                e / (1.0 + e)
            };
            let gcos = -(LOSS_SCALE / n as f64) * sig * f64::from(sign);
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
    (gz, loss / n as f64)
}

#[allow(clippy::too_many_arguments)]
fn backward(
    u: &[f32],
    q: &[f32],
    gz: &[f32],
    xi: &[Vec<i8>],
    sents: &[usize],
    d: usize,
    blocks: usize,
    r: usize,
) -> (Vec<f32>, Vec<f32>) {
    let b = d / blocks;
    let ns = sents.len();
    let parts = par_map(ns, |s0, s1| {
        let mut gu = vec![0f32; d * r];
        let mut gv = vec![0f32; d * r];
        let mut gq = vec![0f32; r];
        for s in s0..s1 {
            let gzs = &gz[s * d..(s + 1) * d];
            let qs = &q[s * blocks * r..(s + 1) * blocks * r];
            for g in 0..blocks {
                let qg = &qs[g * r..(g + 1) * r];
                for i in 0..b {
                    let row = g * b + i;
                    let grad = gzs[row];
                    if grad != 0.0 {
                        let gur = &mut gu[row * r..(row + 1) * r];
                        for k in 0..r {
                            gur[k] += grad * qg[k];
                        }
                    }
                }
                gq.fill(0.0);
                for i in 0..b {
                    let row = g * b + i;
                    let grad = gzs[row];
                    if grad != 0.0 {
                        let ur = &u[row * r..(row + 1) * r];
                        for k in 0..r {
                            gq[k] += grad * ur[k];
                        }
                    }
                }
                let x = &xi[sents[s]];
                for j in 0..b {
                    let col = g * b + j;
                    let xv = x[col];
                    if xv != 0 {
                        let xf = f32::from(xv);
                        let gvr = &mut gv[col * r..(col + 1) * r];
                        for k in 0..r {
                            gvr[k] += xf * gq[k];
                        }
                    }
                }
            }
        }
        (gu, gv)
    });
    let mut gu = vec![0f32; d * r];
    let mut gv = vec![0f32; d * r];
    for (pu, pv) in parts {
        for (dst, src) in gu.iter_mut().zip(&pu) {
            *dst += *src;
        }
        for (dst, src) in gv.iter_mut().zip(&pv) {
            *dst += *src;
        }
    }
    (gu, gv)
}

#[allow(clippy::too_many_arguments)]
fn adamw(
    param: &mut [f32],
    grad: &[f32],
    m: &mut [f32],
    v: &mut [f32],
    lr: f32,
    wd: f32,
    bc1: f32,
    bc2: f32,
) {
    let decay = 1.0 - lr * wd;
    for i in 0..param.len() {
        let g = grad[i];
        let mi = BETA1 * m[i] + (1.0 - BETA1) * g;
        let vi = BETA2 * v[i] + (1.0 - BETA2) * g * g;
        m[i] = mi;
        v[i] = vi;
        let step = lr * (mi / bc1) / ((vi / bc2).sqrt() + EPS);
        param[i] = param[i] * decay - step;
    }
}

fn quantize(
    base_net: &Net,
    u: &[f32],
    v: &[f32],
    d: usize,
    blocks: usize,
    r: usize,
) -> (Net, usize, Vec<usize>) {
    let b = d / blocks;
    let layer = &base_net.layers()[0];
    let mut edits = Vec::new();
    let mut per_block = vec![0usize; blocks];
    let mut eff = vec![0f32; d];
    for row in 0..d {
        let g = row / b;
        for (col, slot) in eff.iter_mut().enumerate() {
            *slot = f32::from(layer.trit(row, col).expect("trit").to_i8());
        }
        let ur = &u[row * r..(row + 1) * r];
        for col in (g * b)..(g * b + b) {
            let vr = &v[col * r..(col + 1) * r];
            let mut delta = 0f32;
            for k in 0..r {
                delta += ur[k] * vr[k];
            }
            eff[col] += delta;
        }
        let absmean = eff.iter().map(|x| x.abs()).sum::<f32>() / d as f32;
        let scale = absmean.max(f32::MIN_POSITIVE);
        for (col, &value) in eff.iter().enumerate() {
            let raw = value / scale + if value >= 0.0 { 0.5 } else { -0.5 };
            let new = raw.clamp(-1.0, 1.0) as i8;
            let old = layer.trit(row, col).expect("trit").to_i8();
            if new != old {
                edits.push(Edit::SetTrit {
                    layer: 0,
                    row,
                    col,
                    to: Trit::from_i8(new).expect("trit"),
                });
                per_block[g] += 1;
            }
        }
    }
    let changed = edits.len();
    let mut net = base_net.clone();
    Patch::new(edits).apply(&mut net).expect("block apply");
    (net, changed, per_block)
}

pub(crate) fn train(base_net: &Net, args: &Args, ctx: &Ctx) -> (Net, Value) {
    let d = ctx.cols;
    let block_args = &args.gen_opts.structural.block;
    let (blocks, r) = (block_args.blocks, block_args.rank);
    let b = d / blocks;
    assert_eq!(ctx.rows, d);
    assert_eq!(d % blocks, 0, "block-count 必须整除层维度");
    let n = ctx.tr_pairs.len();
    assert!(n > 0);
    let w = base_matrix(base_net, d);
    let pre = pre_base(ctx, &w, d);
    let sents: Vec<usize> = ctx.tr_pairs.iter().flat_map(|&(a, b, _)| [a, b]).collect();
    let signs: Vec<f32> = ctx
        .train_want
        .iter()
        .map(|&b| if b { 1.0 } else { -1.0 })
        .collect();
    let mut rng = Rng::new(args.seed ^ 0x626c_6f63_6b21);
    let mut u: Vec<f32> = (0..d * r).map(|_| normal(&mut rng) * INIT_U).collect();
    let mut v: Vec<f32> = (0..d * r).map(|_| normal(&mut rng) * INIT_V).collect();
    let (mut mu, mut vu) = (vec![0f32; d * r], vec![0f32; d * r]);
    let (mut mv, mut vv) = (vec![0f32; d * r], vec![0f32; d * r]);
    let steps = block_args.steps;
    let lr = block_args.lr as f32;
    let wd = block_args.weight_decay as f32;
    let (threshold, margin_buffer) = (ctx.threshold, f64::from(args.gen_opts.margin_buffer));
    let mut initial_loss = 0f64;
    for step in 0..=steps {
        let (q, h, norms) = forward(&u, &v, &pre, &ctx.xi, &sents, d, blocks, r);
        let (gz, loss) = pair_grads(&h, &norms, &signs, threshold, margin_buffer, d);
        if step == 0 {
            initial_loss = loss;
        }
        if step == steps {
            let (net, changed, per_block) = quantize(base_net, &u, &v, d, blocks, r);
            let summary = json!({
                "phase": "block",
                "blocks": blocks,
                "block_size": b,
                "rank": r,
                "effective_rank": blocks * r,
                "params": blocks * b * r * 2,
                "training_steps": steps,
                "lr": block_args.lr,
                "weight_decay": block_args.weight_decay,
                "margin_buffer": args.gen_opts.margin_buffer,
                "temperature": TEMP,
                "loss_scale": LOSS_SCALE,
                "init_u": INIT_U,
                "init_v": INIT_V,
                "initial_loss": initial_loss,
                "final_loss": loss,
                "train_pairs": n,
                "changed_trits": changed,
                "changed_trits_per_block": per_block,
            });
            return (net, summary);
        }
        let (gu, gv) = backward(&u, &q, &gz, &ctx.xi, &sents, d, blocks, r);
        let t = step as i32 + 1;
        let (bc1, bc2) = (1.0 - BETA1.powi(t), 1.0 - BETA2.powi(t));
        adamw(&mut u, &gu, &mut mu, &mut vu, lr, wd, bc1, bc2);
        adamw(&mut v, &gv, &mut mv, &mut vv, lr, wd, bc1, bc2);
    }
    unreachable!()
}

#[cfg(test)]
mod tests {
    use super::quantize;
    use trit_wspace::{Layer, Net};

    #[test]
    fn quantize_reproduces_base_when_delta_is_zero() {
        let layer = Layer::with_scales(
            4,
            4,
            &[1, 0, -1, 1, 0, 1, 1, -1, -1, 0, 1, 0, 1, -1, 0, 1],
            &[0, 0, 0, 0],
            vec![1.0; 4],
        )
        .expect("layer");
        let net = Net::new(vec![layer]).expect("net");
        let (out, changed, per_block) = quantize(&net, &[0.0; 4], &[0.0; 4], 4, 2, 1);
        assert_eq!(changed, 0);
        assert_eq!(per_block, vec![0, 0]);
        assert_eq!(out.state_hash(), net.state_hash());
    }
}
