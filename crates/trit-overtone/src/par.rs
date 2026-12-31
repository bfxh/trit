//! Parallel fused CPU kernels for the Overtone DiT.
//!
//! Everything here operates on contiguous NCHW / token-row f32 tensors and
//! parallelises over rows / channels with rayon. The heavy GEMMs stay in Candle
//! (which already routes them through gemm + rayon); what was slow before was
//! Candle's single-threaded elementwise work (SiLU, GroupNorm, LayerNorm,
//! softmax, RMSNorm, RoPE, permutations).

use candle_core::{Device, Result, Storage, Tensor};
use rayon::prelude::*;

fn with_f32<R>(
    t: &Tensor,
    f: impl FnOnce(&[f32], &[usize]) -> Result<R>,
) -> Result<R> {
    let c = t.contiguous()?;
    let (guard, layout) = c.storage_and_layout();
    let cpu = match &*guard {
        Storage::Cpu(cpu) => cpu,
        _ => return Err(candle_core::Error::Msg("par kernels require CPU storage".into())),
    };
    let data = cpu.as_slice::<f32>()?;
    let dims = layout.dims();
    let start = layout.start_offset();
    let n = layout.shape().elem_count();
    f(&data[start..start + n], dims)
}

fn vec_f32(t: &Tensor) -> Result<Vec<f32>> {
    let c = t.contiguous()?;
    c.flatten_all()?.to_vec1::<f32>()
}

fn tensor_from(v: Vec<f32>, dims: &[usize]) -> Result<Tensor> {
    Tensor::from_vec(v, dims.to_vec(), &Device::Cpu)
}

#[inline(always)]
pub fn fast_exp(x: f32) -> f32 {
    // Range reduction with the magic-number rounding trick, degree-6 minimax-ish
    // Taylor polynomial on |r| <= ln(2)/2. Max relative error < 2e-7.
    let x = x.clamp(-87.0, 88.0);
    const LOG2E: f32 = std::f32::consts::LOG2_E;
    const LN2: f32 = std::f32::consts::LN_2;
    const MAGIC: f32 = 12582912.0; // 3 * 2^22, forces round-to-nearest
    let z = x * LOG2E;
    let n = (z + MAGIC) - MAGIC;
    let r = x - n * LN2;
    let p = 1.0
        + r * (1.0
            + r * (0.5
                + r * (1.0 / 6.0
                    + r * (1.0 / 24.0 + r * (1.0 / 120.0 + r * (1.0 / 720.0))))));
    let ni = (n as i32 + 127).clamp(1, 254) as u32;
    let pow2n = f32::from_bits(ni << 23);
    p * pow2n
}

#[inline(always)]
pub fn fast_sigmoid(x: f32) -> f32 {
    if x >= 0.0 {
        1.0 / (1.0 + fast_exp(-x))
    } else {
        let e = fast_exp(x);
        e / (1.0 + e)
    }
}

#[inline(always)]
pub fn silu1(x: f32) -> f32 {
    x * fast_sigmoid(x)
}

/// Parallel SiLU over an arbitrarily shaped contiguous tensor.
pub fn silu(x: &Tensor) -> Result<Tensor> {
    let out = with_f32(x, |data, _dims| {
        let mut out = vec![0f32; data.len()];
        out.par_chunks_mut(4096)
            .zip(data.par_chunks(4096))
            .for_each(|(o, d)| {
                for (oi, &di) in o.iter_mut().zip(d.iter()) {
                    *oi = silu1(di);
                }
            });
        Ok(out)
    })?;
    let dims = x.dims();
    tensor_from(out, dims)
}

