### Added（IR 锚点从「真值一致」扩到「节点表一致」）

- `crates/trit-ir/src/skeleton.rs`：把证书的节点表压成一行 `var:a;const:2;and:0,1`，
  只做文本级读取，语义校验仍归 `cert::check`。
- `examples/ir_vectors.rs` 与 `lean/scripts/ir_vectors.lean` 都多打一列；Lean 那列是从
  **解析后的 `Cert` 结构**重排的，不是抄原文——两侧对「哪一行是哪个算子、子节点是谁」
  理解不同就会红。
- 反证实测：把 Lean 的 `Op.name` 里 `xor` 改成 `"and"`，20 份证书的真值串全部仍然一致，
  但节点表列立刻对不上（`期望 var:a;var:b;xor:0,1` / `实际 var:a;var:b;and:0,1`），rc=1；
  还原后复绿。这正是旧锚点的盲区：算子解析漂移但真值恰好相同。
- 闸门代价不变：`ir_align.py --self-test` 仍 6 条；`module_budget` 新登记一个 30 行文件。
