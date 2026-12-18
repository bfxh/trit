# CI/CD 与发布流程

> 状态：已落地（2026-11-23，质量门入口见 `scripts/agent_quality_gate.py`）。本文只描述**开发侧质量门与发布链**，不是用户手册。
> 相关：[WORK-BENCH.md](WORK-BENCH.md)（工作任务基准）、[CMD-DRIVER.md](CMD-DRIVER.md)
> （PTC 命令行降错）、[WORKTREES.md](WORKTREES.md)（发布 preflight 的 worktree 口径）。

## 1. 两层边界：开发内部 vs 用户交付

| 层 | 内容 | 谁能看到 | 是否进入 release assets |
|---|---|---|---|
| 开发内部 | `work_bench` / `cmd_driver` 命令、自测细节、错误分类、PTC receipt、CI job 名、fixture 路径、内部日志 | 仓库维护者、CI 运行页 | **否** |
| 用户交付 | `trit` 三平台二进制归档、`SHA256SUMS`、GitHub Release 说明、用户文档 | 最终用户 | **是** |

硬规则：

- 发布资产只允许 `trit-linux-x86_64.tar.gz`、`trit-windows-x86_64.zip`、
  `trit-macos-aarch64.tar.gz` 与 `SHA256SUMS`；`release.yml` 用 `pattern: trit-*`
  下载构建产物，`agent-quality-evidence` 不在该模式内。
- `agent-quality` 的 gate JSON、`ptc-receipt.json`、`work-bench-report.json` 只作为
  CI artifact 保留 7 天，供维护者排障；不写进 Release，不贴进用户 release notes。
- Release 说明由 GitHub 生成，面向用户；其中不含内部 job 名、命令行参数、receipt 路径
  或测试夹具。需要解释质量时，只写“质量门通过”这类结论。
- `release.yml` 发布前用 `scripts/release_verify.py` 硬校验：`tag` 必须经 GitHub API
  验证为已签名且指向当前提交，`assets --dir dist` 要求 `SHA256SUMS` 与发布文件逐字节一致
  且无漏列/多列，`provenance --dir dist` 对目录里每个文件（含 `SHA256SUMS`）调
  `gh attestation verify`，绑定仓库、release workflow、tag ref、提交摘要与 GitHub 托管
  runner，任一文件缺有效 SLSA provenance v1 即拒绝发布；离线验签可用
  `provenance-bundles` 逐文件落 bundle + `provenance-root` 导出 trusted root，再给
  `provenance` 加 `--bundle-dir/--trusted-root` 只读本地 bundle 校验；`assemble` 生成清单后也会
  `sha256sum -c` 自检（非 tag 演练同样跑）。

## 2. Workflow 分工

| 工作流 | 触发 | 作用 | 是否用户可见 |
|---|---|---|---|
| `ci.yml` | push / PR | Rust fmt、clippy、test、registry、preflight self-test、hazard、package、wasm 等仓库级检查 | 否 |
| `agent-quality.yml` | PR 到 `main` 且触及 work-bench / cmd-driver / selftest / 夹具；手动 dispatch | 在 Ubuntu + Windows 跑 `agent_quality_gate.py`，保留 receipt 与报告 | 否 |
| `release.yml` | push tag `v*`；手动 dispatch | `guard` 校验 tag 与 `trit-cli` 版本一致（允许 `-rc.N` 等预发布后缀，发布时标 prerelease）→ `agent-quality` 质量门 → 三平台 build/test/smoke/打包 → 生成校验和并发布 | 只发布资产与说明 |

`agent-quality.yml` 用路径过滤而不是全量触发：它依赖 `openpyxl` 安装，且只在
work-bench / PTC 相关文件变化时才需要重跑。全仓库 Rust 测试仍由 `ci.yml` 的
`check` 与 `release.yml` 的 host test 覆盖；证书流水线（生成 → 清单 → 按清单复核 → 篡改必须红）由 `scripts/cert_manifest_gate.py` 在同一 job 里跑。

## 3. 统一质量门

本地与 CI 使用同一条命令：

```bash
python scripts/agent_quality_gate.py --out target/agent-quality/agent-quality-gate.json
```

