### Added（STS14/STS15 跨 backbone 回测，探索性）

- `scripts/sts_followup_backtest.py` 的 `summarize` 支持 `--models l6,l12,bge`，可一次汇总三 backbone 的 layer 3 block / 加权 lowrank 回测。
- 补齐 L12/BGE 在 STS14/STS15 各 10 seeds 的 80 个探索性 run。layer 3 block 的 raw wrong 改善六组 10/10 复现，但相对 layer 0 的绝对 final 优势只在 L6 明显（L12/BGE 混合或更差），balanced 四组下降；加权 lowrank 相对未加权在六组 final wrong 少 23.9–49.7（5 组 10/10、L12 STS15 9/10）、balanced +0.0196–0.0268（6/6 组 10/10），且六组 final balanced 均高于自身 baseline。
- 同步更新 `docs/research/WSP-REAL-STS-TASK-LOOP.md`（§24）与 `docs/README.md`；STS14/STS15 标签已暴露，全部结论仍为探索性。
