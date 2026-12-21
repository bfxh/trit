### Added（`trit-core`/`trit-ops`：TriVec F₃ 线性接口与帧解码直吃打包表示）

- `crates/trit-core/src/f3.rs`（新模块）：为 `TriVec` 增加公共 F₃ 线性接口 `sum_mod3` / `dot_mod3`（约定 `False=0, True=1, Unknown=2`），`ones`/`unknowns` 双位平面直接 `popcount` 归约，不展开 `Trit`；`bulk.rs` 与既有职责面未改。
- `crates/trit-ops/src/ecc_packed.rs`（新模块）：`Golay11::decode_planes` 直接吃 11-bit 双平面（3^11 全空间与标量对照）；`PackedHamming` 用逐行双平面掩码 + `popcount` 为 H13/H41 帧路径提供双平面译码。
- `crates/trit-ops/src/frame/decode.rs`（新模块）：`decode_line` 不再走 `Trytes::to_trits()` 展开 `Vec<Trit>`，改为 `BlockReader` 直接从 tryte 码取块平面、纠错后回写 `u64` 双平面、用 91 字相位权重平面做 F₃ 框架校验并按 6 trit/字节还原负载；帧格式与纠错/判错语义不变，`frame.rs` 397→360 行。
- 新增 `crates/trit-ops/benches/packed_f3.rs`（已注册 `Cargo.toml`）：`mdd_mod3` 与 32 行 `f3_sketch`，同输入同输出对比 `TriVec` 接口、字节标量与 2-bit LUT；2026-12-22 本机三次中位：`mdd_mod3` 4.63× 标量，`f3_sketch` 5.21× 标量 / 4.38× 2-bit LUT。
- 帧解码三次中位：`G11 413 B` 10088→4671 ns（2.16×），`H13 413 B` 16978→4217 ns（4.03×），`H41 413 B` 20339→2716 ns（7.49×）；`encode_line` 未改。
- 记录与边界见 `docs/research/TRIT-PACKED-F3.md`；从 `&[Trit]` 现场重新打包的 0.14–0.15× 负结果仍保留在 `TRIT-CPU.md`，未重新包装成正收益。
