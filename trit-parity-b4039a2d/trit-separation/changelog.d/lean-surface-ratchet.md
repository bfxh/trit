### Fixed（Lean 义务面单调性闸：只许扩大，不许缩水）

- 缺口：`scripts/lean_scope.py --verify` 只审当前自洽 —— 删一条 `lean-scope` pattern、把未证明面文件移出两张清单、或把 crate 表态从 `proven` 改成 `pending` / `none`，当前清单仍互相一致，义务面已经静默归零。
- `scripts/ratchet_guard.py` 新增 `lean_surface_audit`（相对 `--base` 提交）：base 证明域命中的 tracked 文件仍存在却不再被当前 `lean-scope` 命中 ⇒ `lean-scope-shrunk`；base 未证明面文件被移出 `lean-scope` 与 `lean-pending` 两张清单 ⇒ `lean-pending-shrunk`（搬进 scope 算升级放行）；crate 表态 `proven → pending → none` 降级 ⇒ `lean-crate-downgraded`；删表态表 ⇒ `lean-crates-missing`；git ls-tree/ls-files 失败 fail-closed。
- CI `docs gates` job 里既有的 `ratchet_guard --base "$BASE_SHA"` 步骤直接覆盖该闸（`docs gates` 已是必需检查）。
- 变异登记：`scripts__ratchet_guard.py.json` 8 → 12 条（12/12 caught），自测 38 → 43 条。
