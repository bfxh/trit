### Added（STS 类别均衡正配对加权与层源扫描，探索性）

- Rust `sts_beam_loop` 新增 `--positive-weight`（0.1–20.0，默认 1.0）：共享 `pair_grads`（block/lowrank）对 positive 配对 loss/梯度乘权并按两类总权重归一化；w=1 退回原损失。新增加权 loss 单元测试，`cargo test --release -p trit-wspace --example sts_beam_loop` 18/18 通过。
- 新增 `scripts/sts_class_balanced.py`：STS16 三模型 × block/lowrank × 10 seeds 共 60 个加权 run（w=4343/1406≈3.088905），与 §18 未加权 run 同 seed 配对。fixed 0.5 上 lowrank 三模型 final wrong 再降 +3.3/+4.3/+8.0、balanced accuracy +0.0057/+0.0048/+0.0085（L6/BGE 9/10，p=0.0215）；block 基本无效（wrong +2.5/+0.5/−0.6）；BGE lowrank 加权 balanced 0.8157 仍低于 baseline 0.8242，类别加权只缓解、未普遍解决工作点冲突。
- 新增 `scripts/sts_layer_scan.py`：L6 block 在 STS16 上替换编辑 layer 1/3/5 各 10 seeds，并与 §18 layer 0 对照。raw wrong 改善分别为 +5.5（layer 0）/ +3.7（layer 1）/ +12.1（layer 3，10/10，p=0.00195）/ +4.2（layer 5）；layer 3 final balanced 0.7948 高于自身 baseline 0.7915，但 final wrong 202.9 仍高于 layer 0 的 201.5；layer 5 final wrong 194.8 最低但 baseline 也最低（199）。层源未形成支配性最优，仍限单层替换。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§11/§21/§22）、`docs/README.md` 与三份门禁台账；Rust 结构参数/共享 loss 拆出 `structural_config.rs` 与 `pair_grads.rs` 以维持文件行数预算。
