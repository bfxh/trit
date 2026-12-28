# GPU 设备识别与多值内核（Belnap FOUR / K3 / 二值 / MV 链）

> **定位**：`trit-gpu` 的两项新底座。① 通用 GPU 身份识别（跨后端枚举、去重、稳定指纹、JSON、按规范索引打开），替代各 crate 私有 `--list-gpus`；② 多值逻辑 GPU 内核（Belnap FOUR 双轨位切片 + 有限 MV 链整数内核），把二进制、三进制、四值放在同一套入口下，同时保留三进制与后续 n 值路线。

> **快照**：2026-12-28，分支 `feat/gpu-device-id-b4`。代码入口在 `crates/trit-gpu/src/device_id.rs`、`crates/trit-gpu/src/bin/trit_gpu_id.rs`、`crates/trit-gpu/src/multivalue.rs`、`crates/trit-gpu/src/b4.wgsl`、`crates/trit-gpu/src/mv_chain.wgsl`、`crates/trit-gpu-raw/src/identity.rs`。

## 0. 一分钟结论

- **GPU 识别**：`trit_gpu::device_id::scan()` 枚举所有 wgpu 后端并合并别名；`physical` 每条带 `id`（优先 PCI、其次 Vulkan `deviceUUID`、再退 `vendor:device:slug`）、`vendor/device`、驱动、LUID、限额与全部后端别名。命令行入口 `cargo run -p trit-gpu --features gpu --bin trit-gpu-id`，支持 `--json`、`--all`、`--open <N>`。
- **多值闭包**：`b4_apply` 用双轨位切片一次覆盖二值（`{F,T}`）、三值（`{F,T,N}`）与 Belnap FOUR（放开 `B=(1,1)`）；`ValueMode` 负责把冲突按模式归一。CPU 参考直接调 `trit-belnap`。
- **任意多值链**：`chain_apply` 是 `trit-mv::Chain` 的 GPU 镜像，`levels=1/2/3` 分别覆盖二值/三值/四值链，一般到 `1_000_000`；含四种 t-norm、t-conorm、negation、residuuum 与格序 min/max。
- **不删旧路线**：既有三值点积/矩阵乘/常驻推理内核一行未改；四值只是同一双轨空间放开一个约束，n 值链由 `mv_chain.wgsl` 承担，后续可继续加编码层。

## 1. GPU 设备识别

### 1.1 公开入口

| 入口 | 作用 | 证据 |
|---|---|---|
| `device_id::scan()` | 返回 `GpuInventory { physical, adapters }`；`physical` 是规范选卡表，`adapters` 保留每个后端原样 | `crates/trit-gpu/src/device_id.rs` |
| `device_id::physical_devices()` | 只取去重后的硬件 GPU 列表 | `crates/trit-gpu/src/device_id.rs` |
| `device_id::open(index, features)` | 按 `physical[index]` 的规范索引创建 `OpenedGpu { instance, adapter, device, queue, info }` | `crates/trit-gpu/src/device_id.rs` |
| `trit-gpu-id` | 文本表 / `--json` / `--all` / `--open <N>` 自检 CLI | `crates/trit-gpu/src/bin/trit_gpu_id.rs` |
| `trit_gpu_raw::query_device_identity` | 从 `VkPhysicalDeviceIDProperties` 取 `deviceUUID` / `driverUUID` / LUID；非 Vulkan 返回 `None` | `crates/trit-gpu-raw/src/identity.rs` |

### 1.2 识别与去重规则

