### Docs / Research（隐空间 E1/E3/E4 扩展复算）

- E1 新增 `--latent --real`：读取 MiniLM 6 层 `query.weight`，做 row-absmean 三值化与 `LowRankResidual` 随机 probe 复算；`rho_mean=0.5217`，rank 4/16/64 回收 probe MSE `7.7%/22.6%/56.7%`，随机方向对照均差于三值基线，margin 相关性均值 `-0.080`；明确与 `WSP-BERT6-RESULTS.md` §3.15 的 GPTQ g32/STS 读数不可直接换算。
- E3 增加同稀疏度随机基线（合成夹具随机 `min_sat` 均值 `0.890` 高于真实 `0.850`）与 4 任务×4 seed 的 8×1 训练任务向量读数：单任务 held-out `1.000`，合并后 `min_task_acc=0.417` 对随机 `0.365`，`conflicts=0` 使冲突相关性不可评估。
- E4 增加可训练三值生成器（6 训练条件、2 held-out c）：训练条件 `54/54`、`I(Z;Y|C)=1.224` bits、`z_codes_used=9/9`、swap `112/216`；held-out c 仅 `8/18` 且 swap `0/72`，记录训练条件可用但未见条件不泛化的边界；手写 live/dead toy 保留。
- benchmark 入口拆分为 `benchmarks/wsp-internal-logic/src/latent.rs` + `latent/{util,e1,e3,e3/trained,e4}.rs`，`main.rs` 增加 `--latent --real` 分派；同步结果文档、设计文档入口、研究索引与 README；新文件预算写入 `scripts/module_budget_baseline.json`，新增公开类型在 `scripts/god_object_surface.json` 登记为 0 职责面。