它做两件事，不另造评分层：

1. `python tools/cmd_driver.py -SelfTest`；
2. `python tools/cmd_driver.py -Plan testdata/work-bench/ptc-plan.json -Out <out>/ptc-receipt.json`。

第二步的 PTC plan 覆盖：

- `preflight`：Python + `openpyxl` 可用；
- `work_bench.py -SelfTest`：182/182；
- `work_bench.py -Run`：20 任务、81/81 reference、20/20 negative；
- `work_bench.py -Run -Repeat 2`：重复稳定。

门只看 receipt 与两份 work-bench report：

| 判据 | 通过线 |
|---|---|
| `cmd_driver -SelfTest` | 34/34 |
| PTC steps | 4/4 执行、4/4 通过、0 失败 |
| PTC verification | 13/13 |
| PTC retries / error_classes | 0 / 空 |
| work-bench reference | 81/81 |
| work-bench negative | 20/20 |
| repeat | `repeat_all_ok=true`，`metrics.failed=0` |

任一条不满足，`agent_quality_gate.py` 返回 1，`release.yml` 的 `build` 不会启动。
门自身的输出是 `trit-agent-quality-gate/v1` JSON；`developer_only: true` 明确标记它
不是用户交付物。

## 4. 发布流程

### 4.1 发布前（本地，规范 worktree）

```bash
python scripts/release_preflight.py \
  --out target/release-manifest.json \
  --artifact target/release/trit-build
python scripts/release.py check
```

`release_preflight.py` 默认要求：git 顶层、origin `bfxh/trit`、分支 `main` 或
`release/*`、工作区 clean、canonical worktree。`--allow-noncanonical` 只给 CI/发布
专用 worktree，且会写进清单；本地发布不要用它绕过 clean 检查（门禁：`scripts/release_preflight.py`）。

`release.py check` 以根 `Cargo.toml` 的 `[workspace.package] version` 为唯一版本来源，
校验最新 tag 与 CHANGELOG：当前版本必须有对应段落，或 `[Unreleased]` 非空（门禁：`scripts/release.py`）。

### 4.2 打 tag

```bash
python scripts/release.py tag --apply --push
```

不带 `--apply` / `--push` 时是 dry-run。tag 形如 `vX.Y.Z`，必须与 workspace version
一致；`release.yml` 的 `guard` 会再次用 `cargo metadata` 校验 `trit-cli` 版本（门禁：`scripts/release.py`）。

### 4.3 GitHub Release

tag push 后：

1. `guard`：先跑 `release_preflight.py --self-test`、`release.py --self-test`，以及
   `release_size.py --self-test` 与 `validate`，再用 `cargo metadata` 校验 tag 与
   `trit-cli` 版本一致；
2. `agent-quality`：质量门 34/34、81/81、20/20、4/4、13/13；
3. `build`：Linux x86_64、Windows x86_64、macOS aarch64 构建、host test、`--version`
   smoke、打包；打包后跑 `release_size.py check`，记录三平台未压缩/压缩后体积与构建耗时，
   二进制超过 `scripts/release_size_baseline.json` 的平台上限或归档超出上限 + 4 KiB 抖动容差即失败
   （体积报告 artifact 保留 7 天）；
4. `release`：只下载 `trit-*`，生成 `SHA256SUMS`，上传 Release assets。

手动 `workflow_dispatch` 可以跑质量门和构建，但 `release` job 有
`if: startsWith(github.ref, 'refs/tags/v')`，不会在分支上误发布。

## 5. 用户侧能看到什么

- Release 页面的三平台归档与 `SHA256SUMS`；
- GitHub 生成的 release notes；其中不应包含内部 job / receipt / 命令行细节；
- 用户文档中的安装、校验和与版本说明。

用户侧**看不到**：

- `agent-quality-gate.json`、`ptc-receipt.json`、`work-bench-report.json`；
- CI job 名、错误分类、self-test 明细、fixture 路径；
- 本地 `target/`、`artifacts/` 或 runner 临时目录。

发布说明只写用户能行动的信息：