- **硬件过滤**：`DeviceType::Cpu`、`DeviceType::Other` 以及名称含 `llvmpipe` / `lavapipe` / `swiftshader` / `warp` / `software` 的适配器标 `is_software=true`，不进入 `physical`（仍保留在 `adapters` 供排查）。
- **跨后端别名**：先按后端优先级 `vulkan > metal > dx12 > gl > browser-webgpu` 排序。强指纹（`pci:` / `uuid:`）相同者合并；不同强指纹但同 `vendor:device:normalized-name`、且该型号当前只有一张卡、后端不重叠时合并（处理 Vulkan 只有 UUID、DX12 只有 PCI 的情况）；同型号多卡各有 PCI 时不会误合并。
- **指纹优先序**：`pci:<bus>` > `uuid:<deviceUUID>` > `vg:<vendor>:<device>:<slug>` > `name:<slug>`；合并时补齐 PCI 后优先升级为 `pci:`，不依赖枚举顺序。
- **规范排序**：`physical` 按独显优先、名称、vendor、device、`id` 排序后重排 `index`；`open` 通过同一构建函数拿到规范适配器槽位，不从原始枚举序号猜。
- **本机实测**：`trit-gpu-id` 输出 2 张物理卡——`0: NVIDIA GeForce RTX 4060 Ti`（`pci=0000:81:00.0`、`uuid=e4710c84cf0b962bc6682657159d86fa`、`backends=vulkan,dx12`）与 `1: Intel(R) Graphics`（`pci=0000:00:02.0`、`uuid=8680677d060000000002000000000000`、`backends=vulkan,dx12`）；`--open 0` / `--open 1` 均成功创建设备。复算命令：`cargo run --offline -p trit-gpu --features gpu --bin trit-gpu-id`。

### 1.3 JSON 字段与边界

- JSON 顶层是 `physical` 与 `adapters` 两个数组；每条含 `index`、`id`、`name`、`vendor_id`/`vendor_id_hex`、`vendor`、`device_id`/`device_id_hex`、`device_type`、`primary_backend`、`driver`、`driver_info`、`pci_bus_id`、`device_uuid`、`driver_uuid`、`luid`、`luid_valid`、`is_discrete`、`is_software`、`subgroup_min_size`、`subgroup_max_size`、`backends`、`limits`。
- **已知边界**：只有 Vulkan 后端能取到 `deviceUUID`；同型号多卡且后端缺 PCI/UUID 时无法自动区分，会保留多个条目而不是按名字硬合并；`index` 是本模块的规范顺序，不等同厂商驱动编号；`trit-parts --list-gpus` 仍走原有私有枚举，未强行切依赖。
- **验收证据**：`crates/trit-gpu/tests/gpu_device_id.rs` 的 `scan_is_deterministic_and_physical_table_is_canonical` 与 `open_by_canonical_index_matches_the_listed_device`，实跑命令 `cargo test --offline -p trit-gpu --features gpu --test gpu_device_id`。

## 2. 多值 GPU 内核

### 2.1 Belnap FOUR 双轨位切片（`b4.wgsl`）

- **编码**：32 个值打进一对 `u32`（`t_plane`, `f_plane`）；`N=(0,0)`、`F=(0,1)`、`T=(1,0)`、`B=(1,1)`。二值只取 `{F,T}`，三值只取 `{F,T,N}`，四值放开 `B`；与既有 `pack_dual_rail` 三值打包逐位同布局（`pack_trits` 复用同一约定）。
- **模式归一**：`ValueMode::Belnap4` 原样；`Kleene3` 把冲突 `B` 归一为 `N`（合法三值闭包不产生 `B`）；`Classical2` 只保留确定真 `T`，其余归 `F`。
- **运算**：`B4Op` 覆盖 `Not`、`And`、`Or`、`Implies`、`Equiv`、`Xor`、`Consensus`、`Gullibility`、`Conflation`。`Equiv`/`Xor` 按 `(a⇒b)∧(b⇒a)` 展开，专门处理 `B/N` 下不能简化的项（`N≡B=T`、`B⊕B=B`）。
- **统计**：`b4_counts` 在 GPU 上用 `countOneBits` + 原子加统计 `N/F/T/B`，尾字按 `last_mask` 裁剪，避免把未用位算进去。
- **CPU 对拍**：`reference_b4` 直接调用 `trit_belnap::B4` 的 `not/and/or/implies/equiv/xor/consensus/gullibility/conflation`，不复制真值表。

### 2.2 任意有限 MV 链（`mv_chain.wgsl`）