/// GroupNorm + per-channel affine + optional FiLM modulation + optional SiLU,
/// all fused in one parallel pass over (batch, channel) planes.
///
/// `modulate` is `(shift, scale)` with `y = y * (scale + 1) + shift` applied
/// after the GroupNorm affine, matching the PyTorch reference.
pub fn group_norm(
    x: &Tensor,
    weight: &Tensor,
    bias: &Tensor,
    groups: usize,
    eps: f64,
    modulate: Option<(&[f32], &[f32])>,
    apply_silu: bool,
) -> Result<Tensor> {
    let wv = vec_f32(weight)?;
    let bv = vec_f32(bias)?;
    let out = with_f32(x, |data, dims| {
        if dims.len() != 4 {
            return Err(candle_core::Error::Msg("group_norm expects 4D NCHW".into()));
        }
        let (b, c, h, w) = (dims[0], dims[1], dims[2], dims[3]);
        let hw = h * w;
        let cpg = c / groups;
        if cpg * groups != c {
            return Err(candle_core::Error::Msg("channels not divisible by groups".into()));
        }
        let group_elems = cpg * hw;
        let mut stats = vec![(0f32, 0f32); b * groups];
        stats.par_iter_mut().enumerate().for_each(|(bg, st)| {
            let bb = bg / groups;
            let gg = bg % groups;
            let off = (bb * c + gg * cpg) * hw;
            let sl = &data[off..off + group_elems];
            let sum: f64 = sl.iter().map(|&v| v as f64).sum();
            let mean = (sum / group_elems as f64) as f32;
            let mut var = 0f64;
            for &v in sl {
                let d = (v as f64) - (mean as f64);
                var += d * d;
            }
            *st = (mean, (var / group_elems as f64) as f32);
        });
        let mut out = vec![0f32; data.len()];
        out.par_chunks_mut(hw)
            .enumerate()
            .for_each(|(bch, orow)| {
                let bb = bch / c;
                let ch = bch % c;
                let gg = ch / cpg;
                let (mean, var) = stats[bb * groups + gg];
                let inv = 1.0 / ((var as f64) + eps).sqrt() as f32;
                let ww = wv[ch];
                let bbias = bv[ch];
                let (mscale, mshift) = match modulate {
                    Some((shift, scale)) => (scale[ch] + 1.0, shift[ch]),
                    None => (1.0, 0.0),
                };
                let src = &data[bch * hw..(bch + 1) * hw];
                if apply_silu {
                    for i in 0..hw {
                        let v = ((src[i] - mean) * inv * ww + bbias) * mscale + mshift;
                        orow[i] = silu1(v);
                    }
                } else {
                    for i in 0..hw {
                        orow[i] = ((src[i] - mean) * inv * ww + bbias) * mscale + mshift;
                    }
                }
            });
        Ok(out)
    })?;
    let dims = x.dims();
    tensor_from(out, dims)
}

/// Fused LayerNorm (no affine) + AdaLN modulation:
/// `y = ((x - mean) / sqrt(var + eps)) * (scale + 1) + shift`.
///
/// Input is [b, k, t, d]. With `permute_freq = false` the output is flattened
/// as [b*k, t, d] (time attention / MLP layout). With `permute_freq = true` it
/// is transposed to [b*t, k, d] (frequency attention layout).
pub fn ln_modulate(
    x: &Tensor,
    shift: &[f32],
    scale: &[f32],
    eps: f64,
    permute_freq: bool,
) -> Result<Tensor> {
    let out = with_f32(x, |data, dims| {
        if dims.len() != 4 {
            return Err(candle_core::Error::Msg("ln_modulate expects 4D B,K,T,D".into()));
        }
        let (b, k, t, d) = (dims[0], dims[1], dims[2], dims[3]);
        let rows = b * k * t;
        let mut out = vec![0f32; rows * d];
        out.par_chunks_mut(d).enumerate().for_each(|(r, orow)| {
            // `r` is the destination row index. For the frequency layout the
            // destination is [b*t, k, d]; recover the matching source row in
            // the original [b, k, t, d] layout.
            let src_row = if permute_freq {
                let bb = r / (t * k);
                let rem = r % (t * k);
                let tt = rem / k;
                let kk = rem % k;
                (bb * k + kk) * t + tt
            } else {
                r
            };
            let src = &data[src_row * d..(src_row + 1) * d];
            let sum: f64 = src.iter().map(|&v| v as f64).sum();
            let mean = (sum / d as f64) as f32;
            let mut var = 0f64;
            for &v in src {
                let dd = (v as f64) - (mean as f64);
                var += dd * dd;
            }
            let inv = 1.0 / (((var / d as f64) + eps).sqrt()) as f32;
            for j in 0..d {
                orow[j] = (src[j] - mean) * inv * (scale[j] + 1.0) + shift[j];
            }
        });
        Ok(out)
    })?;
    let dims = x.dims();
    let (b, k, t, d) = (dims[0], dims[1], dims[2], dims[3]);
    if permute_freq {
        tensor_from(out, &[b * t, k, d])
    } else {
        tensor_from(out, &[b * k, t, d])
    }
}

