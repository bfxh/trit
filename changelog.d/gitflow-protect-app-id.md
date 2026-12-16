### Fixed（`gitflow branch protect --apply` 保住 App 绑定）

- 缺口：`build_protection_body` 推分支保护时只送 `required_status_checks.contexts`，不送 `checks`；PUT 是整份替换，会把服务端 38 条必需检查原本绑定的 GitHub Actions `app_id=15368` 洗掉（任何 App 都能报同名 status）。写后复核也只比 `contexts` 名字，看不出绑定漂移。
- `build_protection_body` 改送 `checks`（已有上下文沿用原 `app_id`，新门绑定 Actions App `15368`），且不同时送 `contexts`/`checks`（实测两者并送被 GitHub oneOf 校验整份 422）；`apply_required_checks` 写后复核同时核对 `contexts` 与每个 `checks` 的 `app_id`，漂移判红。
- 自测 391 条全过；变异 `scripts__gitflow.py.json` 227 → 232 条，新增 5 条均 caught。已对 `bfxh/trit:main` 实跑 `branch protect --apply` 验证写回成功且 38 条 `app_id` 仍全为 `15368`。
