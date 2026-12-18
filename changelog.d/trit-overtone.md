### Added · trit-overtone 实验模型

- 新增独立实验 crate `crates/trit-overtone`（根 `Cargo.toml` 已 exclude，不进入三进制工作区）：Overtone 音频修复的纯 Rust 推理移植，支持 base/small、2 步 flow matching、内置纯 Rust 编解码与 Android JNI 导出。
- 不量化：保留 f32 权重，`.xz` 权重由 `lzma-rust2` 直读；实验记录三进制无损压缩为负结果（不量化时换底膨胀）。
- 权重不随仓库分发，按主库规则存放于 `D:\KF\trit-data\overtone\`，配置模板在 `crates/trit-overtone/configs/`。