- **编码**：每个元素一个 `u32`，取值 `0..=levels`；`levels=1` 是二值链、`levels=2` 是三值链、`levels=3` 是四值链、一般到 `1_000_000`。与 `trit_mv::Chain` 口径一致（整数精确，无浮点）。
- **运算**：`ChainOp` 覆盖 `Neg`、`WeakAnd`（min）、`WeakOr`（max）、`TNorm`、`TConorm`、`Residuum`；`TNorm` 族含 `Minimum`、`Lukasiewicz`、`Drastic`、`NilpotentMinimum`（口径见 `crates/trit-mv/src/lib.rs`），`Residuum` 对 Drastic 返回错误。
- **输入校验**：host 侧检查长度一致、每个值 `<= levels`、Drastic residuum 拒绝；`Chain::new` 已限制层数上限，shader 侧加法不会溢出。
- **CPU 对拍**：`reference_chain` 直接调 `trit_mv::Chain` 的 `neg/weak_and/weak_or/t_norm/t_conorm/residuum`。

### 2.3 统一入口与验收

| API | 说明 | 证据 |
|---|---|---|
| `MultiValueGpu::new()` | 用规范索引 0（独显优先）建执行器；无硬件 GPU 返回 `None` | `crates/trit-gpu/src/multivalue.rs` |
| `MultiValueGpu::from_device(device, queue)` | 复用调用方 wgpu 设备，创建三条管线 | `crates/trit-gpu/src/multivalue.rs` |
| `b4_apply(op, mode, a, b)` | 位切片逻辑运算，一元运算 `b` 可空 | `crates/trit-gpu/src/multivalue.rs` |
| `b4_counts(values)` | `N/F/T/B` 分布统计 | `crates/trit-gpu/src/multivalue.rs` |
| `chain_apply(chain, op, kind, a, b)` | 有限链运算 | `crates/trit-gpu/src/multivalue.rs` |
| `pack_b4` / `pack_trits` / `unpack_b4` / `count_b4` / `reference_b4` / `reference_chain` | 打包、解包与 CPU 参考 | `crates/trit-gpu/src/multivalue.rs` |

- **无 GPU 校验**：`crates/trit-gpu/tests/wgsl_multivalue_naga.rs` 新增 `multivalue_wgsl_parses_and_validates_with_naga_without_gpu`，Naga 30 解析并校验 `b4.wgsl` 与 `mv_chain.wgsl`。
- **真机对拍**：`crates/trit-gpu/tests/multivalue_gpu.rs` 的 5 项测试覆盖全部九种 B4 运算 × 三种模式 × 多种尾长、K3/二值闭包、四值计数尾字、`levels=1/2/3/7/15` 链与全部 t-norm 族/residuum、越界与长度错误拒绝；实跑命令 `cargo test --offline -p trit-gpu --features gpu --test multivalue_gpu --test wgsl_naga --test gpu_device_id`（本机 5+2+2 项全过）。
- **边界**：多值内核尚未接入 `resident.rs` 常驻推理图、`trit-gpu-raw` 常驻命令缓冲或 `trit-count` 穷举器；`b4_apply` 目前是独立执行器（每次运行重建数据缓冲并回读），尚无 `b4.wgsl` 的 Naga→SPIR-V 预编译缓存；`chain_apply` 面向任意链但未做大规模吞吐对比。

## 3. 以前的好东西与可行路线复盘