/// Fused QKV split + RMSNorm on Q/K + optional RoPE + single-pass scaled
/// dot-product attention (online softmax, no N x N score tensor).
///
/// `qkv` is the raw output of the fused QKV linear, shape [B, N, 3*d].
/// `rope` is `(cos, sin)` flattened to [N, head_dim/2].
/// Output shape is [B, N, d] with heads concatenated in order.
pub fn qkv_attention(
    qkv: &Tensor,
    q_norm_w: &[f32],
    k_norm_w: &[f32],
    heads: usize,
    rope: Option<(&[f32], &[f32])>,
    scale: f32,
) -> Result<Tensor> {
    let out = with_f32(qkv, |data, dims| {
        if dims.len() != 3 {
            return Err(candle_core::Error::Msg("qkv_attention expects [B,N,3*d]".into()));
        }
        let (nb, n, d3) = (dims[0], dims[1], dims[2]);
        if d3 % (3 * heads) != 0 {
            return Err(candle_core::Error::Msg("qkv last dim mismatch".into()));
        }
        let d = d3 / 3;
        let head_dim = d / heads;
        let half = head_dim / 2;
        if q_norm_w.len() != head_dim || k_norm_w.len() != head_dim {
            return Err(candle_core::Error::Msg("q_norm/k_norm weight length mismatch".into()));
        }
        let mut out = vec![0f32; nb * n * d];
        out.par_chunks_mut(n * d).enumerate().for_each(|(bb, obuf)| {
            let mut q = vec![0f32; n * head_dim];
            let mut k = vec![0f32; n * head_dim];
            let mut v = vec![0f32; n * head_dim];
            let mut scores = vec![0f32; n];
            let mut orow = vec![0f32; head_dim];
            let eps = 1e-6f32;
            for h in 0..heads {
                let hoff = h * head_dim;
                for i in 0..n {
                    let row_base = (bb * n + i) * 3 * d;
                    let qsrc = &data[row_base + hoff..row_base + hoff + head_dim];
                    let ksrc = &data[row_base + d + hoff..row_base + d + hoff + head_dim];
                    let vsrc = &data[row_base + 2 * d + hoff..row_base + 2 * d + hoff + head_dim];
                    // RMSNorm on q and k (weight is [head_dim], shared across heads).
                    let mut qss = 0f32;
                    let mut kss = 0f32;
                    for j in 0..head_dim {
                        qss += qsrc[j] * qsrc[j];
                        kss += ksrc[j] * ksrc[j];
                    }
                    let qinv = 1.0 / (qss / head_dim as f32 + eps).sqrt();
                    let kinv = 1.0 / (kss / head_dim as f32 + eps).sqrt();
                    let qrow = &mut q[i * head_dim..(i + 1) * head_dim];
                    let krow = &mut k[i * head_dim..(i + 1) * head_dim];
                    for j in 0..head_dim {
                        qrow[j] = qsrc[j] * qinv * q_norm_w[j];
                        krow[j] = ksrc[j] * kinv * k_norm_w[j];
                    }
                    if let Some((cos, sin)) = rope {
                        let cs = &cos[i * half..(i + 1) * half];
                        let sn = &sin[i * half..(i + 1) * half];
                        for j in 0..half {
                            let q1 = qrow[j];
                            let q2 = qrow[j + half];
                            qrow[j] = q1 * cs[j] - q2 * sn[j];
                            qrow[j + half] = q1 * sn[j] + q2 * cs[j];
                            let k1 = krow[j];
                            let k2 = krow[j + half];
                            krow[j] = k1 * cs[j] - k2 * sn[j];
                            krow[j + half] = k1 * sn[j] + k2 * cs[j];
                        }
                    }
                    v[i * head_dim..(i + 1) * head_dim].copy_from_slice(vsrc);
                }
                // Attention rows.
                for i in 0..n {
                    let qrow = &q[i * head_dim..(i + 1) * head_dim];
                    let mut maxv = f32::NEG_INFINITY;
                    for j in 0..n {
                        let krow = &k[j * head_dim..(j + 1) * head_dim];
                        let mut dot = 0f32;
                        for dd in 0..head_dim {
                            dot += qrow[dd] * krow[dd];
                        }
                        let sc = dot * scale;
                        scores[j] = sc;
                        if sc > maxv {
                            maxv = sc;
                        }
                    }
                    let mut sum = 0f32;
                    for j in 0..n {
                        let e = fast_exp(scores[j] - maxv);
                        scores[j] = e;
                        sum += e;
                    }
                    let inv = 1.0 / sum;
                    for x in orow.iter_mut() {
                        *x = 0.0;
                    }
                    for j in 0..n {
                        let p = scores[j] * inv;
                        let vrow = &v[j * head_dim..(j + 1) * head_dim];
                        for dd in 0..head_dim {
                            orow[dd] += p * vrow[dd];
                        }
                    }
                    let dst = &mut obuf[i * d + hoff..i * d + hoff + head_dim];
                    dst.copy_from_slice(&orow);
                }
            }
        });
        Ok(out)
    })?;
    let dims = qkv.dims();
    let d = dims[2] / 3;
    tensor_from(out, &[dims[0], dims[1], d])
}

