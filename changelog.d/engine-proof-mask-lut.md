### 引擎语义安全包纳入查表构造：12 项覆盖、0 pending

- 新增纯规格 `lean/TritFormal/Spec/MaskLutSpec.lean`（`bitAt` / `lutEntry` / `MaskLutRefines`）与证明 `lean/TritFormal/MaskLutRefines.lean`：把 `trit-ops::simd::MASK_LUT` 的 `build_mask_lut` 两层循环建模成 `fillRow` / `fillTable`，证明 256×8 表逐项等于 `(b >> k) & 1` 的 `-1` / `0` 且表外为零，收束为主定理 `maskLut_refines`；三件套为正例 `maskLut_low_bit_is_neg`、反例 `maskLut_bit_order_matters`、加固 `maskLut_refines`。
- 规格反向变异扩到 18 条（新增 `mask-lut-spec-invert-polarity`、`mask-lut-proof-wrong-rows`）；公理审计扩到 12 个证明模块（`MaskLutRefines` 仅继承 `Classical.choice`）。
- 覆盖矩阵新增 `trit-ops::simd::MASK_LUT` 覆盖项，`required_source_paths` 纳入 `crates/trit-ops/src/simd.rs`，保持 0 pending；矩阵基线、证明覆盖矩阵文档、`VERIFICATION.md` §7 与 `LEAN.md` / `README.md` 同步更新。
