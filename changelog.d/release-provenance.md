### Changed（发布链路：产物 OIDC provenance 与发布门禁）

- `.github/workflows/release.yml`：`build` 作业在打包后对 `dist/<archive>` 生成 GitHub OIDC SLSA provenance（`actions/attest-build-provenance` v4，固定 SHA）；`release` 作业对最终 `SHA256SUMS` 生成 provenance；两处都显式声明 `id-token: write` 与 `attestations: write`，不引入任何长期签名密钥。
- `scripts/ci_integrity.py`：`release_gate_violations` 新增 provenance 门——`build`/`release` 作业缺 attestation、缺 subject 路径或缺 OIDC/attestations 权限都会判红；自测 57 → 60。
- `README.md`：预编译产物一节写明 provenance 与 `gh attestation verify ... --repo bfxh/trit` 验证命令。
- `changelog.d/release-provenance.md`。
