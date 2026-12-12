# RTX 4060 Ti 多形状复核：8×4 与 split-K

这份记录回答两个问题：

1. `main_reuse_r8c4`（8×4 直接微块）对 `main_stripe_solo` 的优势，是否只在 `confirm-duel` 固定的 `512×4096×512` 上成立？
2. 固定 8×4，把 K 维切成 2/4 片（split-K=2/4），能否把它扩展到更多形状？

基准分支 `feat/mask2-reuse-r8c4-rtx`，起点 HEAD `54f7c2ae`。所有入口都是 opt-in 实验入口；`matmul::run` 的默认内核顺序没有改，旧 profile 输出没有改。

## 结论

**8×4 只在部分形状成立，应按形状白名单使用，不能设成全局默认。**

| 形状（M×K×N） | wins/20 | 配对中位变化 | 判定 |
|---|---:|---:|---|
| 512×4096×512 | 20 | **−11.58%** | 通过 |
| 512×2048×512 | 17 | **−6.93%** | 通过 |
| 1024×1024×1024 | 20 | **−25.81%** | 通过 |
| 256×4096×256 | 2 | **+7.48%** | 未通过（负结果） |

因此 8×4 进入白名单的形状是 `512×4096×512`、`512×2048×512`、`1024×1024×1024`；`256×4096×256` 明确排除。这是“逐形状通过”的结论，不是“8×4 普遍优于 Solo”。

**split-K 只在 CTA 数明显偏少的形状上有收益，且只对 8×4 基座比较，不能推广。**

- `main_reuse_r8c4_s2`：`512×4096×512` 16/20、−3.47% 通过；`256×4096×256` 19/20、−20.41% 通过；`512×2048×512` 3/20、+8.37% 未过；`1024×1024×1024` 1/20、+23.79% 未过。
- `main_reuse_r8c4_s4`：只有 `256×4096×256` 19/20、−27.20% 通过；其余三个形状都未过，`1024×1024×1024` 为 0/20、+67.05%。

所以 split-K 也只能是 opt-in 的形状白名单：`_s2` 可用于 `512×4096×512`、`256×4096×256`；`_s4` 只可用于 `256×4096×256`。不做全局 split，也不把 `_s4` 设成任何形状的默认。

`main_reuse_r4c8` 补了第二次独立进程：16/20、−3.45%。两次独立进程（16/20、−4.26%；16/20、−3.45%）都在默认形状过 15 胜 / ≤−2% 门槛，因此不淘汰；但它弱于 8×4，且没有多形状证据，只作备选。

## 测量口径

- 设备：`NVIDIA GeForce RTX 4060 Ti 8 GB`，Vulkan，驱动 `616.92`，DiscreteGpu。49 个原始 JSONL 首行的 adapter/backend/driver/type 全部相同。
- `confirm-duel` 保留原行为：默认 `512×4096×512`，四块 `AB/BA/BA/AB`，每块 5 轮，共 20 对；`duel_complete` 仍只输出旧字段。新增 `--shape MxKxN` 只改变形状，不改变调度。
- `confirm-sweep BASE NEW --shape MxKxN --order ab|ba`：单进程跑一块（5 轮 × 2 个位置 × 每样本 20 次提交），输出 10 个 sample、5 对。
- `confirm-sweep-all BASE NEW --out DIR`：用 `std::env::current_exe()` 顺序启动 4 个形状 × 4 个真正独立的子进程，顺序固定 `AB/BA/BA/AB`，每个子进程写一个 `<shape>-<order>-<seq>.jsonl`。
- 每个进程都有 20 次预热、5 轮、每样本 20 次提交；JSONL 内 `protocol` 行明确记录 `warmups:20, rounds:5, submits_per_sample:20`，`series_start`/`protocol` 记录 M/K/N，`process`/`duel_complete` 记录形状与顺序。
- 配对方式：同一进程内按 `block+round` 把候选与基线配成一对，算 `100*(cand/base-1)`；20 个配对差取中位。绝对值取每个进程 `median` 行的 `ns_per_mac*1000`，再取四个进程值的中位。

