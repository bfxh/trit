//! 48 kHz stereo Mid/Side cubic-compressed complex STFT (Overtone front end).

use crate::fft::{C, Fft};
use candle_core::{DType, Device, Result, Tensor};

pub const SAMPLE_RATE: usize = 48_000;
pub const N_FFT: usize = 2048;
pub const HOP: usize = 512;
pub const N_FREQ: usize = 1024;
const SQRT2_INV: f32 = std::f32::consts::FRAC_1_SQRT_2;

fn hann_window(n: usize) -> Vec<f32> {
    (0..n)
        .map(|i| 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / n as f32).cos())
        .collect()
}

fn reflect_index(j: isize, len: usize) -> usize {
    if len == 1 {
        return 0;
    }
    let period = 2 * (len as isize - 1);
    let mut m = j.rem_euclid(period);
    if m >= len as isize {
        m = period - m;
    }
    m as usize
}

fn reflect_pad(x: &[f32], left: usize, right: usize) -> Vec<f32> {
    let len = x.len();
    let mut out = Vec::with_capacity(len + left + right);
    for j in -(left as isize)..(len + right) as isize {
        out.push(x[reflect_index(j, len)]);
    }
    out
}

pub struct Spectrum {
    pub tensor: Tensor,
    pub gain: f32,
}

pub fn encode(left: &[f32], right: &[f32]) -> Result<Spectrum> {
    let n = left.len();
    assert_eq!(left.len(), right.len());
    let sum_sq: f64 = left
        .iter()
        .zip(right)
        .map(|(&a, &b)| (a as f64) * (a as f64) + (b as f64) * (b as f64))
        .sum();
    let rms = (sum_sq / (2.0 * n as f64)).sqrt() as f32;
    let gain = 0.1 / rms.max(1e-4);
    let l: Vec<f32> = left.iter().map(|&v| v * gain).collect();
    let r: Vec<f32> = right.iter().map(|&v| v * gain).collect();

    let mut mid = vec![0f32; n];
    let mut side = vec![0f32; n];
    for i in 0..n {
        mid[i] = (l[i] + r[i]) * SQRT2_INV;
        side[i] = (l[i] - r[i]) * SQRT2_INV;
    }

    let pad = N_FFT / 2;
    let mid_p = reflect_pad(&mid, pad, pad);
    let side_p = reflect_pad(&side, pad, pad);
    let frames = 1 + n / HOP;
    let window = hann_window(N_FFT);
    let fft = Fft::new(N_FFT);
    let mut data = vec![0f32; 4 * N_FREQ * frames];
    let mut buf = vec![C::default(); N_FFT];

    for (ch, signal) in [&mid_p, &side_p].into_iter().enumerate() {
        for t in 0..frames {
            let start = t * HOP;
            for i in 0..N_FFT {
                buf[i] = C::new(signal[start + i] * window[i], 0.0);
            }
            fft.forward(&mut buf);
            for k in 0..N_FREQ {
                let re = buf[k].re;
                let im = buf[k].im;
                let mag = (re * re + im * im).sqrt();
                let s = (mag + 1e-7).powf(-2.0 / 3.0);
                let base = (ch * 2) * (N_FREQ * frames) + k * frames + t;
                data[base] = re * s;
                data[base + N_FREQ * frames] = im * s;
            }
        }
    }

    let tensor = Tensor::from_vec(data, (1, 4, N_FREQ, frames), &Device::Cpu)?;
    Ok(Spectrum { tensor, gain })
}

pub fn decode(spec: &Tensor, length: usize) -> Result<(Vec<f32>, Vec<f32>)> {
    let spec = spec.clamp(-12f32, 12f32)?;
    let (b, c, f, frames) = spec.dims4()?;
    assert_eq!((b, c, f), (1, 4, N_FREQ));
    let vals = spec.flatten_all()?.to_dtype(DType::F32)?.to_vec1::<f32>()?;
    let window = hann_window(N_FFT);
    let fft = Fft::new(N_FFT);
    let total = (frames - 1) * HOP + N_FFT;
    let mut out_m = vec![0f32; total];
    let mut out_s = vec![0f32; total];
    let mut env = vec![0f32; total];

    for t in 0..frames {
        let start = t * HOP;
        for i in 0..N_FFT {
            env[start + i] += window[i] * window[i];
        }
    }

    let mut buf = vec![C::default(); N_FFT];
    for t in 0..frames {
        let start = t * HOP;
        for (ch, out) in [&mut out_m, &mut out_s].into_iter().enumerate() {
            buf.fill(C::default());
            for k in 0..N_FREQ {
                let idx_re = (ch * 2) * (N_FREQ * frames) + k * frames + t;
                let idx_im = idx_re + N_FREQ * frames;
                let zr = vals[idx_re];
                let zi = vals[idx_im];
                let mag_sq = zr * zr + zi * zi;
                let z = C::new(zr * mag_sq, zi * mag_sq);
                buf[k] = z;
                if k > 0 {
                    buf[N_FFT - k] = z.conj();
                }
            }
            // Nyquist bin (k = 1024) stays zero, matching the Python decode path.
            fft.inverse(&mut buf);
            for i in 0..N_FFT {
                out[start + i] += buf[i].re * window[i];
            }
        }
    }

    let mut left = vec![0f32; length];
    let mut right = vec![0f32; length];
    let offset = N_FFT / 2;
    for i in 0..length {
        let idx = offset + i;
        let e = env[idx];
        let m = if e > 1e-11 { out_m[idx] / e } else { 0.0 };
        let s = if e > 1e-11 { out_s[idx] / e } else { 0.0 };
        left[i] = (m + s) * SQRT2_INV;
        right[i] = (m - s) * SQRT2_INV;
    }
    Ok((left, right))
}

/// Verifies that encode->decode reconstructs a test stereo waveform closely.
pub fn selftest() -> Result<f32> {
    let n = 130_048usize;
    let mut l = vec![0f32; n];
    let mut r = vec![0f32; n];
    for i in 0..n {
        let t = i as f32 / SAMPLE_RATE as f32;
        l[i] = 0.4 * (2.0 * std::f32::consts::PI * 440.0 * t).sin()
            + 0.2 * (2.0 * std::f32::consts::PI * 3000.0 * t).sin();
        r[i] = 0.3 * (2.0 * std::f32::consts::PI * 660.0 * t).sin();
    }
    let enc = encode(&l, &r)?;
    let (l2, r2) = decode(&enc.tensor, n)?;
    let mut err = 0f64;
    let mut ref_e = 0f64;
    for i in 0..n {
        let a = l2[i] / enc.gain - l[i];
        let b = r2[i] / enc.gain - r[i];
        err += (a * a + b * b) as f64;
        ref_e += (l[i] * l[i] + r[i] * r[i]) as f64;
    }
    let rel = (err / ref_e).sqrt() as f32;
    println!("STFT selftest relative L2 error: {rel:.6e}");
    Ok(rel)
}