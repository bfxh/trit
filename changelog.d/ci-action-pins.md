### Changed（CI 供应链：Actions 全部固定到 40 位 SHA）

- 补齐 `asan.yml`、`loom.yml`、`miri.yml`、`quality.yml`、`tsan.yml`、`data-pipeline.yml` 与 `ci.yml` 中剩余的 16 处可移动 Actions 引用（`@v4` / `@v2` / `@stable` / `@nightly`），全部改为 40 位 commit SHA；其中包括必需检查 `frontier design` 原先使用的 `dtolnay/rust-toolchain@stable`。
- `scripts/ci_integrity.py` 的 pin 检查从“只校验 40 位 SHA 自洽”改为“所有外部 Actions 引用必须是 40 位 commit SHA”，`@v4` / `@nightly` 等 tag/branch 直接判红；自测增至 68 条（新增可变 tag、可变 branch 反证）。
- `docs/engineering/CI-CD.md` 补记 action pin 门禁与仍属 GitHub 侧设置的 tag 保护边界。
