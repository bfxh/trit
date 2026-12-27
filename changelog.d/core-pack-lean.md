### trit-core 5-trit/byte 线格式 Lean 规格与 refinement

- 新增 `TritFormal.Spec.CorePackSpec` 与 `TritFormal.CorePackRefines`，为
  `crates/trit-core/src/pack.rs` 与 `pack_alloc.rs` 建模 `pack` / `unpack` /
  `unpack_canonical`、`Packed5` / `Packed5Vec`、错误枚举与 canonical padding，
  覆盖长度、非法字节、容量检查和合法往返。
- 新增矩阵条目 `trit-core-pack-wire`（矩阵 31 项、0 pending）与
  `crates/trit-core/tests/core_pack_anchor.rs` 代码级锚点；把
  `crates/trit-core/src/pack.rs` / `pack/**` 纳入 `.github/lean-scope.txt`
  并收紧 `scripts/lean_lib_baseline.json`。
- 规格反向变异扩到 57 条、choice-free 目标扩到 29 个证明模块；同步
  `docs/engineering/{LEAN,VERIFICATION,ENGINE-PROOF-MATRIX}.md` 与 `docs/README.md`。
