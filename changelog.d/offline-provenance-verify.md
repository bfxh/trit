### Added（发布 provenance 离线验签）

- `scripts/release_verify.py` 新增离线验签链：`provenance-root --out FILE` 导出 `gh attestation trusted-root`；`provenance-bundles --dir DIR --repo OWNER/REPO --bundle-dir DIR` 为发布目录逐文件下载 `sha256-<digest>.jsonl` bundle；`provenance --bundle-dir DIR --trusted-root FILE` 只读本地 bundle 与 trusted root 验证，仍强制绑定 repo、release workflow、tag ref、source digest、SLSA provenance v1 与托管 runner。缺 bundle、缺参数或 `gh` 失败一律判红。自测 43 → 59。
- 新增变异条目“离线验签不传 custom trusted root”（3/3 变异全部被自测抓到）。
- 用历史预发布 run 的真实资产完成下载 bundle + 导出 trusted root + 离线逐文件验证（4/4 通过）。
- `docs/engineering/CI-CD.md` 更新离线验签用法与能力边界；仍未做制品独立签名与可重复构建声明。
