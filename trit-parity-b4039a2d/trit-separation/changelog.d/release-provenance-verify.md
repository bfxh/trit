### Changed（发布前验收 provenance attestation）

- `scripts/release_verify.py` 新增 `provenance` 子命令：对 `dist` 下每个普通文件（含 `SHA256SUMS`）调用 `gh attestation verify`，要求签名身份属于本仓库 `release.yml`、`source-ref` 为当前 tag、`source-digest` 为当前提交、predicate 为 SLSA provenance v1 且由 GitHub 托管 runner 构建；任一文件验不过即整条判红。自测增至 43 条。
- `.github/workflows/release.yml` 的 `release` 作业新增 `Verify provenance attestations` 步骤（位于资产发布之前），并补上 `attestations: read` 权限；发布链路从“生成 attestation”升级为“发布前强制验收”。
- `scripts/ci_integrity.py` 的 release gate 新增检查：`release` 作业必须带齐 `release_verify.py provenance` 及其参数、`attestations: read` 权限，且验收步骤必须先于 `softprops/action-gh-release`；自测增至 66 条。
- `docs/engineering/CI-CD.md` 更新发布校验、边界与预发布回滚说明。
