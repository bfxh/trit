# trit-overtone

Overtone 音频修复模型的纯 Rust 推理实现（48 kHz 立体声、2 步 flow matching、base/small 两档）。

## 定位与边界

- **独立实验 crate**：目录在 `crates/trit-overtone`，但通过根 `Cargo.toml` 的 `exclude` 与自带 `[workspace]` 隔离，不进入三进制核心工作区，也不被其它 crate 依赖。
- 这不是三值权重模型：保留了原始 f32 权重，不做量化（FP16/BF16 仅作为权重存储精度，当前计算仍为 F32）。它面向音频修复工具链，不是 `trit` 三进制推理底座的替代品。
- 权重不随仓库分发：模型文件较大，按主库规则放在仓库同级的 `trit-data/overtone/`（可用 `../../../trit-data/overtone/` 访问；`overtone-small.safetensors` 37.4 MB，`overtone-base.safetensors.xz` 54.9 MB）；配置模板在 `configs/`。
- 外部依赖：`candle-core/candle-nn 0.9.2`、`gemm 0.19`、`symphonia 0.5.4`（MPL-2.0，仅作为独立 crate 依赖）、`flacenc 0.5.1`、`jni 0.21`、`lzma-rust2 0.25`、`rayon`、`serde/serde_json`。

## 用法

```bash
cd crates/trit-overtone
cargo build --release
./target/release/trit-overtone <input> <output.flac|wav> \
  --weights ../../../trit-data/overtone/overtone-small.safetensors \
  --config configs/overtone-small.json --model small --steps 2 --builtin-codec
```

- 输入：WAV/FLAC/MP3/AAC/ALAC/M4A/OGG/Vorbis/MKV/AIFF/CAF/ADPCM/PCM（内置 Symphonia 解码，非 48 kHz 用 Catmull-Rom 重采样）。
- 输出：`.wav`（32-bit float）或 `.flac`（24-bit，超过 0 dBFS 会被定点限幅到 ±1.0）。
- `--jobs N` 控制并发分块数，默认自动按可用内存决定（Android 上 base 最多 1 路、small 最多 2 路）。
- `--dtype f32|f16|bf16` 只改变权重载入精度，不量化、不改输出格式。
- Android JNI 导出与 `dev.fmnr.hub.OvertoneNative` 保持同名（`enhanceFile` / `version`）。

## 实测（Windows，Core Ultra 7 270K Plus，24 线程，16 GB）

| 输入 | 模型 | 耗时 | 峰值 RSS |
|---|---|---|---|
| 0.5 s 2 步 | base | 1.67–1.79 s | — |
| 8 s（4 chunk） | base | 27.0–27.4 s | 2.72 GB |
| 8 s（4 并发） | small | 10.9 s | 2.53 GB |

- 与官方参考输出：base 8 s `corr 0.99043`；small 8 s `corr 0.9930`。
- 三进制无损压缩实验为负结果：不量化时平铺 5-trit +10%、位面自适应 +6.27%，最佳通用无损仍是 `xz -9e`（61.58 MB → 54.91 MB，-10.83%），因此采用 `lzma-rust2` 直读 `.xz` 权重。

## 未完成

- 原生 FP16/BF16 混合精度计算（目前只是权重存储精度，计算 F32）。
- 内置解码不含 Opus/WMA/APE。
- 单 chunk 2.72 s 仍需约 9–10 s，尚未实时。