**绝对 ps/MAC 只在同一行内比较候选与基线，禁止跨形状横比。** 不同形状的 MAC 数、CTA 数和缓存行为都不同，表里的绝对值不是跨形状性能排名。

## 8×4 对 Solo：四个形状、四个独立进程

| 形状 | 进程 | wins/20 | 配对中位 | 8×4 ps/MAC | Solo ps/MAC | 判定 |
|---|---:|---:|---:|---:|---:|---|
| 512×4096×512 | 4 | 20 | −11.58% | 0.0992 | 0.1114 | 通过 |
| 512×2048×512 | 4 | 17 | −6.93% | 0.1297 | 0.1383 | 通过 |
| 1024×1024×1024 | 4 | 20 | −25.81% | 0.0910 | 0.1214 | 通过 |
| 256×4096×256 | 4 | 2 | +7.48% | 0.2838 | 0.2659 | 未通过 |

逐进程结果（格式为 `wins / 配对中位`；文件名序号即独立进程序号）：

| 形状 | ab-1 | ba-2 | ba-3 | ab-4 |
|---|---|---|---|---|
| 512×4096×512 | 5 / −10.47% | 5 / −13.10% | 5 / −10.65% | 5 / −11.90% |
| 512×2048×512 | 4 / −5.19% | 4 / −5.63% | 5 / −8.23% | 4 / −8.34% |
| 1024×1024×1024 | 5 / −26.49% | 5 / −25.67% | 5 / −25.19% | 5 / −25.95% |
| 256×4096×256 | 0 / +8.84% | 1 / +3.08% | 0 / +9.17% | 1 / +7.92% |

`256×4096×256` 的四个进程全部为负：0/5、1/5、1/5、0/5。合并 2/20 不是抽样波动，也不是“某个进程偶然慢”，因此按负结果记录，不挑选有利样本。

## 固定 8×4：split-K=2/4

split-K=1 就是 `main_reuse_r8c4` 本身；没有额外造一个 `_s1` 别名，避免同一内核出现两个名字。`_s2`/`_s4` 是与 8×4 基座比较，不是与 Solo 比较。

| 形状 | 候选 | wins/20 | 配对中位 | 候选 ps/MAC | 8×4 ps/MAC | 判定 |
|---|---|---|---:|---:|---:|---:|---|
| 512×4096×512 | `_s2` | 16 | −3.47% | 0.0985 | 0.1024 | 通过 |
| 512×4096×512 | `_s4` | 9 | +0.13% | 0.0995 | 0.0990 | 未通过 |
| 512×2048×512 | `_s2` | 3 | +8.37% | 0.1351 | 0.1232 | 未通过 |
| 512×2048×512 | `_s4` | 4 | +15.41% | 0.1641 | 0.1492 | 未通过 |
| 1024×1024×1024 | `_s2` | 1 | +23.79% | 0.1139 | 0.0913 | 未通过 |
| 1024×1024×1024 | `_s4` | 0 | +67.05% | 0.1646 | 0.0929 | 未通过 |
| 256×4096×256 | `_s2` | 19 | −20.41% | 0.2511 | 0.2930 | 通过 |
| 256×4096×256 | `_s4` | 19 | −27.20% | 0.2092 | 0.2866 | 通过 |

观察到的现象：

- 在 `1024×1024×1024` 和 `512×2048×512`，split 明显更慢；`_s4` 在 1024³ 为 0/20、+67.05%。
- 在 `256×4096×256`，`_s2`/`_s4` 都大幅快于 8×4，`_s4` 的 −27.20% 是四个形状里最大的 split 收益。
- 在 `512×4096×512`，`_s2` 小幅通过（−3.47%），`_s4` 基本打平（+0.13%，9/20）。

**不能由此声称 split-K 的因果。** 没有寄存器用量、occupancy 或硬件计数器数据；只能说“CTA 数偏少的形状上 split 收益更大”是现象，不能把原因归给占用率或原子收尾。尤其不能因为 `_s4` 对 8×4 是 −27.20%，就推断它能胜过 Solo：本次没有跑 `_s4` 对 `main_stripe_solo` 的同进程配对，而 8×4 在 `256×4096×256` 本身对 Solo 是 2/20、+7.48%。跨实验的绝对值不能代替同进程配对。

