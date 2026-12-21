# Lean 证明面触碰守卫

> 状态：已接入本地 pre-commit 与 CI `lean.yml`。实现见 `scripts/lean_touch_guard.py`，
> 保护清单见 `.github/lean-touch-protected.txt`，开发者白名单见 `.github/lean-developers.txt`。

## 1. 目标

守卫只回答一个问题：相对基准提交，Lean 证明面**有没有被碰过**。它不评价证明改得对不对，
也不替代 `lean` 编译、公理审计或证明三件套；它保证「没碰」有可核验收据，「碰了」无论改动
好坏都会留下追加式日志与告警，未授权时直接拦截。保护面覆盖 `lean/**`、证明基准/范围清单、
`lean.yml`、证明门禁脚本与其变异/基线 JSON，不覆盖正常开发的 Rust 实现文件。

## 2. 判定

| 结论 | 退出码 | 含义 |
|---|---|---|
| `UNTOUCHED` | 0 | 受保护面相对基准逐字节/模式一致，写未触碰收据 |
| `DEVELOPER_AUTHORIZED_TOUCH` | 0 | 白名单开发者 + 显式理由；仍记日志、写告警与 warning |
| `UNAUTHORIZED_TOUCH` | 1 | 有改动但缺开发者身份或理由；stderr/GitHub annotation/step summary 判红 |
| fail-closed | 2 | 清单读不到/空表/未覆盖守卫自身、身份取不到、日志损坏等无法判定的情况 |

`--verify` 检查清单是否存在死条目、是否覆盖守卫自身；它和 `--self-test` 都会在 CI 先跑。
本地/CI 默认基准是 `origin/main` 的 merge-base；`--staged` 只看 index（pre-commit 用法）。

## 3. 审计日志与告警

- 每次判定都追加到 `<git-common-dir>/lean-touch-audit.jsonl`（`--log` 可覆盖），每条记录含
  `seq`、`ts`、`verdict`、`actor`、`base`、`head`、`changed`、`surface_digest_*`，以及
  `prev_hash`/`payload_hash`/`entry_hash` 哈希链；旁路 `.head` 头锚记录条数与尾哈希。
- 追加前先校验全链与头锚，日志被篡改、截断或头锚不一致时拒绝追加并 fail-closed；
  `--verify-log PATH` 可独立复核。
- 有触碰时另写 `<log>.alert.json`（`--alert-file` 可覆盖）；GitHub Actions 下输出
  `::notice::` / `::warning::` / `::error::` 并自动追加 `GITHUB_STEP_SUMMARY`。
  `lean.yml` 末尾用 `if: always()` 上传日志、头锚与告警 artifact（保留 30 天）。

## 4. 开发者例外

白名单身份（`.github/lean-developers.txt` 的 login 或 email）与显式理由缺一不可：

- 本地：`python -X utf8 scripts/lean_touch_guard.py --base origin/main --developer-reason "更新证明"`
  （或环境变量 `LEAN_TOUCH_DEV_REASON`）。
- CI：PR 作者在白名单且 PR 带 `lean-touch-approved` 标签，workflow 把标签转成
  `LEAN_TOUCH_DEV_REASON="PR label lean-touch-approved"`；actor 取 PR 作者（否则 `github.actor`）。
- 非白名单身份即使带理由仍判 `UNAUTHORIZED_TOUCH`；白名单身份缺理由也只按未授权处理。
  授权触碰记为 `DEVELOPER_AUTHORIZED_TOUCH` 而不是 `UNTOUCHED`，告警与日志照写。

## 5. 接入点与本地命令

- CI：`.github/workflows/lean.yml` checkout 后依次跑 `--self-test`、`--verify` 与主检查；
  PR 拉取 base SHA 后 `--base FETCH_HEAD`，push 用 `--base HEAD`。
- 本地：`scripts/hooks.py install` 安装的 pre-commit 在共享树/main 检查之前调用
  `scripts/lean_touch_guard.py --base HEAD --staged --quiet-clean`；有清单却缺守卫时 fail-closed。
- 常用命令：`python -X utf8 scripts/lean_touch_guard.py --self-test`、`--verify`、
  `--base origin/main`、`--verify-log <path>`。变异登记见
  `scripts/mutants/scripts__lean_touch_guard.py.json`，`python -X utf8 scripts/mutation_check.py --pkg scripts/lean_touch_guard.py`。

## 6. 诚实边界

守卫记录/告警并让 CI 与本地 pre-commit 拦截越权触碰，但不是内核级沙箱：能完全控制工作树与
CI 的仓库管理员可以绕过仓内检查，强对抗保证靠分支保护与必需检查兜底。它也不阻止开发者
本人按第 4 节授权修改证明；其价值在于让每一次触碰都可见、可追溯、无法静默冒充未触碰。