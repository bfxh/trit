### Fixed（自动流水线的两条出口对 `--cert-digest` 各说各话）

- 降级结论（`kind=modn-expansion`、单模）现在也认 `--cert-digest`：`lhs` 落「项数:sha256」、
  `tables` 写 `sha256`、不落 `rhs`。`(x+y+z)^40` 用 `--max-terms 5` 把整数路径卡住：证书
  从 38,467 B 掉到 **452 B**，`--check` 照常通过；不带开关时仍是完整表，一字未变。
- 整数展开证书（`kind=expansion`）必须落完整系数表才可复核，摘要没有意义：给开关会打
  一行「警告：整数证书必须落完整系数表，--cert-digest 已忽略」，不再像 `--int` 那样悄悄丢掉。
  `--int` 与自动流水线的整数分支共用这条提醒（`cert_note`）。
- 单模 `modn-expansion` 证书的拼装收口到 `modn/cert_build.rs::expansion`：`--mod-n`、
  自动降级两条路共用一处，免得其中一条忘认开关。
- 测试新增 `prove_cert_digest_auto_cmd.rs`（3 条：降级证书落摘要且 `--check` 通过、整数证书
  告警且表仍是对象、不带开关时降级证书仍是完整表）；变异新增「降级证书也落完整表」
  「整数证书不告警」2 条（共 69 条）。
