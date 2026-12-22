### 引擎语义安全包纳入打包器：11 项覆盖、0 pending

- 新增纯规格 `lean/TritFormal/Spec/PackRowSpec.lean`（`setWord` / `zeroPlane` / `packRowAux` / `packRow` / `PackRowRefines`）与证明 `lean/TritFormal/PackRowRefines.lean`：把 `trit-ops::pack::pack_row` 的双导轨 64 位位平面打包建模为 `railAux`，证明逐下标置位（`railAux_set`）、无额外置位（`railAux_closed`）与 `bpr` 外清零（`railAux_beyond`），收束为主定理 `packRow_refines`，并加正例 `packRow_neg_only_pos_zero` 与反例 `packRow_pos_ne_neg`。
- 规格反向变异扩到 16 条（新增 `packrow-spec-pos-set-wrong-rail`、`packrow-proof-wrong-rail`）；公理审计扩到 11 个证明模块（`PackRowRefines` 仅继承 `Classical.choice`）。
- 覆盖矩阵新增 `trit-ops::pack::pack_row` 覆盖项，`required_source_paths` 纳入 `crates/trit-ops/src/pack.rs`，保持 0 pending；矩阵基线、证明覆盖矩阵文档、`VERIFICATION.md` §7 与 `LEAN.md` / `README.md` 同步更新。
