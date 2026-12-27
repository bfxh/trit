### Changed（构建：其余重链接工具 bin 改为按 feature 门控）

- 四个 crate 的 5 个工具/实验 bin 加 `required-features`：`trit-train` 的 `train-bench` / `shape_bench`（`bench-tools`）、`trit-codec` 的 `codec_verify`（`verify-tools`）、`trit-parts` 的 `parts-depth-unet`（`train-tools`）、`trit-texture` 的 `gguf-to-mod`（`gguf-tools`）。默认 `cargo build --workspace` 少 5 个 bin 链接单元（36→31，编译单元 245→240）。
- CI 的 clippy / nextest / MSRV test 与 `scripts/dev.py` 在作用域包含对应 crate 或全量时显式转发工具 feature，保留 `codec_verify` 的 10 条 bin 内单测；CI 三进制专项复核 step 与 README / 复算文档命令同步补 feature。
