//! Rust port of Overtone's DualScaleConvAxialDiT (base architecture).

use candle_core::{D, DType, Device, Error, Result, Tensor};
use candle_nn::{GroupNorm, Module};
use serde::Deserialize;
use std::collections::HashMap;
use std::f32::consts::PI;
use std::time::Instant;

use crate::par;

fn profiling() -> bool {
    std::env::var("OVERTONE_PROFILE").is_ok()
}

macro_rules! tick {
    ($label:expr, $clock:expr) => {
        if profiling() {
            eprintln!("[prof] {:<18} {:.3}s", $label, $clock.elapsed().as_secs_f64());
            $clock = Instant::now();
        }
    };
}

#[allow(dead_code)]
#[derive(Debug, Clone, Deserialize)]
pub struct BaseConfig {
    pub arch: Option<String>,
    pub c1: Option<usize>,
    pub c2: Option<usize>,
    pub base_ch: Option<usize>,
    pub dim: Option<usize>,
    pub depth: Option<usize>,
    pub num_heads: Option<usize>,
    pub ffn_dim: Option<usize>,
    pub t_emb_dim: Option<usize>,
    pub in_channels: Option<usize>,
    pub low_split_256: Option<usize>,
    pub use_gate: Option<bool>,
    pub time_window: Option<Vec<usize>>,
}

#[allow(dead_code)]
pub struct Cfg {
    pub is_small: bool,
    pub c1: usize,
    pub c2: usize,
    pub dim: usize,
    pub depth: usize,
    pub num_heads: usize,
    pub ffn_dim: usize,
    pub t_emb_dim: usize,
    pub in_channels: usize,
    pub low_split: usize,
    pub use_gate: bool,
}

impl Cfg {
    pub fn from_file(path: &str) -> Result<Self> {
        let text = std::fs::read_to_string(path).map_err(|e| Error::Msg(e.to_string()))?;
        let raw: BaseConfig =
            serde_json::from_str(&text).map_err(|e| Error::Msg(e.to_string()))?;
        let arch = raw.arch.unwrap_or_else(|| "base".into());
        match arch.as_str() {
            "base" => Ok(Self {
                is_small: false,
                c1: raw.c1.unwrap_or(64),
                c2: raw.c2.unwrap_or(128),
                dim: raw.dim.unwrap_or(384),
                depth: raw.depth.unwrap_or(8),
                num_heads: raw.num_heads.unwrap_or(6),
                ffn_dim: raw.ffn_dim.unwrap_or(1024),
                t_emb_dim: raw.t_emb_dim.unwrap_or(256),
                in_channels: raw.in_channels.unwrap_or(4),
                low_split: raw.low_split_256.unwrap_or(96),
                use_gate: raw.use_gate.unwrap_or(true),
            }),
            "small" => {
                let c1 = raw.base_ch.unwrap_or(48);
                Ok(Self {
                    is_small: true,
                    c1,
                    c2: c1 * 2,
                    dim: raw.dim.unwrap_or(320),
                    depth: raw.depth.unwrap_or(6),
                    num_heads: raw.num_heads.unwrap_or(5),
                    ffn_dim: raw.ffn_dim.unwrap_or(896),
                    t_emb_dim: raw.t_emb_dim.unwrap_or(256),
                    in_channels: raw.in_channels.unwrap_or(4),
                    low_split: 96,
                    use_gate: false,
                })
            }
            other => Err(Error::Msg(format!("unsupported architecture: {other}"))),
        }
    }
}

pub struct Weights {
    map: HashMap<String, Tensor>,
}

impl Weights {
    /// Loads a safetensors checkpoint, optionally xz-compressed (`.xz`).
    /// `dtype` controls how weights are stored in memory (F32 / F16 / BF16);
    /// ops promote weights to F32 when reading them so all kernels stay exact.
    pub fn load_with_dtype(path: &str, dtype: DType) -> Result<Self> {
        let raw = if path.to_ascii_lowercase().ends_with(".xz") {
            use std::io::Read;
            let file = std::fs::File::open(path).map_err(|e| Error::Msg(e.to_string()))?;
            let mut reader = lzma_rust2::XzReader::new(std::io::BufReader::new(file), true);
            let mut buf = Vec::new();
            reader
                .read_to_end(&mut buf)
                .map_err(|e| Error::Msg(format!("xz decompress failed: {e}")))?;
            candle_core::safetensors::load_buffer(&buf, &Device::Cpu)?
        } else {
            candle_core::safetensors::load(path, &Device::Cpu)?
        };
        let mut map = HashMap::with_capacity(raw.len());
        for (k, v) in raw {
            map.insert(k, v.to_dtype(dtype)?);
        }
        Ok(Self { map })
    }