- **可回收的卡池调度**：`scripts/depth_sweep_lease.py` + `scripts/depth_sweep.py` 的机器级 GPU 租约与 `--gpu-index` 选卡仍是可用基础；把租约键从临时序号换成 `device_id::GpuDevice::id`（PCI/UUID 指纹）即可解决重启/后端切换后的序号漂移，且不必重写扫描器。
- **可回收的设备状态调优**：`crates/trit-gpu/src/wf32_tune_state.rs`、`crates/trit-gpu/src/matmul_wf32_plan/state.rs`、`crates/trit-gpu/examples/device_calibrate.rs` 已形成「设备档案 + 候选实测 + 缓存」路线；多值内核后续可直接复用同一设备键（`device_id::id`），避免另造缓存。
- **可回收的常驻执行底座**：`crates/trit-gpu/src/resident.rs`、`crates/trit-gpu-raw/src/infer.rs`、`crates/trit-gpu/examples/multiqueue_vk.rs`、`crates/trit-gpu/src/gpu_arena.rs` 分别覆盖常驻单 block、原生 Vulkan 一次录制多次提交、多队列 timeline semaphore 探针、生命周期图别名；它们仍是把多值/四值内核接入真实模型前最省力的复用面。
- **可回收的多值理论底座**：`crates/trit-belnap/src/lib.rs` 提供 Belnap FOUR 与知识序合并（原先已有 `trit-clean` 多源合并落点），`crates/trit-mv/src/lib.rs` 提供有限链与四种精确 t-norm；本轮把两者同时接到 GPU，正好补齐此前「有 CPU 正本、没有 GPU 落点」的断点，不需要二选一。
- **可回收的 GPU 穷举模板**：`crates/trit-count/src/gpu.rs` + `crates/trit-count/examples/gpu_exhaustive.rs` 已有 postfix bytecode WGSL 与 CPU 穷举对拍；下一步做四值/多值真值表穷举时可直接借其 bytecode 与对拍框架，而不是新写一套。
- **仍只停留在设计稿的路线**：`docs/plans/MULTI-CHIP.md` 的 x86/ARM/移动 SoC 多后端、`crates/trit-gpu/examples/device_adapt/npu_sim.rs` 的 NPU 行为仿真、`docs/DEVICE-ADAPT.md` 的行为级设备适配仍不是真机能力；可以继续作为策略模拟参考，不能当作真实后端承诺。
- **负结果提醒**：`docs/results/LESSONS.md` 记录过 subgroup SPIR-V 比 SIMT 慢 4.5×、2-popcount 慢 1.9%、split-K 单独输给 3-popc 等；新多值内核应避免默认套用 subgroup/共享内存优化，先按该口径做交替 A/B。

## 4. 下一步名单（按优先级）

- [ ] 把 `b4.wgsl` / `mv_chain.wgsl` 接入 `trit-gpu-raw` 常驻命令缓冲，做多源合并批量输入输出复用，避免每次 `b4_apply` 重建缓冲
- [ ] 给 `trit-gpu-id` 增加按 `id` 选卡（`--id <fingerprint>`）与 shell 可读的 `--quiet`，并让 GPU 租约脚本改用稳定指纹
- [ ] 让 `trit-count` 的 GPU 穷举器复用 `multivalue.rs` 的打包/真值表对拍，覆盖四值 Kleene/Belnap 闭包
- [ ] 在 `wf32_tune_state` / `TuneCache` 中挂多值内核候选，按 `trit-gpu-id` 的设备档案缓存
- [ ] 评估 `Equiv`/`Xor`/`Consensus` 的融合内核（如一次计算多轨统计与合并），并补交替 A/B 读数
- [ ] 继续保留三进制与二进制路线：所有新内核接口以 `ValueMode`/`Chain::levels` 参数化，不改旧三值内核，给后续 n 值编码留扩展位

## 未证栏

- 本文读数来自本机 RTX 4060 Ti + Intel iGPU 的一次实跑；未在 AMD、Apple Metal、Android、CI 无卡环境做真机验收，Metal 后端按代码路径只能拿到 `wgpu::AdapterInfo` 字段（无 Vulkan UUID）。
- `device_id` 的跨后端合并规则只按 `vendor:device:规范化名称` 与后端不重叠判定；多张同型号卡同时缺少 PCI 与 UUID 时可能多出条目，这是有意不猜测。
- 多值内核的内存/吞吐未做完整基准；`multivalue_gpu.rs` 验证的是逐元素正确性与边界，不代表生产推理吞吐已达标。
- `docs/plans/MULTI-CHIP.md`、`docs/DEVICE-ADAPT.md` 与 `npu_sim.rs` 的路线仍是设计/仿真，不在本轮实机验证范围。