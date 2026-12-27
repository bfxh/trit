### Added（真实 MiniLM STS 任务编辑闭环）

- 新增 `crates/trit-wspace/examples/sts_task_loop.rs`：用 `all-MiniLM-L6-v2` 真实 STS 句向量与 1379 对人工标签驱动单层 384×384 `query` 三值学生；train 上全坐标贪心单点编辑（支持 `--objective margin|misclass`），每步真实 `Net::forward` 复核，输出保持集 `Certificate`（`allow=0`）。
- 新增 `crates/trit-wspace/examples/export_sts_embeddings.py` 复现句向量导出（mean pooling + L2 normalize，`score>=4.0` 为 positive）。
- 读数：40/60 切分、`margin` 目标 32 步（seed 7）全量失配 242→233，test 138→135，train 104→98，保持集 1137 对零回归，`certified=true`（76.6 s）。
- 文档新增 `docs/research/WSP-REAL-STS-TASK-LOOP.md` 并登记 `docs/README.md`。
