### Proof coverage for trit-ops `trit.rs` / `quant/**` / `simd/**`

- 新增 `TritSpec` / `TritRefines`：平衡三值构造、夹取、取反、乘法、饱和加、Kleene / Łukasiewicz 运算、符号分类与 `Ternary` 双射；合同拆为 `TritCoreRefines` + `TritOrderRefines`。
- 新增 `QuantScaleSpec` / `QuantScaleRefines`：`inverse_scale` 的非法 scale 优先与首个非有限输入扫描、`scale_for` 三条非零回退、`quantize` 符号/长度保持；绑定 `lean_quant_scale_anchor.rs`。
- 新增 `SimdScalarSpec` / `SimdScalarRefines`：`act::check` 对齐优先与首非有限、`quantize_act_q8` 输出形状；f16 位域分类、双导轨掩码点积、zip 点积与 Q4_0 nibble 块模型；合同拆为 `F16Refines` / `MaskDotRefines` / `Q4Refines`；绑定 `lean_simd_scalar_anchor.rs`。
- 登记引擎证明矩阵（41 项，0 pending）、反向变异（83 条）、公理审计（39 个文件）与 `.github/lean-pending.txt`（剩 11 条）；新增 3 个规格与 3 个 Rust 锚点测试文件（9 个测试）。
