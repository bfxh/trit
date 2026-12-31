### Added（STS 真实 Transformer 前向其他层扫描，探索性）

- 新增 `scripts/sts_real_layers.py`：对 `all-MiniLM-L6-v2` layer 0/1/5 复用 §27 冻结学生协议（block G=4,r=8 与 lowrank rank 64，10 seeds），导出各层 query 真实输入隐藏态并在真实 layer k..5 前向回测；每层各自用 STS-B train baseline 选出冻结 `T_real,k`（0.88/0.86/0.87；既有 layer 3 为 0.89），`tail_vs_full_max_abs_diff=0.0`。
- 与既有 layer 3 组成 layer 0/1/3/5 扫描（STS16/STS14/STS15）：无稳定正向层/方法；STS16 上 layer 0/1/5 block 均 10/10 退化（Δwrong −4.6/−1.5/−3.0），低秩为 0.0/−0.8/−4.4；仅 layer 3 lowrank STS16 +2.9 未跨数据集复现；layer 5 三数据集一致负向（STS15 block −18.8、lowrank −20.6）。学生端 fixed 0.5 各层仍 10/10 大幅改善（+151.4 至 +239.4），再次不能代理真实 Transformer 前向收益。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§29/§29.1/§29.2）与 `docs/README.md`。