## 4×8 第二次独立进程

| 运行 | 形状 | 进程 | wins/20 | 配对中位 | 4×8 ps/MAC | Solo ps/MAC |
|---|---|---:|---:|---:|---:|---:|
| 第一次（历史） | 512×4096×512 | 1 | 16 | −4.26% | 未记录 | 未记录 |
| 第二次（本次） | 512×4096×512 | 1 | 16 | −3.45% | 0.1084 | 0.1114 |

两次都过“默认形状 15/20、≤−2%”的门槛，所以 4×8 不淘汰。但两次都弱于 8×4 的历史与本次结果（−9.80%、−11.07%、−11.58%），且 4×8 没有多形状数据，只能作备选，不能进入形状策略的主候选。

## 8×8 的旧结论（现象，不是因果）

`RTX-4060TI.md` 记录的两个独立进程：`main_reuse_r8c8` 对 Solo 为 3/20、4/20，配对中位 +7.07%、+8.41%。本次没有新增 8×8 多形状数据。由于仍然没有寄存器/occupancy/计数器数据，这里只把它写成“8×8 在 4060 Ti 上比 Solo 慢”的现象，不声称原因是寄存器压力或占用率。

## 实现与兼容性

- `main_reuse_r8c4_s2` / `main_reuse_r8c4_s4` 是 `Micro` 的非默认成员；`Micro::ALL` 仍是原来的 `R4C4/R8C4/R4C8/R8C8`，`Kernel` 枚举未改，`matmul::run` 的默认顺序未改。
- split 只把 K 循环改成 `begin..end` 连续区间，并在收尾用 `atomicAdd` 写回；点积主体生成代码保持不变。`grid.z` 设为 2/4，复用现有 `grid.z>1` 时 `clear_buffer` 的清零路径。
- `confirm-duel` 的旧解析、旧调度、旧 `duel_complete` 字段保留；`--shape` 是新增可选参数。`reuse-wgsl`/`reuse-ir` 等旧文本入口在改动前后用 `Get-FileHash` 对比，输出逐字节一致。
- `verify-reuse --rtx`：**784 个全矩阵检查、0 mismatch**（改动后重跑）。
- `verify-reuse-split --rtx`：**378 个全矩阵检查、0 mismatch**（27 个形状 × 7 个输入分布 × 2 个 split 入口）。

复现命令（从仓库根目录，`CARGO_TARGET_DIR` 按本机设置）：

```powershell
cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab
$bin = "$env:CARGO_TARGET_DIR\release\examples\mask2_lab.exe"
& $bin verify-reuse --rtx
& $bin verify-reuse-split --rtx
& $bin confirm-duel main_stripe_solo main_reuse_r4c8 --rtx
& $bin confirm-sweep-all main_stripe_solo main_reuse_r8c4 --rtx --out crates\trit-gpu\measurements\reuse-multishape\r8c4-vs-solo
& $bin confirm-sweep-all main_reuse_r8c4 main_reuse_r8c4_s2 --rtx --out crates\trit-gpu\measurements\reuse-multishape\r8c4-s2-vs-r8c4
& $bin confirm-sweep-all main_reuse_r8c4 main_reuse_r8c4_s4 --rtx --out crates\trit-gpu\measurements\reuse-multishape\r8c4-s4-vs-r8c4
```

## 门禁

下列结果均在本次最终代码上重跑（Windows 本机，`CARGO_TARGET_DIR` 指向 F: 盘；E: 盘已满，仅影响构建产物位置，不改仓库配置）：

