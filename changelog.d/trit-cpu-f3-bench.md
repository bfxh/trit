### Added（`trit-ops`：Golay 伴随式 6+5 分块查表与加权 F₃ 线性式 CPU 基准）

- `crates/trit-ops/src/golay.rs` 的 `Golay11::syndrome` 改为 6+5 trit 分块查表 + 5 路 F₃ 双平面加法 + 1024 项打包表，实现在 `crates/trit-ops/src/golay_syn.rs`；`Golay11::new()` 一次性建表，`3¹¹=177,147` 全空间单测与基准断言逐一比对旧标量参考。
- 新增 `crates/trit-ops/benches/f3_linear.rs`（已注册到 `Cargo.toml`）：同输入同输出对照旧标量加权线性式、分块查表、独立位平面 `popcount`、预打包 kernel，以及流式 mod-3 的标量 / 预打包位平面 / 现场打包 / 2-bit 打包 / 字节 LUT 路径。
- 2026-12-21 本机读数（Windows 11、Intel Core Ultra 7 270K Plus、rustc 1.100.1）：Golay 伴随式旧标量 41.15 ns/次 → 现 `Golay11::syndrome` 5.63 ns/次（7.31×）；流式 `n=2²⁰` 预打包位平面 4.46×、2-bit 字节 LUT 3.04×，但从 `&[Trit]` 现场重打包只有 0.14–0.15× 的负结果。
- 记录与边界见 `docs/research/TRIT-CPU.md`；只主张这两个负载在二进制 CPU 上的实测读数，不把查询模型分离外推成 CPU 普遍优势。
