### Added（跨语言端口契约：port.json + 防半翻译门）

- 每个跨语言实现新增 `port.json`（C / Go / asm / asm-arm64 / Lean 4），按
  `interop/vectors/*.json` 逐个登记 `complete` / `partial` / `out_of_scope`；
  `partial` 必须逐条列出跳过的 vector id，`out_of_scope` 必须写原因。
- 新增 `scripts/other_languages_gate.py`（含 12 条自测）：检查每个语言目录都有 manifest、
  覆盖数与向量数及 `skipped` 对账、`ci_job` 在 `conformance.yml` 存在且引用该目录、
  README 生成表与账本一致。接入默认 CI 的 `docs-gates` 与 `conformance` 的 `ports` job。
- 根 README 与 `other-languages/README.md` 的覆盖表改为由 `port.json` 生成，修正旧文档
  只列 Go/C、把 asm 的 2 条长序列自检混进 644 条向量计数的口径；新增
  `other-languages/CONTRACT.md` 给新语言留统一槽位。
- 默认 CI 的 conformance 触发路径由四个固定语言目录改为 `other-languages/**`，新语言无需
  再改触发器。门脚本纳入 self-update 零参门清单、test surface 台账与 5 条变异自测，
  `ports` job 在 `unrequired-gates.txt` 说明为路径过滤触发。

### Fixed（Go 参考实现）

- `Unpack5` 之前只检查实际取出的字节，输入尾部多余字节 `>= 243` 会被静默放过；现按
  `interop/spec/v0.md` 检查全部输入字节并补回归测试。
