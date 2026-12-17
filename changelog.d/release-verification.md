### Added（发布前校验：tag 签名 + 发布资产）

- 新增 `scripts/release_verify.py`：`tagname` 校验 `vX.Y.Z[-pre]` 基版本；
  `tag` 经 GitHub API 校验签名（轻量/未签名默认判红，`--expect-commit` 绑定提交）；
  `assets` 要求 `SHA256SUMS` 恰好覆盖目录且逐字节一致。
- `release.yml`：`guard` 跑 `release_verify --self-test` 并用 `tagname` 校验版本（支持 `vX.Y.Z-rc.N`
  预发布，自动标 `prerelease`）；`assemble` 生成清单后 `sha256sum -c`；`release` 发布前硬校验
  tag 签名与组装资产。
- 自测 29/29；补 `scripts/mutants/scripts__release_verify.py.json` 一条真实变异。
