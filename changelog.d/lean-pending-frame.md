### Proof coverage for trit-ops `frame.rs` / `frame/**`

- 新增 `lean/TritFormal/Spec/FrameSpec.lean` 与 `lean/TritFormal/FrameRefines.lean`：覆盖 `FrameCode` tag/块参数、行头解析、6-trit 字节编码、hex 编解码、m-序列 6 路校验、补零分块、块级译码清码/单错/双错分支与帧级清码/校验拒绝/字节越界/自愈形状控制流。
- 帧层契约拆为 `FrameByteSpec` / `FrameChecksumSpec` / `FrameCodecSpec` / `FrameFlowSpec`（单结构 ≤16 字段），通过 `frame_refines` 统一 refinement，块码代数本身由 `BlockCodecSpec` 接口契约留给后续 `golay.rs` / `gf3.rs` / `ecc_packed.rs` 批次。
- 新增 `crates/trit-ops/tests/lean_frame_anchor.rs` 代码级锚点，对拍 tag/线格式长度/畸形行/hex 边界/Golay 与 Hamming 单错自愈/Golay 同块双错拒绝；登记矩阵第 47 项、2 条反向变异、choice-free TARGETS 第 45 个模块，`.github/lean-scope.txt` 纳入 `frame.rs` 与 `frame/**`，`.github/lean-pending.txt` 从 6 条降到 4 条。