/// Fused SwiGLU: `silu(first_half) * second_half` for a [..., 2*ffn] tensor.
pub fn swiglu(ab: &Tensor) -> Result<Tensor> {
    let out = with_f32(ab, |data, dims| {
        let last = *dims.last().unwrap();
        if last % 2 != 0 {
            return Err(candle_core::Error::Msg("swiglu expects even last dim".into()));
        }
        let ffn = last / 2;
        let rows = data.len() / last;
        let mut out = vec![0f32; rows * ffn];
        out.par_chunks_mut(ffn).enumerate().for_each(|(r, orow)| {
            let row = &data[r * last..(r + 1) * last];
            for j in 0..ffn {
                orow[j] = silu1(row[j]) * row[j + ffn];
            }
        });
        Ok(out)
    })?;
    let dims = ab.dims();
    let mut out_dims = dims.to_vec();
    *out_dims.last_mut().unwrap() /= 2;
    tensor_from(out, &out_dims)
}

/// Residual with per-channel gate: `out = x + gate[d] * delta`, same layout.
pub fn residual_gate(x: &Tensor, delta: &Tensor, gate: &[f32]) -> Result<Tensor> {
    let dims = x.dims().to_vec();
    let d = *dims.last().unwrap();
    let out = with_f32(x, |xd, _| {
        let dv = vec_f32(delta)?;
        if dv.len() != xd.len() {
            return Err(candle_core::Error::Msg("residual_gate size mismatch".into()));
        }
        let rows = xd.len() / d;
        let mut out = vec![0f32; xd.len()];
        out.par_chunks_mut(d)
            .zip(xd.par_chunks(d))
            .zip(dv.par_chunks(d))
            .for_each(|((orow, xrow), drow)| {
                for j in 0..d {
                    orow[j] = xrow[j] + gate[j] * drow[j];
                }
            });
        let _ = rows;
        Ok(out)
    })?;
    tensor_from(out, &dims)
}

