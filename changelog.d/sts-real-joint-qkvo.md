### Added（STS 真实 attention 内 Q/K/V/O 联合三值编辑，探索性）

- 新增 `scripts/sts_real_joint_qkvo.py`（§31 预注册、训练、评估与汇总）：对 `all-MiniLM-L6-v2` layer 3 的 Q/K/V/O 四矩阵做联合 block（G=4,r=8）/lowrank（r=64）三值结构编辑，以 Q/K/V/O 联合三值化为 baseline，`T_real=0.89`（train wrong 1039），真实 layers 3..5 前向评估 STS16/STS14/STS15。
- 结果：6 组全部 0/0/10 显著退化（p=0.0020）。STS16 block/lowrank Δwrong −31.3/−45.6，STS14 −53.4/−74.5，STS15 −58.4/−77.8；balanced 与 predicted positive 率下降。fixed 0.5 数值改善但为工作点效应；原始 f32 reference 在该共同阈值下 wrong 高于 QKVO 三值 baseline（STS16 244 vs 212 等）。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§31/§31.1/§31.2）与 `docs/README.md`。
