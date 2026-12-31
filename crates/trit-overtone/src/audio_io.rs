//! Built-in pure-Rust audio decode/encode, used on Android (where no `ffmpeg`
//! executable is available) and via `--builtin-codec` on desktop.
//!
//! Decode: Symphonia (WAV/FLAC/MP3/AAC/ALAC/MP4/M4A/OGG/Vorbis/MKV/AIFF/CAF/ADPCM/PCM).
//! Encode: WAV (32-bit float PCM) or FLAC (24-bit, pure-Rust `flacenc`).
//! Any source sample-rate / channel-count is converted to 48 kHz stereo f32.

use candle_core::{Error, Result};
use std::fs::File;
use std::io::Write;
use std::path::Path;

use symphonia::core::audio::SampleBuffer;
use symphonia::core::codecs::DecoderOptions;
use symphonia::core::errors::Error as SymError;
use symphonia::core::formats::FormatOptions;
use symphonia::core::io::MediaSourceStream;
use symphonia::core::meta::MetadataOptions;
use symphonia::core::probe::Hint;

pub const SAMPLE_RATE: u32 = 48_000;

fn sym_err(context: &str, e: impl std::fmt::Display) -> Error {
    Error::Msg(format!("{context}: {e}"))
}

/// Decode any Symphonia-supported audio file into 48 kHz stereo f32 channels.
pub fn decode_audio(path: &str) -> Result<(Vec<f32>, Vec<f32>)> {
    let file = File::open(path).map_err(|e| sym_err("open input", e))?;
    let mss = MediaSourceStream::new(Box::new(file), Default::default());

    let mut hint = Hint::new();
    if let Some(ext) = Path::new(path).extension().and_then(|s| s.to_str()) {
        hint.with_extension(ext);
    }
    let format_opts = FormatOptions {
        enable_gapless: true,
        ..Default::default()
    };
    let probed = symphonia::default::get_probe()
        .format(&hint, mss, &format_opts, &MetadataOptions::default())
        .map_err(|e| sym_err("probe input format", e))?;
    let mut format = probed.format;

    let (track_id, codec_params) = {
        let track = format
            .default_track()
            .ok_or_else(|| Error::Msg("input has no audio track".to_string()))?;
        (track.id, track.codec_params.clone())
    };
    let mut decoder = symphonia::default::get_codecs()
        .make(&codec_params, &DecoderOptions::default())
        .map_err(|e| sym_err("create decoder", e))?;

    let mut src_l: Vec<f32> = Vec::new();
    let mut src_r: Vec<f32> = Vec::new();
    let mut src_rate: u32 = 0;
    let mut sample_buf: Option<SampleBuffer<f32>> = None;

    loop {
        let packet = match format.next_packet() {
            Ok(p) => p,
            Err(SymError::IoError(ref e))
                if e.kind() == std::io::ErrorKind::UnexpectedEof =>
            {
                break;
            }
            Err(SymError::ResetRequired) => {
                // Re-create the decoder and continue consuming packets.
                decoder = symphonia::default::get_codecs()
                    .make(&codec_params, &DecoderOptions::default())
                    .map_err(|e| sym_err("reset decoder", e))?;
                continue;
            }
            Err(e) => return Err(sym_err("read packet", e)),
        };
        if packet.track_id() != track_id {
            continue;
        }
        let decoded = match decoder.decode(&packet) {
            Ok(d) => d,
            Err(SymError::DecodeError(_)) => continue,
            Err(SymError::IoError(ref e))
                if e.kind() == std::io::ErrorKind::UnexpectedEof =>
            {
                break;
            }
            Err(e) => return Err(sym_err("decode packet", e)),
        };
        let spec = *decoded.spec();
        if src_rate == 0 {
            src_rate = spec.rate;
        }
        if sample_buf.is_none() {
            sample_buf = Some(SampleBuffer::<f32>::new(
                decoded.capacity() as u64,
                spec,
            ));
        }
        let buf = sample_buf.as_mut().unwrap();
        buf.copy_interleaved_ref(decoded);
        let channels = spec.channels.count();
        let samples = buf.samples();
        if channels == 1 {
            src_l.extend_from_slice(samples);
            src_r.extend_from_slice(samples);
        } else {
            src_l.reserve(samples.len() / channels);
            src_r.reserve(samples.len() / channels);
            for frame in samples.chunks_exact(channels) {
                src_l.push(frame[0]);
                src_r.push(frame[1]);
            }
        }
    }

    if src_l.is_empty() || src_rate == 0 {
        return Err(Error::Msg("decoded zero audio samples".to_string()));
    }
    if src_rate == SAMPLE_RATE {
        return Ok((src_l, src_r));
    }
    let dst_len = ((src_l.len() as f64) * SAMPLE_RATE as f64 / src_rate as f64).round() as usize;
    if dst_len == 0 {
        return Err(Error::Msg("audio too short to resample".to_string()));
    }
    Ok((
        resample_cubic(&src_l, src_rate, dst_len),
        resample_cubic(&src_r, src_rate, dst_len),
    ))
}