/// Residual for frequency attention: `x` is [b,k,t,d], `delta` is [b*t,k,d];
/// output is [b,k,t,d] with `x[b,k,t] + gate * delta[b,t,k]`.
pub fn residual_gate_freq(
    x: &Tensor,
    delta: &Tensor,
    gate: &[f32],
    b: usize,
    k: usize,
    t: usize,
    d: usize,
) -> Result<Tensor> {
    let out = with_f32(x, |xd, dims| {
        if dims != [b, k, t, d] {
            return Err(candle_core::Error::Msg("residual_gate_freq shape mismatch".into()));
        }
        let dv = vec_f32(delta)?;
        if dv.len() != b * t * k * d {
            return Err(candle_core::Error::Msg("residual_gate_freq delta mismatch".into()));
        }
        let mut out = vec![0f32; xd.len()];
        out.par_chunks_mut(d).enumerate().for_each(|(r, orow)| {
            let bb = r / (k * t);
            let rem = r % (k * t);
            let kk = rem / t;
            let tt = rem % t;
            let src_row = (bb * t + tt) * k + kk;
            let xrow = &xd[r * d..(r + 1) * d];
            let drow = &dv[src_row * d..(src_row + 1) * d];
            for j in 0..d {
                orow[j] = xrow[j] + gate[j] * drow[j];
            }
        });
        Ok(out)
    })?;
    tensor_from(out, x.dims())
}

/// Nearest-neighbour upsample along the height axis only (keeps width).
pub fn upsample_rows(x: &Tensor, target_h: usize) -> Result<Tensor> {
    let dims = x.dims().to_vec();
    let (b, c, h, w) = (dims[0], dims[1], dims[2], dims[3]);
    if target_h % h != 0 {
        return Err(candle_core::Error::Msg(format!(
            "upsample_rows requires integer factor: {h} -> {target_h}"
        )));
    }
    let scale = target_h / h;
    let out = with_f32(x, |data, _| {
        let mut out = vec![0f32; b * c * target_h * w];
        // Parallelise across every (bc, out_row) plane row.
        out.par_chunks_mut(w)
            .enumerate()
            .for_each(|(row_idx, orow)| {
                let bc = row_idx / target_h;
                let ro = row_idx % target_h;
                let ri = ro / scale;
                let src_off = (bc * h + ri) * w;
                orow.copy_from_slice(&data[src_off..src_off + w]);
            });
        Ok(out)
    })?;
    tensor_from(out, &[b, c, target_h, w])
}

/// Final gated residual: y is [b,4,h,w], delta [b,4,h,w], gate_raw [b,2,h,w].
/// `out[c] = delta[c] + sigmoid(gate_raw[c/2]) * y[c]`.
pub fn final_gated_add(y: &Tensor, delta: &Tensor, gate_raw: &Tensor) -> Result<Tensor> {
    let dims = y.dims().to_vec();
    let (b, c, h, w) = (dims[0], dims[1], dims[2], dims[3]);
    let plane = h * w;
    let out = with_f32(y, |yd, _| {
        let dv = vec_f32(delta)?;
        let gv = vec_f32(gate_raw)?;
        let mut out = vec![0f32; yd.len()];
        out.par_chunks_mut(plane)
            .enumerate()
            .for_each(|(bc, orow)| {
                let bb = bc / c;
                let ch = bc % c;
                let goff = (bb * 2 + ch / 2) * plane;
                let doff = bc * plane;
                let yoff = bc * plane;
                for i in 0..plane {
                    let g = fast_sigmoid(gv[goff + i]);
                    orow[i] = dv[doff + i] + g * yd[yoff + i];
                }
            });
        Ok(out)
    })?;
    tensor_from(out, &dims)
}

#[inline(always)]
fn axpy_shift(dst: &mut [f32], src: &[f32], a: f32) {
    for (o, &x) in dst.iter_mut().zip(src.iter()) {
        *o += a * x;
    }
}

