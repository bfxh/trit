### Added（`trit-ops`：ECC 帧路径 checksum 预计算权重与十六进制快路径）

- `crates/trit-ops/src/frame/checksum.rs`（新模块）：把 6 路 m-序列帧校验改为编译期预计算 `728×6` 权重表 + 平衡 trit 直接累加 + 每周期一次 `rem_euclid(3)`，移除逐 trit 取模；`frame/checksum/tests.rs` 对旧标量参考做短窗全枚举与周期边界随机对照。
- `crates/trit-ops/src/frame.rs`：`hex_encode` 改为半字节查表（去掉逐字节 `format!` 分配）；`hex_decode` 走半字节快路径并对非标准输入回退旧 `from_str_radix` 语义；`frame/hex_tests.rs` 覆盖全部单字节与宽松输入。
- 新增 `crates/trit-ops/benches/frame_codec.rs`（已注册 `Cargo.toml`）：Golay11 / Hamming13 / Hamming41 × 64/413/4096/65536 B 端到端基准，每档先断言干净帧往返；三次独立运行取中位。
- 2026-12-21 本机读数（Windows 11、Intel Core Ultra 7 270K Plus、rustc 1.100.1）：`G11 413 B` `encode_line` 50.2→15.4 µs（3.26×）、`decode_line` 18.0→10.1 µs（1.78×）、合计 68.3→25.4 µs（2.68×）；只替换 checksum 的中间单轮为 encode ≈1.18× / decode ≈1.64×，hex 快路径贡献 encode 剩余部分。
- 记录与边界见 `docs/research/TRIT-FRAME.md`；不把该读数外推成“三进制 CPU 打败二进制”，通用 hex 序列化与 F3 校验增益分开记账。
