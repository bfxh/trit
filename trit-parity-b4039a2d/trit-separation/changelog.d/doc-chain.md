### Added（doc_gate：规矩 → 门 → 变异，末段也接上了）

- 前两轮接了两段：文档里的规矩必须有门（`doc_gate`），门必须有变异条目（`--gate-scope`）。但两段之间没人对账 —— 一条规矩可以指到一道**没有变异条目**的门，`doc_gate` 照算它「已落地」，可那道门自己从没被抓过，背书是空的。
- 改：`doc_gate` 新增链检查 `chain_measure` —— 扫每个含规矩句的区块，取出它点的 `scripts/*.py|*.sh`，凡指到「变异登记表里没有 `pkg`」的门就记一笔。台账 `scripts/doc_chain_baseline.json`，与主台账同一套 `只许减少` 规则，`--reseed` 一起重播、`--update` 一起拒收变大。`lean/` 不在此列：那一路由 Lean 自己的 CI 证明。
- 真数：**476 条义务不变**；压在没变异条目的门上的 **10 条 / 8 份**（`VERIFICATION.md` 2、`SECURITY-RE.md` 2，`CI-CD.md` / `CREUSOT.md` / `DATASETS.md` / `PWAUDIT-READINGS.md` / `PWAUDIT.md` / `S-PLUS-TASK-TEMPLATE.md` 各 1）—— 全部冻结，之后只许减少。
- 反证：self-test 26 → **34** 条（空台账时指到没条目的门 ⇒ 红；`chain_measure` 真去查登记表；登记后归零；重播后冻结成绿；新增一条压在没条目门上 ⇒ 红）。
- 变异：12 → **14** 条，2/2 caught。第一轮「规矩指到没条目的门也照算落地」是 **SURVIVED** —— 我的用例只覆盖了「有欠账 ⇒ 红」，没覆盖「补齐后必须归零」，`--reseed` 又把欠账冻成基线，于是把「查不查表」这个区别吃掉了。补一条 `chain_measure == {}` 才抓住。第三次栽在「夹具比被测代码更值得怀疑」上。
