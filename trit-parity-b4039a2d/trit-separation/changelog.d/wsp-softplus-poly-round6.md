### Added（wspace：repair softplus 去 libm、工程债收尾与第六轮红队 R29）

- `repair/softplus.rs` 改为纯 f32 三段 Horner 多项式（`|x| ≤ 20`；`> 20` 直通、NaN 规范 quiet NaN、`< -20` 取 0），移除 `libm` 依赖，`Cargo.toml` / `Cargo.lock` 同步删除；`repair::softplus_reference` 供向量生成器复用。
- `WSPRepairCore.lean` 重写为 `isLtNegTwenty` / `horner` / `softplusBits` 与 `WSPRepairCore` 逐位向量（新增边界用例），`RepairSearchVectors` 改由多项式实现生成。
- `Script::run` 原子序列遇到子步骤 `Err` 时恢复入口快照（R29）；`WSPProgram.lean` 模型、定理与 `WspVectors` 向量同步更新。
- `.github/workflows/lean.yml` 的 `lean-pending.txt` 空清单改为显式 notice 分支，移除 `|| true` 临时兼容；`.github/lean-pending.txt` 压缩为空清单说明。
- `docs/security/WSP-REDTEAM-STACK.md` 记录 R29，`tests/redteam_round6.rs` 新增回归（红队测试 31 → 32）。
