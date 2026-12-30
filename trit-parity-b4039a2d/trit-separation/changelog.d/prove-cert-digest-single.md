### Fixed（`--cert-digest` 补上单模：`modn-expansion` 证书也只存一条摘要，`^114` 173 KB → 457 B）

- 上一版只有多模（`modn-multi`）识别 `--cert-digest`；单模 `--mod-n` 一个模数时这个开关被
  **静默忽略**，照旧写完整项表。`(x+y+z)^114` 单模证书 173,042 B → **457 B**（约 379 倍），
  带 `--check` 的用法完全不变。
- 新增 `modn/cert_lhs.rs`：单模证书里 `lhs` 的复核收口——声明 `tables=sha256` 就校验 64 位
  十六进制再比一条摘要，否则维持逐项比对。
- 新增 `modn/proven_text.rs`：把单模证成的文本行从 `proven.rs` 拆出去（`proven.rs` 50 → 39 行），
  给证书渲染腾出 `--cert-digest` 的位置。
- `cert_multi/digest_check.rs` 的 `declares`/`validate`/`matches` 提到 `pub(crate)`，单模与多模
  共用同一条摘要复核逻辑，`schema` 仍是 5、旧证书（1..=4）照常通过。
- 测试新增 `prove_cert_digest_single_cmd.rs`（2 条：单模摘要证书 < 512 B 且 `--check` 通过、
  改一位摘要被拒并点名模数）；变异台账跟着结构调整，新增「声明了摘要仍按表验」1 条。
