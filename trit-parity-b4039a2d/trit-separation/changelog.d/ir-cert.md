### Added（IR 证书：`trit ir cert` / `trit ir check`）

- `trit_ir::cert`：把有序 arena 的节点表、根下标、变量表与 `3^n` 真值串写成一份行式文本证书；
  节点行只认 `const` / `var` / `not` / `and` / `or` / `xor` / `implies` / `equiv`。
- `cert::check` 重建 DAG、校验 arena 不变量（子节点下标小于本节点、根是最后一个）、
  核对变量表与 DAG 一致，再重算真值表逐位比对；任何一位不符即判红，变量数超过 8 直接拒绝，不抽样。
- CLI 新增 `trit ir cert "<表达式>" [-o 文件]` 与 `trit ir check <文件>`（`--json` 可机器读，失败退出码 1）。
- `trit-cli` 首次依赖 `trit-ir`（prod → algo 向下依赖，`layers` 无例外）。
- 测试 5 条：往返复核、改一位被拒、自引用节点被拒、变量表不符被拒、9 变量拒绝。