```markdown
## trit vX.Y.Z

### 用户可见变更
- ……

### 升级与兼容性
- ……

### 校验
- 下载 `SHA256SUMS`，校验三平台归档。
```

这里不写“哪个 CI job 红了又绿”“用了什么 receipt 路径”“错误分类怎么分”；
这些属于维护者排障信息，留在 CI 运行页或 engineering 文档。

## 6. CI 预算与并发

`scripts/ci_budget.py --offline` 是静态门：

- 每个 workflow 必须有 workflow 级 `concurrency`（门禁：`scripts/ci_budget.py`）；
- 每个含 `runs-on` 的 job 必须有 `timeout-minutes`（门禁：`scripts/ci_budget.py`）；
- 默认 job 预算 30 分钟；超过必须在 `.github/ci-budget.txt` 登记理由（门禁：`scripts/ci_budget.py`）；
- `concurrency.cancel-in-progress: false` 只警告。

新增的 `agent-quality.yml` 与 `release.yml#agent-quality` 均为 10 分钟，不需要预算
豁免。`release.yml` 的 workflow 级 `concurrency` 保持 `cancel-in-progress: false`，
避免发布途中被新 tag 取消。

## 7. 排障

| 现象 | 先看 |
|---|---|
| `agent-quality` 红 | gate JSON 的 `reasons`、`artifacts`；再看 `ptc-receipt.json` 的 `steps[].status` 与 `error_class` |
| work-bench 负例未抓住 | `work-bench-report.json` 的 `negative.failures`；参考产物不是修绿入口 |
| XLSX 任务失败 | preflight 是否报 `openpyxl` 缺失；CI 固定 `openpyxl==3.1.5` |
| `release` 没有发布 | 是否 tag 触发；`guard` 是否版本不一致；`build` 是否被 `agent-quality` 拦住 |
| Release 出现内部文件 | 检查 `download-artifact` 的 `pattern` 是否仍为 `trit-*`（`*` 会把内部文件带进来） |
| `mutation` PREFLIGHT 报“锚点出现 0 次” | 函数被拆分/移动；用 `rg -n '<old 锚点片段>' scripts/mutants/*.json` 找到条目，把 `file` 同步到新文件，再 `python scripts/mutation_check.py --pkg <crate> --only '<名字>'` 复跑该条 |
| 门报 `UNREGISTERED CHANGED FILES` | 改动的 `crates/<pkg>/src/**` 文件在登记表里 0 条，且这次 `--files` 选中 0 条 ⇒ 判红：补登记（锚点 + 对应测试名），或确认纯转发/无判决面后进 `EXEMPT`。同一批里还有别的条目在跑时只点名提醒、不判红；`tests/benches/examples` 改动与删除型 PR 的已删文件不逼登记 |
| 变异复跑报“存活 1”，但那条规则看着明明生效 | 多半是断言只判了返回值：同一个 rc 往往有好几条路能到（例如发版拒绝既可能是版本不符，也可能是没配密钥）。把断言改成「rc + 拒绝原因文案」，缺陷才会真咬住 |
| 门复跑期间别的校验读数飘忽（同一行一会儿绿一会儿红） | `mutation_check.py` 逐条就地改工作树再还原，`scripts/.mutation-check.lock/` 只挡门与门并发、不挡观察者。复跑要独占工作树；跑完确认锁已释放，再复测受影响的那几条 |
| 变异报 `LOCK-WAIT` / `BASELINE LOCK-WAIT` | 另一个门或编译占着 target 目录锁：cargo 打出 `Blocking waiting for file lock` 后，门最多再等 `MUTANT_LOCK_GRACE_SECS`（默认 120 秒）就杀整棵树并判红——这是「没结论」，既不算抓住也不算存活。等锁释放重跑；并发实例请给每个工人独立的 `CARGO_TARGET_DIR` |
| 变异条目声明了 `target`/`targets` 却报 `BASELINE NO TESTS` | 声明的 target 里 filter 没匹配到任何测试（例如 `test:wire` 写错、或 filter 改名）；多个 target 会逐个跑基线，任意一个 0 条就判红。门按 fail-closed 判红：0 个测试既不能算基线绿，也不能算变异存活。核对 `target` 写法（`lib` / `test:<名>` / `bin:<名>`，存在性按 `Cargo.toml` 的 `[[test]]`/`[[bin]]` path 认）与 `filter` |
| 门「跑完没有」看不出来（后台管道报 exit 0，实际还在跑或被打断） | `scripts/.mutation-check.lock/progress` 里是 `N/总数 <变异名>`；接管陈旧锁时门会自己念出来（一条没开始 / 打断在中途 / 跑完却没回收锁 / 读数不认识四种话术）。输出末尾的「收尾自证：N 个被改过的文件全部回到开工原样」是另一格：没回到原样会点名文件并判红 |
| 本机全绿、CI 只有某一个 OS 红 | 先怀疑并发夹具而不是平台：同一二进制里的测试是并发线程，按 pid 分的临时目录里再共用同名文件就会互相截断（`#1053` 的 `io_atomic` 两条测试正是这样在 Linux 读到空文件）。夹具按测试名分目录，别用 `--test-threads=1` 把窗口藏起来 |
| PR 全绿但 `mergeStateStatus=BLOCKED` | 对照 `gh api repos/<owner>/<repo>/branches/main/protection/required_status_checks`；改 MSRV 或 job 名后必须同步分支保护的 `required_status_checks`（门禁：`scripts/ci_integrity.py --remote`） |
| 本机想并行跑门、又不想手开四个终端 | `python scripts/mutation_check.py --parallel 4 --pkg <目标>`：按同一套 crc32 分片开 4 棵临时检出（`git worktree add --detach`，共享对象库、各带自己的锁），跑完按**全表**逐条对账；`--parallel` 与 `--shard` 同给 rc2；红时分片日志留档在 `.agent/logs/mutation-parallel-<时间>/`。**这是本机口径，CI 仍按矩阵分片 + 聚合 job 收口** |

