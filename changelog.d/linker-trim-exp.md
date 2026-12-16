### Changed（构建文档：链接器裁剪与 fat LTO 实验记录）

- `docs/engineering/BUILD-PERF.md` 新增 §10.4：记录 Windows GNU 本机、Linux/Windows MSVC/macOS 临时 CI 的链接器参数与 fat LTO 对照。`gc-sections`、`/OPT:REF,ICF`、`-dead_strip` 均已被默认链接流程覆盖，无额外收益；`rust-lld` 在 Windows GNU 上略大略慢；可选 `dist-fat` 在 Windows GNU/Linux 约省 4.4%～4.8%，不足以上升为长期维护档位，默认 `dist` 不变。