/// Catmull-Rom cubic interpolation resampler (source rate -> 48 kHz).
fn resample_cubic(src: &[f32], src_rate: u32, dst_len: usize) -> Vec<f32> {
    let n = src.len();
    let step = src_rate as f64 / SAMPLE_RATE as f64;
    let at = |idx: isize| -> f64 {
        let i = idx.clamp(0, n as isize - 1) as usize;
        src[i] as f64
    };
    let mut out = Vec::with_capacity(dst_len);
    for i in 0..dst_len {
        let pos = i as f64 * step;
        let i0 = pos.floor() as isize;
        let t = pos - i0 as f64;
        let y_m1 = at(i0 - 1);
        let y0 = at(i0);
        let y1 = at(i0 + 1);
        let y2 = at(i0 + 2);
        let a = 0.5 * (2.0 * y0);
        let b = 0.5 * (-y_m1 + y1);
        let c = 0.5 * (2.0 * y_m1 - 5.0 * y0 + 4.0 * y1 - y2);
        let d = 0.5 * (-y_m1 + 3.0 * y0 - 3.0 * y1 + y2);
        let v = ((d * t + c) * t + b) * t + a;
        out.push(v as f32);
    }
    out
}

/// Encode 48 kHz stereo f32 audio. `.wav` -> 32-bit float PCM; anything else -> FLAC 24-bit.
pub fn encode_audio(path: &str, left: &[f32], right: &[f32]) -> Result<()> {
    let ext = Path::new(path)
        .extension()
        .and_then(|s| s.to_str())
        .unwrap_or("flac")
        .to_lowercase();
    if ext == "wav" {
        write_wav_f32(path, left, right)
    } else {
        write_flac_24(path, left, right)
    }
}

fn write_wav_f32(path: &str, left: &[f32], right: &[f32]) -> Result<()> {
    let n = left.len().min(right.len());
    let data_bytes = (n as u64) * 8;
    if data_bytes > u32::MAX as u64 {
        return Err(Error::Msg("WAV output exceeds 4 GiB limit".to_string()));
    }
    let mut wav = Vec::with_capacity(44 + data_bytes as usize);
    wav.extend_from_slice(b"RIFF");
    wav.extend_from_slice(&((36 + data_bytes as u32).to_le_bytes()));
    wav.extend_from_slice(b"WAVE");
    wav.extend_from_slice(b"fmt ");
    wav.extend_from_slice(&16u32.to_le_bytes());
    wav.extend_from_slice(&3u16.to_le_bytes()); // IEEE float
    wav.extend_from_slice(&2u16.to_le_bytes());
    wav.extend_from_slice(&SAMPLE_RATE.to_le_bytes());
    wav.extend_from_slice(&(SAMPLE_RATE * 8).to_le_bytes());
    wav.extend_from_slice(&8u16.to_le_bytes());
    wav.extend_from_slice(&32u16.to_le_bytes());
    wav.extend_from_slice(b"data");
    wav.extend_from_slice(&(data_bytes as u32).to_le_bytes());
    for i in 0..n {
        wav.extend_from_slice(&left[i].to_le_bytes());
        wav.extend_from_slice(&right[i].to_le_bytes());
    }
    trit_fsguard::save::write(Path::new(path), &wav, "wav").map_err(|e| sym_err("write wav", e))
}

fn write_flac_24(path: &str, left: &[f32], right: &[f32]) -> Result<()> {
    use flacenc::component::BitRepr;
    use flacenc::error::Verify;

    let n = left.len().min(right.len());
    let quant = |x: f32| -> i32 {
        let v = (x as f64 * 8_388_608.0)
            .round()
            .clamp(-8_388_608.0, 8_388_607.0);
        v as i32
    };
    let mut interleaved = Vec::with_capacity(n * 2);
    for i in 0..n {
        interleaved.push(quant(left[i]));
        interleaved.push(quant(right[i]));
    }

    let config = flacenc::config::Encoder::default()
        .into_verified()
        .map_err(|e| sym_err("flac config", format!("{:?}", e)))?;
    let source =
        flacenc::source::MemSource::from_samples(&interleaved, 2, 24, SAMPLE_RATE as usize);
    let block_size = config.block_size;
    let stream = flacenc::encode_with_fixed_block_size(&config, source, block_size)
        .map_err(|e| sym_err("flac encode", e))?;
    let mut sink = flacenc::bitsink::ByteSink::new();
    stream
        .write(&mut sink)
        .map_err(|e| sym_err("flac bitstream", e))?;
    trit_fsguard::save::write(Path::new(path), sink.as_slice(), "flac")
        .map_err(|e| sym_err("write flac", e))?;
    Ok(())
}