## 8. 未落地 / 边界

- 分支保护与 required checks 是 GitHub 仓库设置，不在本仓库文件里；本文只保证
  workflow 名称与触发条件可供配置。改 `MSRV (1.xx)` 这类 job 名时，必须同时更新
  GitHub 分支保护的 required check 上下文，否则检查全绿但 PR 仍会 `BLOCKED`（门禁：`scripts/ci_integrity.py`）。
- workflow 里所有外部 Actions 引用都必须固定到 40 位 commit SHA（本地 `./` action 除外）；
  `scripts/ci_integrity.py` 会拒绝 `@v4` / `@nightly` 这类可移动 tag/branch，因为上游改一次
  ref 就会把未审过的代码带进 runner。注意 tag 保护（尤其是谁能创建/移动 `refs/tags/v*`）
  仍属 GitHub 侧设置，`ci_integrity.py --remote` 目前只对账 `main` 的 required status checks。
- 当前质量门矩阵是 Ubuntu + Windows；macOS 由 `release.yml#build` 的构建、host test
  与 smoke 覆盖，未单独跑 Python 质量门。
- 已生成并验收 OIDC SLSA provenance v1（三平台归档与 `SHA256SUMS` 各自有 attestation，
  发布前由 `release_verify.py provenance` 逐个校验；离线可用 `provenance-bundles` 落盘的
  bundle 与 `provenance-root` 导出的 trusted root 走 `--bundle-dir/--trusted-root` 校验）；
  仍未做制品独立签名或可重复构建声明。
- `ci_budget.py --offline` 只做静态预算检查，不代替真实 runner 的耗时观测。

## 9. 预发布演练与回滚

- 受控预发布用带后缀的签名 tag（例如 `v0.12.0-rc.1`）：基版本与 `trit-cli` 版本一致，
  `release.yml` 会把它发布为 GitHub prerelease；发布前仍硬校验 tag 签名、`SHA256SUMS`
  与 provenance attestation。
- 一键回滚：`gh release delete <tag> --yes --cleanup-tag` 同时删除 GitHub Release 与远端 tag；
  再 `git tag -d <tag>` 清本地 tag。回滚后再次推送同 tag 会重新走完整发布链。