/// Direct, cache-friendly, multi-threaded 3x3 convolution (padding=1, stride=1).
///
/// NCHW input/output; weight is [cout, cin, 3, 3] in PyTorch layout. Each
/// rayon task computes one full output row (all output channels) so the
/// accumulation row stays hot in L1 and the input rows are reused from L2.
/// No 9x im2col materialisation is performed.
pub fn conv3x3(x: &Tensor, weight: &Tensor, bias: &Tensor) -> Result<Tensor> {
    let t_start = std::time::Instant::now();
    let wv = vec_f32(weight)?;
    let bv = vec_f32(bias)?;
    let wdims = weight.dims();
    if wdims.len() != 4 || wdims[2] != 3 || wdims[3] != 3 {
        return Err(candle_core::Error::Msg("conv3x3: weight must be [cout,cin,3,3]".into()));
    }
    let cout = wdims[0];
    let cin = wdims[1];
    let out = with_f32(x, |data, dims| {
        if dims.len() != 4 {
            return Err(candle_core::Error::Msg("conv3x3 expects NCHW".into()));
        }
        let (b, c, h, w) = (dims[0], dims[1], dims[2], dims[3]);
        if c != cin {
            return Err(candle_core::Error::Msg(format!(
                "conv3x3 channel mismatch: input {c}, weight {cin}"
            )));
        }
        let plane = h * w;
        let mut out = vec![0f32; b * cout * plane];
        for bb in 0..b {
            let bdata = &data[bb * c * plane..(bb + 1) * c * plane];
            // Each entry is the [cout, w] slice for one output row.
            let rows_out: Vec<Vec<f32>> = (0..h)
                .into_par_iter()
                .map(|oh| {
                    let mut row = vec![0f32; cout * w];
                    for co in 0..cout {
                        let orow = &mut row[co * w..(co + 1) * w];
                        let bias_v = bv[co];
                        for v in orow.iter_mut() {
                            *v = bias_v;
                        }
                        let wco = &wv[co * cin * 9..(co + 1) * cin * 9];
                        for ci in 0..cin {
                            let xc = &bdata[ci * plane..(ci + 1) * plane];
                            let wci = &wco[ci * 9..ci * 9 + 9];
                            for kh in 0..3usize {
                                let ih = oh as isize + kh as isize - 1;
                                if ih < 0 || ih >= h as isize {
                                    continue;
                                }
                                let xrow = &xc[ih as usize * w..(ih as usize + 1) * w];
                                // kw = 0: output w uses input w-1 (left zero pad)
                                if w > 1 {
                                    axpy_shift(&mut orow[1..], &xrow[..w - 1], wci[kh * 3]);
                                    // kw = 2: output w uses input w+1 (right zero pad)
                                    axpy_shift(&mut orow[..w - 1], &xrow[1..], wci[kh * 3 + 2]);
                                }
                                // kw = 1: aligned
                                axpy_shift(orow, xrow, wci[kh * 3 + 1]);
                            }
                        }
                    }
                    row
                })
                .collect();
            let bout = &mut out[bb * cout * plane..(bb + 1) * cout * plane];
            bout.par_chunks_mut(plane)
                .enumerate()
                .for_each(|(co, plane_out)| {
                    for oh in 0..h {
                        let src = &rows_out[oh][co * w..(co + 1) * w];
                        plane_out[oh * w..(oh + 1) * w].copy_from_slice(src);
                    }
                });
        }
        Ok(out)
    })?;
    let dims = x.dims();
    let (b, _c, h, w) = (dims[0], dims[1], dims[2], dims[3]);
    if std::env::var("OVERTONE_PROFILE").is_ok() {
        eprintln!(
            "[conv3x3] cin={} cout={} h={} w={} {:.1}ms",
            cin,
            cout,
            h,
            w,
            t_start.elapsed().as_secs_f64() * 1000.0
        );
    }
    tensor_from(out, &[b, cout, h, w])
}

pub fn tensor_to_vec(t: &Tensor) -> Result<Vec<f32>> {
    vec_f32(t)
}