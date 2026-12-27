### Added（UNSAT 证明证书与独立复核）

- `trit-sat` 新增 `cert` 模块：`Cnf`、`DratProof`、`UnsatCertificate` 与独立检查器
  `verify_drat`。检查器不调用 SAT 求解器，只按 RUP/RAT 与根层单位传播逐步复算 DRAT，
  支持添加/删除步骤、空子句验收、步数/子句长度/字面量预算与越界变量拒绝。
- `equivalent_symbolic_certified` 用 varisat 产出 DRAT 证明，只有证书通过独立复算才返回
  “等价”；不等价时返回反例。`trit-sat` 的编码器拆到 `encoder.rs`，`symbolic.rs` 原公开
  API 不变。
- `trit-ir` 新增 `oracle::equivalent` 返回带 UNSAT 证书的判定；`passes::verify` 的 SAT
  复核切到证书路径，仍与 `trit-bdd`、有界全枚举组成三重复核。
- 测试覆盖 RUP/RAT 正例、删除步骤、伪造/篡改证书拒绝、预算限制、CNF 越界拒绝、IR 证书
  复算与带证书 pipeline；模块预算台账同步登记新文件并收紧 `symbolic.rs` / `passes.rs`。
