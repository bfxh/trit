### Fixed（self_update 的 fmt 门漏审 workspace 外的路径依赖；载荷台账倒退在审的那一步隐形）

- `scripts/self_update.py` 的 fmt 门原来只遍历根 workspace 的成员（`cargo fmt -p <包>`），**workspace 之外的路径依赖**（被 `exclude` 的 `third_party/` 之类）一个都不审：`cargo metadata --no-deps` 的 `packages` 里没有它们，而 `cargo fmt -p <非成员>` 直接报 `not a member of the workspace`。`cargo fmt --all` 却会把那些包连同它们自己 workspace 里的全部成员（含从根不可达的）一起格式化 ⇒ 本地绿、CI 的 `cargo fmt --all -- --check` 红。现在沿 `dependencies[].path` 逐层往外走，根成员用 `-p`、workspace 外的包用 `--manifest-path`；`cargo metadata` 读不到 / 输出解不开 / 计划为空一律判红。真仓实测：60 个包，与 `--all` 的文件集合各 567 个、双向零差；旧口径漏审 28 个文件。
- 新增载荷台账面：三本棘轮台账（`module_budget` / `test_surface` / `docs_hygiene` 的 `scripts/*_baseline.json`）按 git 对象与更新前逐条比，**更松**（行数上限抬高 / 预算线抬高 / 测试计数改小 / CHANGELOG 字节下限降低 / 盘符路径上限抬高，含载荷新增的键）⇒ 点名并拒绝落地（无放行旗标）；台账被删、载荷新增、JSON 或形状读不懂 ⇒ 按最坏处理。这一面必须单独判：审副本时判定者的 `scripts/` 整份盖进副本，载荷自己的台账在副本里根本不存在。`--check` 只报告不判红。
- 自测 104/104（新增嵌套 workspace 覆盖面夹具 + 台账纯函数与 7 个端到端场景）；变异门新增 7 条。
