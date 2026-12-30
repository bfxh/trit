### Added（STS 真实 Transformer 前向跨 backbone 末层验证，探索性）

- 新增 `scripts/sts_real_cross_backbone.py`（§30 预注册、导出、评估与汇总）：对 `all-MiniLM-L12-v2`（mean pooling，`T_real=0.87`）与 `BAAI/bge-small-en-v1.5`（CLS pooling，`T_real=0.91`）的 layer 11 query 复用 §27 冻结 block/lowrank 学生协议（10 seeds），真实 layer 11 block 前向评估 STS16/STS14/STS15；`tail_vs_full_max_abs_diff=0.0`。
- 结果：末层负效应跨 backbone 复现。L12：STS16 block/lowrank Δwrong −2.2/−2.8（均 p≤0.0039，lowrank 0/1/9），STS14 −11.9/−17.1，STS15 −12.3/−7.9（其余均 0/0/10）；BGE：STS16 −5.8/−4.8，STS14 −6.7/−2.5（lowrank 2/1/7，p=0.1797），STS15 −8.0/−7.8；12 组中 11 组 10/10 退化，且 fixed 0.5 全负。学生端 fixed 0.5 仍 10/10 大幅改善（L12 +468.5/+468.8，BGE +171.9/+180.5），再次不能代理真实前向收益。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§30/§30.1/§30.2）与 `docs/README.md`。
