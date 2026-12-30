### Added（NTVM-1 编译期合成原件：729 字节一元复合表、625 候选搜索与 CPU 复验器）

- `trit-machines` 的 `native::synth`：27 行三值真值列（双 27 位位平面）、`27×27` 一元函数复合表 `COMPOSE`（729 字节）、九格 `Summary` 的平方复合，以及 `k3_chain` 的 24 轮目标列与四个可观测寄存器位平面。
- 固定布线四指令模板 `r3=A(y,z); r4=B(x,r3); r5=C(r4,r3); r0=D(r4,r5)` 的 625 候选枚举：379 种不同 `r0` 列；第 23 轮命中 `[102, 110]`，第 24 轮命中 `[52, 60]`；四条即四输出全对为 0；追加原最后一轮后全对为 `[102, 110]`。
- 13 条候选（`AND, MUL3, XOR, AND` + 原最后一轮）与 9 条仅输出候选（`AND, XOR, XOR, AND`）由 `native synth` 输出并与文档十六进制互认；`verify_k3` 用独立的列级直线模拟器在全部 27 行上比对 `r0/r3/r4/r5`、`mem[3]` 与未触碰状态（13 条为 `full`，9 条仅 `output_only`）。
- `native::synth::bound::lower_bound()` 复算最短性枚举：各层集合 1/36/1212/45468，累计函数 6/42/470/6471；三步闭包分布 45454 无 / 6 仅 `r4` / 8 得 `r0+r4+r5` / 0 全四；去重输入对 84961、求值 424805、命中目标的输入对 9 个、覆盖 14 个三步状态。
- `trit-machines native synth [--bound]` 输出 JSON；`SUM3` 观察者等价判据（逐行差为常数）与 27 对 729 组合的枚举一致（81 对通过：27 相同 + 54 常差）。
- `native::synth::bool_net::verify_bool_network()` 用 32+32+17 分块的 81 lane 三值字重放 9 节点三输入布尔网络（`0xE0/0x80/0xF8/0xE0/0xE0/0xF8/0xCA/0xC0/0xFC`）：27 组合法局部输入、1024 组随机向量、2187 组逐位置入向量共 3211 组，四输出与原 24 轮链全部一致。
- `native::synth::quick::QuickTable` 严格快速片段表：仅对 `k3_chain(24)` 的 PC 3 起 96 条纯运算替换为 8 条等价运算，仍按 96 步记账并保留原 `.tvm` 与 PC 回退语义；覆盖燃料 0/98/99/100/101 与 27 输入的等价性。`native synth` JSON 增加 `bool_network` 与 `quick_fragment`。
- 安全约束：`trit-machines` 继续 `#![forbid(unsafe_code)]`；`QuickTable`/`BoolNetReport`/`Machine` 编译期断言 `Send + Sync`，新增 `tests/native_synth_safety.rs` 以 8 线程共享同一张快表并发运行独立 `Machine`、并覆盖越界寄存器/内存/跳转、空程序与 `usize::MAX` 片段范围等失败闭合路径。
