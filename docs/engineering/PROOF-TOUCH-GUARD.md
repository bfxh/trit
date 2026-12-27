# 通用证明面触碰守卫（Lean / Verus / Kani）

> 状态：已接入本地 pre-commit 与 CI `lean.yml` / `verus.yml` / `kani.yml`。
> 实现见 `scripts/proof_touch_guard.py`，分段保护清单见
> `.github/proof-touch-protected.txt`，共享开发者白名单见 `.github/proof-developers.txt`。

## 1. 目标

守卫只回答一个问题：相对基准提交，证明面**有没有被碰过**。它不评价证明改得好不好，
也不替代 Lean 编译/公理审计/证明三件套，或 Verus/Kani 验证报告门禁；它保证「没碰」有
可核验收据，「碰了」无论改动好坏都会留下追加式日志与告警，未授权时直接拦截。保护面按
`[common]` / `[lean]` / `[verus]` / `[kani]` 分段，只圈证明本体与证明门禁自身，不圈正常
开发的 Rust 实现文件。

## 2. 域与保护面

| 域 | 说明 |
|---|---|
| `lean` | `lean/**`、Lean 范围/缺口/规格清单、Lean 门禁脚本与变异/基线 JSON、`lean.yml` 等 |
| `verus` | `verus/**`、`scripts/check_k3_impl.py`、`verus.yml`、共用报告门禁 |
| `kani` | `crates/trit-core/kani/**`、`crates/trit-ops/kani/**`、`crates/trit-ir/kani/**`、`kani.yml`、共用报告门禁 |
| `common` | 守卫脚本自身、保护清单、白名单、三类证明 workflow、Verus/Kani 共用的 `scripts/verify*.py` / 报告门禁 / 跳过白名单 |

- 核验某域时使用 `[common] + 该域`；`--domain all`（默认）一次核验全部三类证明面。
- 三个 workflow 都放在 `[common]`：任一证明 CI 入口被改，其余未被改的 workflow 跑的守卫
  仍能看见并拦截，避免「只改某一域 workflow 删掉守卫步骤」造成失明。
- 每个域必须非空且包含核心锚点（`lean/**`、`verus/**`、`crates/trit-core/kani/**`），
  且 `common + 该域` 必须覆盖守卫脚本/清单/白名单三条自身路径，否则 fail-closed
  （由 `scripts/proof_touch_guard.py` 的 `load_manifest` 硬判）。
- 清单 grammar：`[section]` 分段；git 风格 glob（`**` 跨目录、`*` 不跨 `/`、`?` 单字符）；
  `#` 开头为注释；每条 pattern 必须命中至少一个 tracked 文件（`scripts/proof_touch_guard.py --verify` 检查死条目）。

## 3. 判定

| 结论 | 退出码 | 含义 |
|---|---|---|
| `UNTOUCHED` | 0 | 该域受保护面相对基准逐字节/模式一致，写未触碰收据 |
| `DEVELOPER_AUTHORIZED_TOUCH` | 0 | 白名单开发者 + 显式理由；仍记日志、写告警与 warning |
| `UNAUTHORIZED_TOUCH` | 1 | 有改动但缺开发者身份或理由；stderr/GitHub annotation/step summary 判红 |
| fail-closed | 2 | 清单读不到/缺段/缺锚点/未覆盖守卫自身、身份取不到、日志损坏等无法判定的情况 |

`--verify` 检查清单是否存在死条目、各域是否覆盖自身；它和 `--self-test` 都会在 CI 先跑。
本地/CI 默认基准是 `origin/main` 的 merge-base；`--staged` 只看 index（pre-commit 用法）。

## 4. 审计日志与告警

- 每次判定都追加到 `<git-common-dir>/proof-touch-audit.jsonl`（`--log` 可覆盖），每条记录含
  `seq`、`ts`、`verdict`、`domain`、`actor`、`base`、`head`、`changed`、`surface_digest_*`，
  以及 `prev_hash`/`payload_hash`/`entry_hash` 哈希链；旁路 `.head` 头锚记录条数与尾哈希。
- 追加前先校验全链与头锚，日志被篡改、截断或头锚不一致时拒绝追加并 fail-closed；
  `--verify-log PATH` 可独立复核。`kind` 为 `proof-touch-receipt`。
- 有触碰时另写 `<log>.alert.json`（`--alert-file` 可覆盖，`kind` 为 `proof-touch-alert`）；
  GitHub Actions 下输出 `::notice::` / `::warning::` / `::error::` 并自动追加
  `GITHUB_STEP_SUMMARY`。三个 workflow 末尾均用 `if: always()` 上传日志、头锚与告警 artifact
  （保留 30 天）。

## 5. 开发者例外

白名单身份（`.github/proof-developers.txt` 的 login 或 email）与显式理由缺一不可：

- 本地：`python -X utf8 scripts/proof_touch_guard.py --domain all --base origin/main --developer-reason "更新证明"`
  （或环境变量 `PROOF_TOUCH_DEV_REASON`，兼容旧名 `LEAN_TOUCH_DEV_REASON`）。
- CI：PR 作者在白名单且 PR 带 `proof-touch-approved` 标签（兼容旧标签
  `lean-touch-approved`），workflow 把标签转成 `PROOF_TOUCH_DEV_REASON`；actor 取 PR 作者
  （否则 `github.actor`）。
- 非白名单身份即使带理由仍判 `UNAUTHORIZED_TOUCH`；白名单身份缺理由也只按未授权处理。
  授权触碰记为 `DEVELOPER_AUTHORIZED_TOUCH` 而不是 `UNTOUCHED`，告警与日志照写。

## 6. 接入点与本地命令

- CI：`.github/workflows/lean.yml` 跑 `--domain lean`，`verus.yml` 跑 `--domain verus`，
  `kani.yml` 跑 `--domain kani`；各自 checkout 后先跑 `--self-test`、`--verify` 与主检查。
  PR 拉取 base SHA 后 `--base FETCH_HEAD`，push 用 `--base HEAD`。
- 本地：`scripts/hooks.py install` 安装的 pre-commit 在共享树/main 检查之前调用
  `scripts/proof_touch_guard.py --base HEAD --staged --quiet-clean`（默认 `--domain all`）；
  有清单却缺守卫时 fail-closed。
- 常用命令：`python -X utf8 scripts/proof_touch_guard.py --self-test`、`--verify`、
  `--domain verus --base origin/main`、`--verify-log <path>`。变异登记见
  `scripts/mutants/scripts__proof_touch_guard.py.json`，用
  `python -X utf8 scripts/mutation_check.py --pkg scripts/proof_touch_guard.py` 跑变异门。
- 兼容环境变量：`PROOF_TOUCH_ACTOR` / `PROOF_TOUCH_ACTOR_EMAIL` / `PROOF_TOUCH_DEV_REASON` /
  `PROOF_TOUCH_BASE` / `PROOF_TOUCH_LOG` / `PROOF_TOUCH_ALERT_FILE`；旧 `LEAN_TOUCH_*` 仍被读取。

## 7. 诚实边界

守卫记录/告警并让 CI 与本地 pre-commit 拦截越权触碰，但不是内核级沙箱：能完全控制工作树与
CI 的仓库管理员可以绕过仓内检查，强对抗保证靠分支保护与必需检查兜底。它也不阻止开发者
本人按第 5 节授权修改证明；其价值在于让每一次触碰都可见、可追溯、无法静默冒充未触碰。
