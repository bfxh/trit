### 引擎语义安全包补齐 Railway 校验与 Tryte 编解码：14 项覆盖、0 pending

- 新增纯规格 `lean/TritFormal/Spec/RailSpec.lean` 与证明 `lean/TritFormal/RailRefines.lean`：把 `trit-ops::pack::Rail::from_planes` 的三段校验（长度一致与分配字数、双导轨逐字不重叠、尾字 `len % 64` 以上清零）建模成 `fromPlanes`，用 `hasOverlap_eq_false_iff` / `dirtyTail_eq_false_iff` 收束为 soundness+completeness 主定理 `fromPlanes_refines`；三件套为正例 `fromPlanes_accepts_clean`、反例 `fromPlanes_rejects_overlap`、加固 `fromPlanes_refines`。
- 新增纯规格 `lean/TritFormal/Spec/TrytesSpec.lean` 与证明 `lean/TritFormal/TrytesRefines.lean`：把 `Trytes::from_trits` / `Trytes::to_trits` / `Trytes::from_codes` 的每字节 5 trit 基 3 编解码（低位在前 `Σ(t_i+1)·3^i`）建模为 `encodeChunk` / `chunksOf5` / `decodeCodes`，证明编解码往返、每字节 `< 243`、`from_codes` 接受 iff 长度与范围校验；三件套为正例 `trytes_code_is_base3`、反例 `trytes_rejects_out_of_range_code`、加固 `trytes_refines`。
- 规格反向变异扩到 22 条（新增 `rail-spec-no-overlap-true`、`rail-proof-wrong-overlap`、`trytes-spec-states-242`、`trytes-proof-wrong-length`）；公理审计扩到 14 个证明模块（`RailRefines` / `TrytesRefines` 仅继承 `Classical.choice`）。
- 覆盖矩阵新增 `trit-ops::pack::Rail::from_planes` 与 `trit-ops::pack::Trytes` 覆盖项，保持 0 pending；矩阵基线、证明覆盖矩阵文档、`VERIFICATION.md` §4.1.2 / §7 与 `LEAN.md` / `README.md` 同步更新。
