### Lean 证明三件套强制门：正向 + 反例 + 加固后，缺一即红

新增 `scripts/lean_proof_triple.py` 并接入 `.github/workflows/lean.yml`：

- 新证明模块必须在文件内用 `-- @proof-triple positive/negative/hardened: <定理名>`
  登记三条**不同**的同文件 `theorem`/`lemma`；缺一条、复用同一定理、指向不存在
  定理，或 negative 命题不含 `¬`/`∃`/`False`/`≠` 反例形状，均判红；
- 生成物（`*Source.lean` 与自动生成数据文件）跳过；历史模块冻结在
  `scripts/lean_proof_triple_baseline.json` 豁免且只许变短，新文件不得入表；
- PR 模式用 `--base FETCH_HEAD` 检查历史文件新增的 `theorem`/`lemma`，新增即须补齐
  三件套；脚本自测 8/8（正例 + 缺项/伪造/别名/不存在目标/基线豁免等反证）。

文档同步 `lean/README.md` §6.26 与 `CONTRIBUTING.md` 门禁表 / 代码约定。

门禁自身可证伪：`scripts/mutants/scripts__lean_proof_triple.py.json` 登记了
3 条变异（缺标记空转、反例形状不检查、三件套允许复用），均被 `--self-test` 杀死；
`scripts/self_update.py` 将本门登记为 `GATE_EXEMPT`（理由同 `lean_axioms.py`：
判据带载荷自己的历史基线，审副本会被判定者覆盖）。
