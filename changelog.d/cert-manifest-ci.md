### Added（CI 用清单复核证书）

- 新增 `scripts/cert_manifest_gate.py`：在 `ci.yml` 的测试 job 里生成 3 份 IR 证书（kleene /
  lukasiewicz / bochvar）与 2 份 prove 证书（整数恒等 / 模 7），写成两份带注释的清单，
  再从仓库根按 `--manifest` 复核——相对路径按清单所在目录解析，与工作目录无关。
- 篡改一份 IR 证书的一位真值、一份 prove 证书的一个系数，整批必须退出 1 并点名那一份；
  重复条目与空清单必须被拒，清单自身的错误不被算成证书失败。
- 类型覆盖：一份清单同时复核 IR 证书与 prove 证书；JSON 汇总里 `manifest` 字段被校验为清单路径。
- 顺带修正 README 与 `changelog.d/cert-manifest.md` 的用法笔误：prove 的清单入口是
  `trit prove --manifest <FILE>`，不带也不允许带 `--check`（清单本身就是复核入口）。
- 单份 / 批量 / 清单的判定仍在 `tests/cert_*_cmd.rs`；这一步只补「换目录、真二进制、真文件」
  这一层，三平台都跑。
