### Fixed（`--check` 拿到「判不了」的记录时说清楚它是什么）

- `prove --cert` 在判不了 / 拒证的出口也会落文件（`verdict=unknown`，没有 `certificate`）。
  此前拿这种文件去 `--check`，会按 `backend` 分派后报「未知后端 "auto"，可选 gf3 / gf2 / z /
  modn / witness」——看起来像后端名写错了，实际是根本没有证书。
- `cmd_check` 现在在分派前先看 `certificate`：缺了就报
  「这份文件不是证书：结论 unknown、原因 pre-screen-too-large；本次没有产出证书，无从复核」，
  `witness` 的 overflow 记录同样走这一条。证成、反例两类证书一字未变（`--check` 照旧复核通过）。
- 压行：`report` 里的 `println!` + 内联 `json!` 收成两行（输出逐字节不变），prove.rs 仍是 438 行。
- 测试新增 `prove_cert_check_unknown_cmd.rs`（2 条：拒证记录、witness overflow 记录）。