- `verify-reuse --rtx`：**784 个 exact 检查、0 mismatch**。
- `verify-reuse-split --rtx`：**378 个 exact 检查、0 mismatch**。
- `cargo test --locked -p trit-gpu --features gpu --lib`：18 passed、0 failed、1 ignored。ignored 是显式要求 Vulkan 的 `k16` 测试，不把“未运行”写成通过。
- `cargo test --locked -p trit-gpu --features gpu --example mask2_lab`：14 passed、0 failed、3 ignored。ignored 是三个显式适配器测试；新增的 `shape_parser`、`sweep_covers_four_shapes` 等测试实际运行。
- `cargo test --locked -p trit-policy --test god_object_surface`：4 passed、0 failed、1 ignored。`Micro` 的职责面保持 4（新增的 `_s2/_s4` 没有再加 pub 方法）；新的 `Split` impl=3、`Split` type=0、`Opts` type=0 已登记，没有抬高既有上限。
- `cargo clippy --locked -p trit-gpu --features gpu --all-targets -- -D warnings`：绿。
- `cargo clippy --locked --workspace --all-targets -- -D warnings`：绿。
- `python scripts/module_budget.py`：1997 个 `.rs`，单文件上限 800，capped 1997，debt 0；`reuse.rs` 从 92 行降到 58 行，`mask2_lab.rs` 从 314 降到 247。
- `python scripts/test_surface.py`：162 单位 / 4202 条测试 / 拦 0 / 40 条既有“无断言测试”警告；`crate/trit-gpu` 台账 56→58（新增两个 `render.rs` 单测）。
- `python scripts/docs_hygiene.py`：OK。
- 旧文本入口对 HEAD `54f7c2ae` 的旧二进制逐字节比对：`main_reuse_r4c4/r8c4/r4c8/r8c8` 四个 `reuse-wgsl` 输出和 `reuse-ir.jsonl` 全部相同（用临时 detached worktree 重建旧二进制后比较）。

**两项本机环境导致的例外，不冒充全绿：**

1. `cargo fmt --all --check` 在本机 Windows 无法完成：cargo 把 workspace 的 577 个文件拼成一次 rustfmt 调用，超过 CreateProcess 命令行上限，报 `os error 206`（“文件名或扩展名太长”）；用短路径 junction 复现同一错误。等价的 `cargo fmt -p trit-gpu --check` 为绿，且对 `cargo metadata` 列出的 49 个 workspace 包逐一执行 `cargo fmt -p <name> --check` 全部为绿。没有把它写成“fmt 全绿”。
2. `cargo test --locked --workspace` 卡在需要创建符号链接的测试：`trit-learn --test json_write_symlink` 的 `symlink_target_is_not_written` 和 `trit-texture --test pack_symlink` 的 `symlinked_png_is_skipped` 均在 `symlink_file` 处返回 `Os { code: 1314, kind: Uncategorized, message: "客户端没有所需的特权。" }`。当前账户没有创建符号链接特权（`whoami /priv` 无 `SeCreateSymbolicLinkPrivilege`），这是环境限制而不是本次代码失败。与 `trit-gpu` 相关的 `--lib`、`--example mask2_lab` 和 `trit-policy` 职责面测试均全绿；没有把跳过的测试算成通过。

## 原始数据

原始 JSONL 在以下目录，共 49 个文件：

- `crates/trit-gpu/measurements/reuse-multishape/r8c4-vs-solo/`：16 个（4 形状 × 4 进程）。
- `crates/trit-gpu/measurements/reuse-multishape/r8c4-s2-vs-r8c4/`：16 个。
- `crates/trit-gpu/measurements/reuse-multishape/r8c4-s4-vs-r8c4/`：16 个。
- `crates/trit-gpu/measurements/reuse-multishape/r4c8-second/512x4096x512-abba.jsonl`：1 个（`confirm-duel`，20 对）。

文件名中的 `ab-1/ba-2/ba-3/ab-4` 对应四个独立进程的顺序；`r4c8-second` 是 `confirm-duel` 的单个独立进程。

## 边界

- 结论只适用于 `NVIDIA GeForce RTX 4060 Ti 8 GB / Vulkan / 616.92`。换适配器、驱动或后端必须重测，不能把这里的配对中位直接搬到别的设备。
- 所有配对都要求同 adapter、同进程、同形状；本记录没有跨形状的绝对值排名，也没有跨实验拼接的“推算胜率”。
- split 的机制解释需要寄存器/occupancy/计数器数据；当前只有现象与正确性。
- 默认 `matmul::run`、旧 profile 输出、实验入口的默认状态都没有改。
