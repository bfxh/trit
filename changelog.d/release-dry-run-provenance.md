### Changed（非 tag 演练也跑完 `SHA256SUMS` provenance）

- `release.yml` 拆出始终运行的 `assemble` 作业：下载三平台制品、生成 `SHA256SUMS` 并做
  OIDC provenance 证明，再上传 `release-assets`；`release` 作业只在 tag 触发，负责发布。
- 这样 `workflow_dispatch` 非 tag 演练会实际执行校验清单 attest，不再把这段链路留到真发布才验证。
- `ci_integrity.py` 的发布门禁改查 `assemble`：缺 attest / 缺 subject 路径 / 缺 `id-token` 或
  `attestations` 权限 / `assemble` 只在 tag 跑 / `release` 不依赖 `assemble` 都判红；自测 62/62。