    pub fn load(path: &str) -> Result<Self> {
        Self::load_with_dtype(path, DType::F32)
    }

    fn get(&self, name: &str) -> Result<Tensor> {
        let t = self
            .map
            .get(name)
            .ok_or_else(|| Error::Msg(format!("missing tensor: {name}")))?;
        if t.dtype() == DType::F32 {
            Ok(t.clone())
        } else {
            t.to_dtype(DType::F32)
        }
    }
}

fn linear(x: &Tensor, weight: &Tensor, bias: Option<&Tensor>) -> Result<Tensor> {
    let dims = x.dims().to_vec();
    let in_dim = *dims.last().unwrap();
    let out_dim = weight.dims2()?.0;
    let rows = x.elem_count() / in_dim;
    let flat = x.contiguous()?.reshape((rows, in_dim))?;
    let y = flat.matmul(&weight.transpose(0, 1)?)?;
    let mut out_dims = dims;
    *out_dims.last_mut().unwrap() = out_dim;
    let y = y.reshape(out_dims)?;
    match bias {
        Some(b) => y.broadcast_add(b),
        None => Ok(y),
    }
}

fn gn(x: &Tensor, w: &Weights, prefix: &str, groups: usize) -> Result<Tensor> {
    let c = x.dims4()?.1;
    let g = groups.min(c);
    let layer = GroupNorm::new(
        w.get(&format!("{prefix}.weight"))?,
        w.get(&format!("{prefix}.bias"))?,
        c,
        g,
        1e-5,
    )?;
    layer.forward(x)
}

fn conv3x3(x: &Tensor, w: &Weights, prefix: &str) -> Result<Tensor> {
    let weight = w.get(&format!("{prefix}.weight"))?;
    let bias = w.get(&format!("{prefix}.bias"))?;
    par::conv3x3(x, &weight, &bias)
}

fn conv1x1(x: &Tensor, w: &Weights, prefix: &str) -> Result<Tensor> {
    let weight = w.get(&format!("{prefix}.weight"))?;
    let bias = w.get(&format!("{prefix}.bias"))?;
    let out = x.conv2d(&weight, 0, 1, 1, 1)?;
    let c = out.dims4()?.1;
    out.broadcast_add(&bias.reshape((1, c, 1, 1))?)
}

/// Rectangular convolution with padding=(0, pad_w), stride=(sh, 1) using im2col.
fn conv_asym(
    x: &Tensor,
    weight: &Tensor,
    bias: &Tensor,
    kh: usize,
    kw: usize,
    sh: usize,
    pad_w: usize,
) -> Result<Tensor> {
    let (bs, cin, _h, _width) = x.dims4()?;
    let (cout, wcin, wkh, wkw) = weight.dims4()?;
    assert_eq!((cin, wkh, wkw), (wcin, kh, kw), "conv_asym shape mismatch");
    let padded = x.pad_with_zeros(3, pad_w, pad_w)?;
    let sorted = padded.unfold(2, kh, sh)?; // [B,C,Hout,Wpad,kh]
    let sorted = sorted.unfold(3, kw, 1)?; // [B,C,Hout,Wout,kh,kw]
    let hout = sorted.dim(2)?;
    let wout = sorted.dim(3)?;
    let cols = sorted
        .permute((0, 2, 3, 1, 4, 5))?
        .contiguous()?
        .reshape((bs * hout * wout, cin * kh * kw))?;
    let wm = weight.reshape((cout, cin * kh * kw))?.transpose(0, 1)?;
    let out = cols.matmul(&wm)?;
    let out = out
        .reshape((bs, hout, wout, cout))?
        .permute((0, 3, 1, 2))?
        .contiguous()?;
    out.broadcast_add(&bias.reshape((1, cout, 1, 1))?)
}

