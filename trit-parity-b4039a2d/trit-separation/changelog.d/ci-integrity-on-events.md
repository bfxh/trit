### Fixed（`ci_integrity` 改按缩进解析 `on:` 块，不再拿全文正则判触发事件）

- 缺口：`parse_workflows` 用 `^on:[^#]*?\bmerge_group\b` 与 `^\s{2}merge_group` 判断 workflow 是否在 `merge_group` 触发 —— 某个 step 里 `run: echo merge_group`、或顶层 `env:\n  merge_group: keep` 都会让 `on_merge_group` 出错为 True，于是「必需检查没挂 merge_group 触发」这条判红会被静默放行。
- `scripts/ci_integrity.py` 新增 `trigger_events(text)`：只读顶层 `on:` 块里 2 格缩进的直接子键 / 流式 `[a, b]` / 单值 / 块序列 `- x`；遇顶层键收尾，更深缩进的同名键（事件的 branches/paths 配置）不算。
- 自测 38 → 47：`echo merge_group` 文案、`env:` 同名键、`on:` 块内更深缩进同名键、流式列表、单值、块序列、缺失 `on:`、端到端 `parse_workflows`。
- `scripts/mutants/scripts__ci_integrity.py.json` 9 → 13 条变异（13/13 caught）钉住缩进边界、遇顶层键停、流式列表、块序列四条分支。
