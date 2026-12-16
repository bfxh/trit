### Changed（`trit-circuit`：stuck-at 故障注入从整表重算改成块外层 + 扇出锥）

- `detect_faults_bitplan` 原先按"引脚 × 极性 × 每个 64 行块"各重算一遍整张网表（`2 × 引脚数 × 块数` 次完整仿真）。现在块在最外层：一个块只铺一次输入、只算一次基线，整份平面留作回滚底；故障循环放到块内，`witness` 仍按 mask 升序取第一个。
- 每个门按反向拓扑序建一张扇出锥位集，故障只重算锥里的门，锥外门保持基线值；重算过的信号记在 `dirty` 里，下一个故障前逐槽回滚。位集内存超过 64 MiB 时自动退回"从故障门重算到结尾"的粗档，只慢不误。
- 不通向任何主输出的门，锥就是它自己：输出仍要算（决定 `redundant_inputs`），但不必再算下游整条链。
- 判定口径逐位不变：`observable` / `witness` / `reason` / `redundant_inputs` 与旧实现一致；新增 `fault_report_matches_scalar_simulation` 用"引脚换常量后逐 mask 标量 `propagate`"的独立口径对拍 4 张随机网表 × 3 种语义；三张 CLI 网表的 JSON 输出与改前 SHA-256 逐字节相同。
- 读数（本机 release，10 输入，`analyze_faults`）：随机扇入 3,001 门 3.05s → **0.019s**、分层 3,001 门 3.95s → **0.027s**、深链 3,001 门 3.54s → **2.02s**（链上每道门都通向主输出，锥就是整段后缀，只有 1.8×）。详见 `docs/engineering/BUILD-PERF.md` §12。
- 代码从 `sim/table/analysis.rs` 拆到新文件 `sim/table/fault.rs`（`analysis.rs` 已顶到模块预算的 180 行）；变异登记表新增 3 条（锥内全注入 / witness 取最后一位 / 输出域不记 Unknown），本地全数 caught。