fn layer_norm_no_affine(x: &Tensor, eps: f64) -> Result<Tensor> {
    let mean = x.mean_keepdim(D::Minus1)?;
    let c = x.broadcast_sub(&mean)?;
    let var = c.sqr()?.mean_keepdim(D::Minus1)?;
    c.broadcast_div(&(var + eps)?.sqrt()?)
}

fn layer_norm_affine(x: &Tensor, weight: &Tensor, bias: &Tensor, eps: f64) -> Result<Tensor> {
    let norm = layer_norm_no_affine(x, eps)?;
    norm.broadcast_mul(weight)?.broadcast_add(bias)
}

fn rms_norm(x: &Tensor, weight: &Tensor, eps: f64) -> Result<Tensor> {
    let var = x.sqr()?.mean_keepdim(D::Minus1)?;
    let inv = (var + eps)?.powf(-0.5)?;
    x.broadcast_mul(&inv)?.broadcast_mul(weight)
}

fn silu(x: &Tensor) -> Result<Tensor> {
    par::silu(x)
}

fn sigmoid(x: &Tensor) -> Result<Tensor> {
    candle_nn::ops::sigmoid(x)
}

fn modulate(x: &Tensor, shift: &Tensor, scale: &Tensor) -> Result<Tensor> {
    x.broadcast_mul(&(scale + 1.0)?)?.broadcast_add(shift)
}

fn build_rope(seq_len: usize, head_dim: usize) -> Result<(Tensor, Tensor)> {
    let half = head_dim / 2;
    let mut inv_freq = Vec::with_capacity(half);
    for i in 0..half {
        inv_freq.push(1.0 / 10_000f64.powf(i as f64 / half as f64));
    }
    let mut cos = vec![0f32; seq_len * half];
    let mut sin = vec![0f32; seq_len * half];
    for pos in 0..seq_len {
        for i in 0..half {
            let a = pos as f64 * inv_freq[i];
            cos[pos * half + i] = a.cos() as f32;
            sin[pos * half + i] = a.sin() as f32;
        }
    }
    let c = Tensor::from_vec(cos, (1, 1, seq_len, half), &Device::Cpu)?;
    let s = Tensor::from_vec(sin, (1, 1, seq_len, half), &Device::Cpu)?;
    Ok((c, s))
}

fn apply_rope(x: &Tensor, cos: &Tensor, sin: &Tensor) -> Result<Tensor> {
    let half = x.dim(3)? / 2;
    let x1 = x.narrow(3, 0, half)?;
    let x2 = x.narrow(3, half, half)?;
    let a = x1.broadcast_mul(cos)?.broadcast_sub(&x2.broadcast_mul(sin)?)?;
    let b = x1.broadcast_mul(sin)?.broadcast_add(&x2.broadcast_mul(cos)?)?;
    Tensor::cat(&[&a, &b], 3)
}

