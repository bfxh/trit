### Added（前端验证 3.3：结果活区语义与上下文关联）

- `playground/index.html` 把 `#result` 升级为命名活区地标：
  `role="region" aria-label="求值结果" aria-live="polite" aria-atomic="true" aria-describedby="meta"`，
  整块结果更新进入浏览器无障碍树，并通过 `meta` 提供当前语义/行数上下文。
- 新增 `result-live-region` 场景（+105 项检查）：在真实 DOM 与 CDP 无障碍树上覆盖就绪、求值、真值表、
  解析错误（旧结果保留）、切换 Belnap 清空、Belnap 求值六个状态，校验 `live=polite`、`atomic=true`、
  `description` 跟随 `meta` 与 `status` 活区持续可用；套件 28 个场景、2758 项检查/轮。
- 新增 6 个结果活区变异（总 58 个）：缺 `aria-live`、`aria-live=off`、缺 `aria-atomic`、
  不关联 `meta`、缺可访问名称、角色改为 `group`；隔离运行后各自只失败 `result-live-region`。
- 同步更新 `docs/engineering/FRONTEND-VERIFICATION.md`、`docs/engineering/VERIFICATION.md` 与
  `docs/reference/ATLAS.md` 的指标、场景说明与边界。
