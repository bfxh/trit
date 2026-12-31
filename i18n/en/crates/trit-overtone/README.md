# trit-overtone

Pure-Rust inference implementation of the Overtone audio restoration model (48 kHz stereo, 2-step flow matching, base/small tiers).

## Scope and boundaries

- **Standalone experimental crate**: located at `crates/trit-overtone`, but isolated from the ternary core workspace via the root `Cargo.toml`'s `exclude` and its own `[workspace]`; no other crate depends on it.
- This is not a ternary-weight model: original f32 weights are kept without quantization (FP16/BF16 are only weight storage precisions; computation is still F32). It targets the audio restoration toolchain, not a replacement for the `trit` ternary inference foundation.
- Weights are not distributed with the repo: model files are large and follow the main repo rule of living next to the repo at `trit-data/overtone/` (accessible as `../../../trit-data/overtone/`; `overtone-small.safetensors` 37.4 MB, `overtone-base.safetensors.xz` 54.9 MB); config templates are in `configs/`.
- External dependencies: `candle-core/candle-nn 0.9.2`, `gemm 0.19`, `symphonia 0.5.4` (MPL-2.0, as a standalone crate dependency only), `flacenc 0.5.1`, `jni 0.21`, `lzma-rust2 0.25`, `rayon`, `serde/serde_json`.

## Usage

```bash
cd crates/trit-overtone
cargo build --release
./target/release/trit-overtone <input> <output.flac|wav> \
  --weights ../../../trit-data/overtone/overtone-small.safetensors \
  --config configs/overtone-small.json --model small --steps 2 --builtin-codec
```

- Input: WAV/FLAC/MP3/AAC/ALAC/M4A/OGG/Vorbis/MKV/AIFF/CAF/ADPCM/PCM (built-in Symphonia decoding; non-48 kHz uses Catmull-Rom resampling).
- Output: `.wav` (32-bit float) or `.flac` (24-bit; peaks above 0 dBFS are fixed-point clamped to ±1.0).
- `--jobs N` controls the number of concurrent chunks; defaults to an automatic choice based on available memory (on Android, base at most 1 lane, small at most 2 lanes).
- `--dtype f32|f16|bf16` only changes weight loading precision; no quantization, no output format change.
- Android JNI exports keep the same names as `dev.fmnr.hub.OvertoneNative` (`enhanceFile` / `version`).

## Measurements (Windows, Core Ultra 7 270K Plus, 24 threads, 16 GB)

| Input | Model | Time | Peak RSS |
|---|---|---|---|
| 0.5 s 2 steps | base | 1.67–1.79 s | — |
| 8 s (4 chunks) | base | 27.0–27.4 s | 2.72 GB |
| 8 s (4 concurrent) | small | 10.9 s | 2.53 GB |

- Against the official reference output: base 8 s `corr 0.99043`; small 8 s `corr 0.9930`.
- Ternary lossless compression experiments were negative: without quantization, flat 5-trit +10%, bit-plane adaptive +6.27%; the best general lossless remains `xz -9e` (61.58 MB → 54.91 MB, -10.83%), so `lzma-rust2` reads `.xz` weights directly.

## Unfinished

- Native FP16/BF16 mixed-precision computation (currently only weight storage precision; compute is F32).
- Built-in decoding lacks Opus/WMA/APE.
- A single 2.72 s chunk still takes about 9–10 s; not yet real-time.