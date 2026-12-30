### WSP2 编解码全链路 Lean 模型与向量对拍

- 重写 `lean/TritFormal/WSPWire.lean` 为真实 WSP2 v2/v1 布局：去掉旧 v3 / `resid` 位，`flags` 只允许 bit0（`bias_f32`），`to_wsp2` 固定写 v2；建模 `encLayer` / `decLayer` / `readFlags` / `decFile` / `toWsp2` / `decLayers`。
- 复用 `WSPPack` 的 2-bit 打包与 `WSPF32Bits` 的 f32 位判定：`scalesOk` 按 `checkScale`、`biasFOk` 按 `isFiniteb`；新增 `encLayerCheck` / `toWsp2` 的 u16 层数、u32 行列与 `bias_f32` 长度边界。
- 证明 `decLayer_encLayer`、`decLayers_flatMap`、`decFile_encFile`、`toWsp2_encFile` 与 `encFile_xorFile`（49 字节 v2 锚点）；保留并更新 `decFile_bad_checksum` / `decFile_bad_magic` / `decFile_bad_version` / `decFile_illShaped`。
- 新增 `crates/trit-wspace/examples/lean_vectors/wsp2_wire.rs`：4 条编码用例 + 30 条解码用例（v2/v1、bias_f32、补齐、坏 magic/版本/校验和、层数 0/4097、0 行/0 列、分配护栏、未知 flags、非法 scale/bias/trit、截断、尾部多余字节、跨层形状不匹配），生成 `WspVectors.lean` 的 `Wsp2WireVectors` 段与 `wire_encode_agree` / `wire_decode_agree`。
- 将 `wsp2.rs`、`wsp2/bytes.rs`、`wsp2/write.rs` 从 `.github/lean-pending.txt` 移入 `.github/lean-scope.txt`；`scripts/wsp_lean_align.py` 文档串补两个定理名；`module_budget_baseline.json` 登记新生成器，`god_object_surface.json` 登记新生成器类型并补齐分支前序条目；同步 `WSP-HANDOFF.md` 与 `lean/README.md`。