fn mha(
    x: &Tensor,
    w: &Weights,
    prefix: &str,
    num_heads: usize,
    rope: Option<(&[f32], &[f32])>,
    trace: bool,
) -> Result<Tensor> {
    let d = *x.dims().last().unwrap();
    let head_dim = d / num_heads;
    let scale = 1.0 / (head_dim as f32).sqrt();
    let mut clk = Instant::now();
    let qkv = linear(x, &w.get(&format!("{prefix}.qkv.weight"))?, None)?;
    if trace { eprintln!("  [{}] qkv_linear {:.3}s", prefix, clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let q_norm = par::tensor_to_vec(&w.get(&format!("{prefix}.q_norm.weight"))?)?;
    let k_norm = par::tensor_to_vec(&w.get(&format!("{prefix}.k_norm.weight"))?)?;
    let out = par::qkv_attention(&qkv, &q_norm, &k_norm, num_heads, rope, scale)?;
    if trace { eprintln!("  [{}] attention  {:.3}s", prefix, clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let out = linear(&out, &w.get(&format!("{prefix}.proj.weight"))?, None)?;
    if trace { eprintln!("  [{}] proj       {:.3}s", prefix, clk.elapsed().as_secs_f64()); }
    Ok(out)
}

fn attn_block(
    x: &Tensor,
    w: &Weights,
    prefix: &str,
    t_emb: &Tensor,
    cos: &[f32],
    sin: &[f32],
    heads: usize,
) -> Result<Tensor> {
    let (b, k, t, d) = x.dims4()?;
    let trace = profiling() && prefix == "blocks.0";
    let mut clk = Instant::now();
    let adaln_w = w.get(&format!("{prefix}.adaLN.1.weight"))?;
    let adaln_b = w.get(&format!("{prefix}.adaLN.1.bias"))?;
    let mods = linear(&silu(t_emb)?, &adaln_w, Some(&adaln_b))?;
    let mv = par::tensor_to_vec(&mods)?;
    let m = |i: usize| &mv[i * d..(i + 1) * d];
    if trace { eprintln!("  [blk] adaln {:.3}s", clk.elapsed().as_secs_f64()); }

    // Frequency attention: [b,k,t,d] -> [b*t,k,d]
    clk = Instant::now();
    let h_f = par::ln_modulate(x, m(0), m(1), 1e-6, true)?;
    if trace { eprintln!("  [blk] f_ln {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let h_f = mha(&h_f, w, &format!("{prefix}.attn_f"), heads, None, trace)?;
    if trace { eprintln!("  [blk] f_mha_total {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let x = par::residual_gate_freq(&x, &h_f, m(2), b, k, t, d)?;
    if trace { eprintln!("  [blk] f_res {:.3}s", clk.elapsed().as_secs_f64()); }

    // Time attention: [b*k,t,d] with RoPE
    clk = Instant::now();
    let h_t = par::ln_modulate(&x, m(3), m(4), 1e-6, false)?;
    if trace { eprintln!("  [blk] t_ln {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let h_t = mha(
        &h_t,
        w,
        &format!("{prefix}.attn_t"),
        heads,
        Some((cos, sin)),
        trace,
    )?;
    if trace { eprintln!("  [blk] t_mha_total {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let x = par::residual_gate(&x, &h_t, m(5))?;
    if trace { eprintln!("  [blk] t_res {:.3}s", clk.elapsed().as_secs_f64()); }

    // SwiGLU FFN
    clk = Instant::now();
    let h = par::ln_modulate(&x, m(6), m(7), 1e-6, false)?;
    if trace { eprintln!("  [blk] m_ln {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let w12 = w.get(&format!("{prefix}.mlp.w12.weight"))?;
    let w3 = w.get(&format!("{prefix}.mlp.w3.weight"))?;
    let ab = linear(&h, &w12, None)?;
    if trace { eprintln!("  [blk] w12 {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let act = par::swiglu(&ab)?;
    if trace { eprintln!("  [blk] swiglu {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let mlp = linear(&act, &w3, None)?;
    if trace { eprintln!("  [blk] w3 {:.3}s", clk.elapsed().as_secs_f64()); clk = Instant::now(); }
    let out = par::residual_gate(&x, &mlp, m(8))?;
    if trace { eprintln!("  [blk] m_res {:.3}s", clk.elapsed().as_secs_f64()); }
    Ok(out)
}

fn timestep_embedder(t: f32, w: &Weights, cfg: &Cfg) -> Result<Tensor> {
    let half = 128usize;
    let mut emb = Vec::with_capacity(half * 2);
    let mut cos_v = Vec::with_capacity(half);
    let mut sin_v = Vec::with_capacity(half);
    for i in 0..half {
        let freq = (-(10_000f64.ln()) * i as f64 / half as f64).exp();
        let a = (t as f64) * 1000.0 * freq;
        cos_v.push(a.cos() as f32);
        sin_v.push(a.sin() as f32);
    }
    emb.extend(cos_v);
    emb.extend(sin_v);
    let x = Tensor::from_vec(emb, (1, 256), &Device::Cpu)?;
    let h = linear(
        &x,
        &w.get("t_embedder.mlp.0.weight")?,
        Some(&w.get("t_embedder.mlp.0.bias")?),
    )?;
    let h = silu(&h)?;
    let out = linear(
        &h,
        &w.get("t_embedder.mlp.2.weight")?,
        Some(&w.get("t_embedder.mlp.2.bias")?),
    )?;
    let _ = cfg.t_emb_dim;
    Ok(out)
}

fn film_resblock(x: &Tensor, w: &Weights, prefix: &str, t_emb: &Tensor) -> Result<Tensor> {
    let in_ch = x.dims4()?.1;
    let out_ch = w.get(&format!("{prefix}.conv1.weight"))?.dims4()?.0;
    let h = par::group_norm(
        x,
        &w.get(&format!("{prefix}.norm1.weight"))?,
        &w.get(&format!("{prefix}.norm1.bias"))?,
        8,
        1e-5,
        None,
        true,
    )?;
    let h = conv3x3(&h, w, &format!("{prefix}.conv1"))?;
    let film = linear(
        &silu(t_emb)?,
        &w.get(&format!("{prefix}.film.1.weight"))?,
        Some(&w.get(&format!("{prefix}.film.1.bias"))?),
    )?;
    let fv = par::tensor_to_vec(&film)?;
    let shift = &fv[0..out_ch];
    let scale = &fv[out_ch..2 * out_ch];
    let h = par::group_norm(
        &h,
        &w.get(&format!("{prefix}.norm2.weight"))?,
        &w.get(&format!("{prefix}.norm2.bias"))?,
        8,
        1e-5,
        Some((shift, scale)),
        true,
    )?;
    let h = conv3x3(&h, w, &format!("{prefix}.conv2"))?;
    let skip = if in_ch != out_ch {
        conv1x1(x, w, &format!("{prefix}.skip"))?
    } else {
        x.clone()
    };
    skip.broadcast_add(&h)
}

pub fn forward(w: &Weights, cfg: &Cfg, x_t: &Tensor, y: &Tensor, t: f32) -> Result<Tensor> {
    if cfg.is_small {
        forward_small(w, cfg, x_t, y, t)
    } else {
        forward_base(w, cfg, x_t, y, t)
    }
}

fn forward_small(w: &Weights, cfg: &Cfg, x_t: &Tensor, y: &Tensor, t: f32) -> Result<Tensor> {
    let mut clock = Instant::now();
    let t_emb = timestep_embedder(t, w, cfg)?;
    let xy = Tensor::cat(&[x_t, y], 1)?;
    let h = conv3x3(&xy, w, "stem")?;
    let s1 = film_resblock(&h, w, "enc1", &t_emb)?;
    drop(h);
    drop(xy);
    let s2_in = conv_asym(&s1, &w.get("down1.weight")?, &w.get("down1.bias")?, 4, 3, 4, 1)?;
    let s2 = film_resblock(&s2_in, w, "enc2", &t_emb)?;
    drop(s2_in);
    let s3_in = conv_asym(&s2, &w.get("down2.weight")?, &w.get("down2.bias")?, 4, 3, 4, 1)?;
    let s3 = film_resblock(&s3_in, w, "enc3", &t_emb)?;
    drop(s3_in);
    let b = conv_asym(&s3, &w.get("down3.weight")?, &w.get("down3.bias")?, 2, 3, 2, 1)?;
    tick!("small.enc", clock);

    let tokens = b.permute((0, 2, 3, 1))?.contiguous()?;
    let tokens = tokens.broadcast_add(&w.get("freq_pos")?)?;
    let time_frames = tokens.dims4()?.2;
    let head_dim = cfg.dim / cfg.num_heads;
    let (cos, sin) = build_rope(time_frames, head_dim)?;
    let cos_v = par::tensor_to_vec(&cos)?;
    let sin_v = par::tensor_to_vec(&sin)?;
    let mut tokens = tokens;
    for i in 0..cfg.depth {
        tokens = attn_block(
            &tokens,
            w,
            &format!("blocks.{i}"),
            &t_emb,
            &cos_v,
            &sin_v,
            cfg.num_heads,
        )?;
    }
    tick!("small.dit", clock);
    let tokens = layer_norm_affine(
        &tokens,
        &w.get("bot_norm.weight")?,
        &w.get("bot_norm.bias")?,
        1e-5,
    )?;
    let b = tokens.permute((0, 3, 1, 2))?.contiguous()?;

    let c3 = cfg.c1 * 4;
    let c2 = cfg.c1 * 2;
    let u3 = par::upsample_rows(&b, 64)?;
    let u3 = conv3x3(&u3, w, "up3")?;
    let d3_in = Tensor::cat(&[&u3, &s3], 1)?;
    drop(u3);
    let d3 = film_resblock(&d3_in, w, "dec3", &t_emb)?;
    drop(d3_in);
    let u2 = par::upsample_rows(&d3, 256)?;
    drop(d3);
    let u2 = conv3x3(&u2, w, "up2")?;
    let d2_in = Tensor::cat(&[&u2, &s2], 1)?;
    drop(u2);
    drop(s2);
    let d2 = film_resblock(&d2_in, w, "dec2", &t_emb)?;
    drop(d2_in);
    let u1 = par::upsample_rows(&d2, 1024)?;
    drop(d2);
    let u1 = conv3x3(&u1, w, "up1")?;
    let d1_in = Tensor::cat(&[&u1, &s1], 1)?;
    drop(u1);
    drop(s1);
    let d1 = film_resblock(&d1_in, w, "dec1", &t_emb)?;
    drop(d1_in);
    tick!("small.dec", clock);
    let _ = (c2, c3);

    let head_in = par::group_norm(
        &d1,
        &w.get("head_norm.weight")?,
        &w.get("head_norm.bias")?,
        8,
        1e-5,
        None,
        true,
    )?;
    let delta = conv3x3(&head_in, w, "head")?;
    let out = y.broadcast_add(&delta)?;
    tick!("small.head", clock);
    Ok(out)
}

fn forward_base(w: &Weights, cfg: &Cfg, x_t: &Tensor, y: &Tensor, t: f32) -> Result<Tensor> {
    let mut clock = Instant::now();
    let t_emb = timestep_embedder(t, w, cfg)?;
    let xy = Tensor::cat(&[x_t, y], 1)?;
    let h = conv3x3(&xy, w, "stem")?;
    tick!("stem", clock);
    let s1 = film_resblock(&h, w, "enc1a", &t_emb)?;
    drop(h);
    drop(xy);
    let s1 = film_resblock(&s1, w, "enc1b", &t_emb)?;
    tick!("enc1", clock);
    let s2 = conv_asym(
        &s1,
        &w.get("down1.weight")?,
        &w.get("down1.bias")?,
        4,
        3,
        4,
        1,
    )?;
    tick!("down1", clock);
    let s2 = film_resblock(&s2, w, "enc2a", &t_emb)?;
    let s2 = film_resblock(&s2, w, "enc2b", &t_emb)?;
    tick!("enc2", clock);

    let low = s2.narrow(2, 0, cfg.low_split)?.contiguous()?;
    let hi_rows = 256 - cfg.low_split;
    let hi = s2.narrow(2, cfg.low_split, hi_rows)?.contiguous()?;
    let b_low = conv_asym(
        &low,
        &w.get("down_low.weight")?,
        &w.get("down_low.bias")?,
        2,
        3,
        2,
        1,
    )?;
    let b_hi = conv_asym(
        &hi,
        &w.get("down_hi.weight")?,
        &w.get("down_hi.bias")?,
        8,
        3,
        8,
        1,
    )?;
    tick!("down_low+hi", clock);
    let b = Tensor::cat(&[&b_low, &b_hi], 2)?;
    drop(b_low);
    drop(b_hi);
    drop(low);
    drop(hi);

    let tokens = b.permute((0, 2, 3, 1))?.contiguous()?;
    let tokens = tokens.broadcast_add(&w.get("freq_pos")?)?;
    let time_frames = tokens.dims4()?.2;
    let head_dim = cfg.dim / cfg.num_heads;
    let (cos, sin) = build_rope(time_frames, head_dim)?;
    let cos_v = par::tensor_to_vec(&cos)?;
    let sin_v = par::tensor_to_vec(&sin)?;
    let mut tokens = tokens;
    for i in 0..cfg.depth {
        tokens = attn_block(
            &tokens,
            w,
            &format!("blocks.{i}"),
            &t_emb,
            &cos_v,
            &sin_v,
            cfg.num_heads,
        )?;
    }
    tick!("dit_blocks", clock);
    let tokens = layer_norm_affine(
        &tokens,
        &w.get("bot_norm.weight")?,
        &w.get("bot_norm.bias")?,
        1e-5,
    )?;
    let b = tokens.permute((0, 3, 1, 2))?.contiguous()?;

    let n_low_tok = cfg.low_split / 2;
    let n_hi_tok = hi_rows / 8;
    let b_low = b.narrow(2, 0, n_low_tok)?.contiguous()?;
    let b_hi = b
        .narrow(2, n_low_tok, n_hi_tok)?
        .contiguous()?;
    let o_low = par::upsample_rows(&b_low, cfg.low_split)?;
    let o_low = conv3x3(&o_low, w, "up_low")?;
    let o_hi = par::upsample_rows(&b_hi, hi_rows)?;
    let o_hi = conv3x3(&o_hi, w, "up_hi")?;
    let u2 = Tensor::cat(&[&o_low, &o_hi], 2)?;
    drop(o_low);
    drop(o_hi);
    tick!("up_low+hi", clock);

    let d2_in = Tensor::cat(&[&u2, &s2], 1)?;
    drop(u2);
    drop(s2);
    let d2 = film_resblock(&d2_in, w, "dec2a", &t_emb)?;
    drop(d2_in);
    let d2 = film_resblock(&d2, w, "dec2b", &t_emb)?;
    let u1 = par::upsample_rows(&d2, 1024)?;
    drop(d2);
    let u1 = conv3x3(&u1, w, "up1")?;
    tick!("dec2+up1", clock);
    let d1_in = Tensor::cat(&[&u1, &s1], 1)?;
    drop(u1);
    drop(s1);
    let d1 = film_resblock(&d1_in, w, "dec1a", &t_emb)?;
    drop(d1_in);
    let d1 = film_resblock(&d1, w, "dec1b", &t_emb)?;
    tick!("dec1", clock);

    let head_in = par::group_norm(
        &d1,
        &w.get("head_norm.weight")?,
        &w.get("head_norm.bias")?,
        8,
        1e-5,
        None,
        true,
    )?;
    let delta = conv3x3(&head_in, w, "head")?;
    let out = if cfg.use_gate {
        let gate_raw = conv3x3(&head_in, w, "gate_head")?;
        par::final_gated_add(y, &delta, &gate_raw)?
    } else {
        y.broadcast_add(&delta)?
    };
    tick!("head+gate", clock);
    Ok(out)
}

struct Rng(u64);

impl Rng {
    fn new(seed: u64) -> Self {
        Self(seed.wrapping_add(0x9E3779B97F4A7C15))
    }
    fn next_u64(&mut self) -> u64 {
        let mut z = self.0;
        self.0 = z.wrapping_add(0x9E3779B97F4A7C15);
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58476D1CE4E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D049BB133111EB);
        z ^ (z >> 31)
    }
    fn uniform(&mut self) -> f32 {
        ((self.next_u64() >> 11) as f64 / (1u64 << 53) as f64) as f32
    }
    fn normal(&mut self) -> f32 {
        let u1 = self.uniform().max(1e-7);
        let u2 = self.uniform();
        (-2.0 * u1.ln()).sqrt() * (2.0 * PI * u2).cos()
    }
}

pub fn enhance_spec(w: &Weights, cfg: &Cfg, y: &Tensor, steps: usize, seed: u64) -> Result<Tensor> {
    let (_, channels, n_freq, frames) = y.dims4()?;
    let len = channels * n_freq * frames;
    let mut rng = Rng::new(seed);
    let mut noise = Vec::with_capacity(len);
    for _ in 0..len {
        noise.push(rng.normal());
    }
    let noise = Tensor::from_vec(noise, (1, channels, n_freq, frames), &Device::Cpu)?;
    let mut env = Vec::with_capacity(n_freq);
    for f in 0..n_freq {
        let frac = (f as f64 / (n_freq - 1) as f64).clamp(0.0, 1.0);
        env.push((0.08 + 0.2 * (1.0 - frac).powf(1.5)) as f32);
    }
    let env = Tensor::from_vec(env, (1, 1, n_freq, 1), &Device::Cpu)?;
    let mut x = y.broadcast_add(&env.broadcast_mul(&noise)?)?;
    for i in 0..steps {
        let t0 = i as f32 / steps as f32;
        let dt = 1.0 / steps as f32;
        let x1 = forward(w, cfg, &x, y, t0)?;
        if i == steps - 1 {
            x = x1;
        } else {
            let denom = (1.0 - t0).max(1e-4);
            let v0 = ((x1 - &x)? / denom as f64)?;
            x = x.broadcast_add(&(v0 * dt as f64)?)?;
        }
    }
    Ok(x)
}