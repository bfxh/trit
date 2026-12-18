# trit-train：三进制训练实验层（M0）

`publish = false`，不属于稳定 API。

> 与 `trit-net` 的关系：那边已有一个**最小 STE**（`q = clamp(round(w))`、identity 梯度、
> 无 scale、两层 MLP、全批 GD）。本层在同一台机器上把它扩成一组可比较的原语：
> **per-row 可学习 scale**、**三种 STE 变体**、**位平面 ALU**、**位平面反向 `dX`**、
> **位平面训练步 + `dW` 融合更新**，并给出并发/预取/反向/训练步吞吐读数。
> 两个实验层不共享代码（发布图禁止），数值口径可以直接对照。

| 模块 | 内容 |
|---|---|
| `quant` | absmean 三值量化；**STE** 三变体（Identity / Clipped / Soft）；scale 梯度 |
| `plane` | **位平面 ALU**：双导轨（1 trit = 2 bit），按字并行的 `not`/`and`/`or`/`xor`，支持 Kleene / Łukasiewicz / Bochvar；`PlaneMatrix` 打包、前向点积与反向 `dX` 掩码内核，`q` 缓存惰性展开 |
| `dense` | `dW` 的 SGD 融合外积更新：`w -= lr · STE(w, scale, dy·scale·x)`，AVX2 8-lane + 标量尾 |
| `layer` | `TernaryLinear`：前向走 `PlaneMatrix`，反向 STE + scale 梯度 + 融合 `dW`，单样本 SGD / Adam；Adam 的行级融合在 `layer/adam.rs` |
| `prefetch` | `_mm_prefetch` 提示（非 x86_64 空操作），用于 A/B |

## STE 做了什么

```text
前向:  q = clamp(round(w / scale), -1, 1)      y = scale · Σ qᵢxᵢ
反向:  ∂L/∂w = ∂L/∂q · g(w/scale)              ∂L/∂scale = dy · Σ qᵢxᵢ
门控:  Identity → 1
       Clipped  → |w/scale| ≤ 1 ? 1 : 0
       Soft     → max(0, 1 − (w/scale)²)
```

scale 是**每行独立、可学习**的参数（LSQ 风格），不是每步从 latent 重算——否则
scale 的梯度会绕回量化门控，训练不稳。

## 位平面 ALU

双导轨布局：`pos` 位 = `+1`、`neg` 位 = `-1`、两位皆 0 = `X`。按字位运算：

| 运算 | Kleene / Łukasiewicz | Bochvar |
|---|---|---|
| `and` | `pos = ap&bp`，`neg = an\|bn` | `pos = ap&bp`，其余非 `pos` 且含 `X` → `X` |
| `or` | `pos = ap\|bp`，`neg = an&bn` | `neg = an&bn`，其余非 `neg` 且含 `X` → `X` |
| `xor`（强加法） | Kleene：`X` 传播；Łukasiewicz：`X⊕X = +1`、`T⊕F = +1` | 同 Kleene |

9 种操作数组合 × 3 套语义 × 长度边界（0/1/63/64/65/130/200）都有逐元素对拍测试。

**算术加法不做**：三进制进位在打包表示上只能逐 lane 串行，此前 `trit-balanced`
实测比 i64 慢 2–3 个数量级——已证负结果，不重复踩。

**`pack()` 除法不做倒数近似**：`w*(1/s)` 表面快 4–6%，但 f32 半边界不保证与
`w/s` 逐位一致；加“距半整数 1e-4 内回退精确除法”后，`pack()` 慢 10–15%、整步同步
变慢，两个版本都判负、未提交。

## 位平面反向 `dX = Wᵀdy`

`TernaryLinear::pack()` 把当前 latent 量化一次，按行打成 `pos`/`neg` 两条导轨
（`PlaneMatrix`，1 trit = 2 bit），现在**只保留为公开检查/对拍入口**。训练实际走
`plane::fused::backward`：每行量化一次，3 个 `q` 掩码同时驱动 `dX` 与 `qdot`，
不再分配双导轨，也不再用 `row_dot` 扫第二遍。带梯度 SGD 更进一步走
`plane::fused::backward_step`，把 STE `dW`/scale 更新也并进同一遍。旧位平面路径的语义是：

1. 对第 `r` 行取 `coeff = dy[r] * scale[r]`；
2. 每 8 列取一个字节的 `pos`/`neg` 掩码，用 AVX2 把 `coeff` 加/减到 `dX` 的 8 个 lane；
3. 4 个行累加器打散依赖链，尾部按标量补齐。

`PlaneMatrix::input_grad_scalar` 与 `row_dot_scalar` 保留，测试逐尺寸对拍
`fused::backward` 的 `dX`/`qdot`、`fused::backward_step` 的 `dX`/latent/scale。
边界：这里只做「掩码选符号 + f32 累加」，**不是三进制算术加法**；非 x86_64 或
列数小于 8 时自动回退标量。

## 训练步：SGD 量化点积融合

`train_step` 的 SGD 前向与 `dW` 不再分两遍：`plane::fused::forward_step::train_step`
逐行先算 `qdot`，立即算该行的 `y`/`diff`/MSE，再用同一行做 STE `dW` 与 scale
更新。每行仍用 `forward_dot_row` 每 8 列直接做 `clamp(round(w / scale), -1, 1)`，
用符号掩码乘 `x` 并累加；它省掉 `pack()` 的 589 KB 分配/写回、第二遍整层扫描和
`qdot`/`y`/`dy` 三个临时 `Vec`。累加分组、`hsum` 与 `row_dot` 相同，测试逐位对拍。

1. `forward_dot_row` 在 `plane/fused/row.rs` 一次量化 + 点积，返回该行 `qdot`；
2. `dense::sgd_update_row` 在 `dense/row.rs` 用同一行做 `dW` 融合外积，按 8 lane
   计算 STE 门控；
3. scale 梯度直接用该行 `qdot`，不再重算点积。

`pack()` 已退出训练/前向生产路径；`forward_scalar` / `train_step_scalar` 保留为
标量对拍与基准路径。

**带梯度 SGD**：`train_step_with_grad` 走 `fused::backward_step`，每行只读一次
latent，量化 `q` 后同时算 `dX`、`qdot`、STE `dW` 与行末 scale 更新；不再
`fused::backward` → `dense::sgd_update` 两遍。STE 门控和 `dense::sgd_update_row` 的
8-lane 路径相同（正数 `w/s`、短行/尾部用 `Ste::backward`），`dX`/`qdot` 的累加
顺序也与 `fused::backward` 相同。

**Adam 训练步**：`train_step_with_grad_adam` 走 `fused::adam_step`，每行只量化一次
`q`，同一遍算 `dX`、`qdot` 并把 latent/m/v 直接更新；`scale` 仍在 `layer/adam.rs`
行外更新。旧 `fused::backward` + `layer::adam_update` 两遍只保留在
`layer/adam/support.rs` 作为 `#[cfg(test)]` 对拍参考。
`train_step_with_grad_adam_scalar` 保留旧的 `pack()` + 逐元素 Adam 路径，既做对拍
也做基准。

## 实测（本机 24 核，16 M trit，7 轮取最快；`bench` 可复算）

位平面 ALU（Kleene，Gop/s）：

| 线程 | 预取 | AND | OR | XOR |
|---:|---|---:|---:|---:|
| 1 | off | 50.38 | 49.11 | 57.35 |
| 2 | off | 86.25 | 90.86 | 90.86 |
| **4** | off | **90.60** | **89.94** | **97.44** |
| 8 | off | 68.35 | 74.49 | 74.73 |
| 4 | on | 90.70 | 95.92 | 95.29 |

三值点积（4096×576，标量参考实现）：

| 线程 | 1 | 2 | 4 | 8 |
|---|---:|---:|---:|---:|
| GMAC/s | 2.36 | 4.41 | 6.90 | 8.13 |

反向 `dX`（4096×576，单线程，7 轮取最快，多次复跑）：

| 内核 | GMAC/s | 相对标量 |
|---|---:|---:|
| 标量参考 | 0.23–0.24 | 1.00× |
| 双导轨掩码 | 8.0–9.5 | **33–41×** |

标量 `dX` 比标量点积慢一个量级，是因为它每列都要读 `q[c]` 并随机更新 `dX`；
掩码内核把 8 列压进一条 AVX2 加减链，差距被放大。这个读数只算内核本身，
不含 `pack()` 的量化成本；训练步的真实开销见下一张表。

训练步（4096×576，单线程，3 步/轮，25 轮取最快；SGD 融合前向，不含 `pack`）：

| 路径 | ms/step | 相对 |
|---|---:|---:|
| 标量参考（`train_step_scalar`） | 28.8–29.1 | 1.00× |
| 融合前向（`train_step` + `fused::forward_dot`） | 0.81–1.14 | **27–35×** |
| `pack()` 参考（训练不再调用，只出双导轨） | 0.46 | — |

`fused::forward_dot` 的复算 example（`cargo run -p trit-train --release --example fused_probe`，4096 行）
把 `pack()+row_dot` 的 **0.62–0.68 ms**
压到 **0.35–0.37 ms（1.7–1.9×）**；整步同轮 A/B 的安静样本从 **1.16–1.27 ms**
降到 **0.81–0.92 ms**，负载高时会到 1.1–1.5 ms。上表 0.81–1.14 是安静样本，
不把高载单次当稳定值。`forward()` 的复算见 `forward_probe`：**0.62 ms → 0.36 ms
（1.7×）**，4096/4096 位相等。

带梯度 SGD（4096×576，单线程，3 步/轮，同轮交替 A/B 5 组，9 轮取最快）：

| 路径 | ms/step | 相对 |
|---|---:|---:|
| 旧两遍（`fused::backward` + `dense::sgd_update`） | 0.92–1.32 | 1.00× |
| 单遍（`fused::backward_step`） | 0.68–0.76 | **1.22–1.74×（中位 1.38×）** |

`train-bench` 的「带梯度 SGD」段直接复算这一行；对拍用例覆盖
`(1,1)/(4,7)/(5,9)/(6,63)/(8,130)/(3,9 零/负 scale)/(4,576)` × `Identity/Clipped/Soft`，
`dX`、latent、scale 与旧两遍逐位相等；标量回退单独对拍 `input_grad_scalar` /
`row_dot_scalar` / `update_row_scalar`，避免非 AVX2 平台走错累加顺序。

反向也已去掉 `pack()`：Adam 走 `fused::adam_step`，一次量化同时产出 `dX`/`qdot`
并更新 latent/m/v，不再 `pack()` → `input_grad` → `row_dot` / `adam_update`；带梯度
SGD 走 `fused::backward_step::backward_step`，在同一遍里再加上 `dW`。复算 example
（`cargo run -p trit-train --release --example fused_backward_probe`，4096×576）
旧路径 **0.747–0.759 ms** → 新 **0.430–0.441 ms（1.72–1.74×）**，
`dX` 576/576、`qdot` 4096/4096 逐位相等。

`row_dot` 的 4 个累加器已从 `acc[j & 3]` 动态索引改成固定累加器 + 内联单块闭包：
主循环一次推进 4 个 8-lane 块，余块单路收尾；累加分组仍是 `j mod 4`。独立探针
（4096 行）**0.2444→0.1428 ms（1.71×）**；它现在只服务 `pack()` 的消费方与
标量对拍，不参与训练热路径。

Adam 训练步（4096×576，单线程，3 步/轮，9 轮取最快；量化单遍，不含 `pack`）：

| 路径 | ms/step | 相对 |
|---|---:|---:|
| 逐元素参考（`train_step_with_grad_adam_scalar`） | 8.0–8.2 | — |
| 旧两遍（`fused::backward` + `layer::adam_update`） | 2.12–2.48 | 1.00× |
| 单遍（`fused::adam_step`） | 1.70–1.85 | **1.28–1.33×（中位 1.32×）** |

`train-bench` 的 Adam 段直接复算这一行；对拍覆盖 `1×1/2×7/5×9/9×65/11×130/4×576`
× `Identity/Clipped/Soft` × 3 步，`dX`、latent、scale、m、v 与旧两遍逐位相等；
另加 `adam_step_scalar` 对 `input_grad_scalar` / `row_dot_scalar` / 逐元素 Adam 的
纯标量对拍。新单遍 4096×576 单次矩阵 **1.9953 ms**，逐元素 8.1575 ms（**4.09×**）。

第三十轮 Soft 门控（4096×576，单线程，3 步/轮，同轮交替 A/B 7 组，进程高优先级，
9 轮取最快；基线与新码同源）：

| 路径 | 旧 ms/step | 新 ms/step | 相对 |
|---|---:|---:|---:|
| `train_step`（SGD 融合前向） | 0.80 | 0.77 | **1.04×** |
| `train_step_with_grad`（带梯度 SGD 单遍） | 0.62 | 0.58 | **1.05–1.07×** |
| `train_step_with_grad_adam`（Adam 单遍） | 1.73 | 1.69 | **1.02–1.03×** |

Soft 门控原写法是 `max(0, 1-ratio²)` 后再用 `cmp(ratio,ratio,ORD)` 清 NaN；把
`0` 放到 `maxps` 的第二个操作数后，`ratio` 为 NaN 时硬件直接返回 0，与标量
`f32::max` 一致，于是省掉一条比较和一条 `and`。三条 AVX2 路径（`dense::sgd_update_row`、
`fused::backward_step`、`fused::adam_step`）同步修改；有限输入逐位不变，测试
37/37 继续通过。Adam 内核仍由 m/v 更新的 3 次除法 + `sqrt` 主导，所以倍数
明显小于两条 SGD 路径。

第三十一轮 `train_step` 逐行融合（4096×576，单线程，3 步/轮，同轮交替 A/B 7 组，
进程高优先级，9 轮取最快；基线与新码同源）：

| 路径 | 旧 ms/step | 新 ms/step | 相对 |
|---|---:|---:|---:|
| `train_step`（前向 + MSE + `dW` + scale 一遍） | 0.83 | 0.67 | **1.24×** |

拆分 `dense/row.rs`、`fused/row.rs` 后再测 5 组：旧中位 0.88 → 新 0.69（约
**1.27×**），5 组全部更快。`shape_bench` 4096×576 **0.7925→0.7007 ms（约 1.13×）**。
每步不再分配 `qdot`/`y`/`dy` 三个临时向量，`qdot`、loss、`dW` 与 scale 的算术顺序
同旧路径；对拍覆盖 6 形状 × 3 STE × 3 步，latent/scale/loss 逐位相等，测试
**38/38**。

第三十四轮把 SGD 整步的 AVX2 探测提到行循环外（4096×576，单线程，3 步/轮，
同轮交替 A/B 9 组，25 轮取最快，进程高优先级）：

| 路径 | 旧 ms/step | 新 ms/step | 相对 |
|---|---:|---:|---:|
| `train_step`（`fused::forward_step`） | 0.57（0.56–0.58） | 0.56（0.55–0.58） | **约 1.8%** |

9 组里 5 组更快、4 组持平、0 组更慢。旧路径每行都重新 `has_avx2()` 并跨
`target_feature` 调用 `forward_dot_row` / `sgd_update_row`；新路径在
`forward_step/step.rs` 里只探测一次，整步 AVX2 内核直接调用 `dense` 暴露的
`sgd_update_row_avx2`。`shape_bench` 4096×576 SGD 中位 0.4252→0.4230 ms
（4/7 略快、3/7 略慢），属噪声内，不写成加速结论。测试 **40/40**。

第三十三轮把 `q` 符号阈值复用到前向 / 带梯度 SGD（4096×576，单线程，3 步/轮，
同轮交替 A/B 7 组，25 轮取最快）：

| 路径 | 旧 ms/step | 新 ms/step | 相对 |
|---|---:|---:|---:|
| `train_step`（`fused::row`） | 0.63 | 0.58–0.60 | **1.05–1.09×** |
| `train_step_with_grad`（`fused::backward_step`） | 0.59 | 0.47–0.49 | **1.18–1.25×** |

`fused::row` 与 `backward_step` 的 `q` 同样只用于符号；把 `adam_step::q_sign` 的
`masks` 提到 `pub(crate)` 后，两条内核按行预计算 `half_s` / `-half_s` / `margin`，
块内改用阈值掩码，带内或 NaN 仍回退旧 `exact` 除法，`dX`/`qdot` 累加顺序不变。
`shape_bench` 4096×576 SGD **0.5319→0.4336 ms（1.227×）**，7/7 更快；Adam
**1.6046→1.5966 ms（1.005×）**，6/7，属噪声内。`fused/tests/threshold.rs` 直接
对拍 `fused::row` 的 ±0.5 边界；测试 **40/40**。

第三十二轮 Adam `q` 符号阈值（4096×576，单线程，3 步/轮，同轮交替 A/B 7 组，
进程高优先级，25 轮取最快）：

| 路径 | 旧 ms/step | 新 ms/step | 相对 |
|---|---:|---:|---:|
| Adam 融合 dW（`fused::adam_step`） | 1.72 | 1.61 | **1.07×** |

Adam 的 `q` 只用于 `dX`/`qdot` 的符号，不需要量化值本身；因此把 `w/s` 的除法换成
`w >= 0.5·s` / `w <= -0.5·s` 的阈值比较，只有落在阈值 ±2^-12 相对带内的 lane 才
回退原来的除法量化。带内一律走原除法，不依赖除法舍入；NaN 也走回退；`dX`/
`qdot` 的累加顺序不变。`shape_bench` 4096×576 交替 7 组：**1.7023→1.5682 ms
（约 1.09×）**，7 组全部更快；边界对拍以旧量化 `exact` 为预期，覆盖 6 个 scale
的 ±8 ulp 和随机块，完整 Adam 整步对拍仍逐位相等，测试 **39/39**。m/v 的三次
除法 + `sqrt` 未改。

精确旧基线 `8b846d4a` 的 `shape_bench` 交替 3 组：旧 2.7310 / 2.2572 / 2.2746，
新 1.7219 / 1.8348 / 1.8633；中位 **2.2746→1.8348 ms（约 1.24×）**。
第二十一轮行级 Adam 的 **2.4–2.8 ms/step（2.9–3.4×）** 是历史口径；本轮 A/B 的
旧基线是同一提交的 2.12–2.48。

多形状矩阵（`shape_bench`，按形状放大步数，9 轮取最快；SGD/Adam 都不含 `pack`）：

SGD `train_step`（融合前向）：

| shape | ms/step | 标量 ms/step | 倍数 |
|---|---:|---:|---:|
| 2×7 | 0.0001 | 0.0002 | 2.0× |
| 5×9 | 0.0001–0.0002 | 0.0005 | 3.0–4.9× |
| 9×65 | 0.0002 | 0.0034–0.0036 | 14.5–15.3× |
| 11×130 | 0.0004 | 0.0081–0.0089 | 19–20× |
| 17×576 | 0.0023–0.0024 | 0.059–0.071 | 27–30× |
| 4096×576 | 0.90–1.00 | 23.2–27.1 | 25.9–27.1× |

Adam `train_step_with_grad_adam`（单遍 `fused::adam_step`）：

| shape | 融合 ms/step | 逐元素 ms/step | 倍数 |
|---|---:|---:|---:|
| 1×1 | 0.0002 | — | 1.13× |
| 2×7 | 0.0002 | — | 1.20× |
| 5×9 | 0.0003 | — | 1.43× |
| 9×65 | 0.0007 | — | 2.93× |
| 11×130 | 0.0010 | — | 4.48× |
| 17×576 | 0.0046 | 0.0278 | 6.05× |
| 4096×576 | 1.9953 | 8.1575 | 4.09× |

SGD 的 `2×7` 只有 2.0×，仍是计时噪声；`5×9` 放大到 3.0–4.9×；`9×65` 到
`17×576` 逐级升高，4096×576 在 25.9–27.1×。Adam 的 `1×1`/`2×7` 只有 1.1–1.2×，
`5×9` 到 1.43×，`17×576` 到 6.05×，4096×576 回落到 4.09×。`1×1` 太短，计时分辨率不足，
不作为倍数证据；`9×65` 的绝对时间也只有 0.7 µs，倍数会抖。
**不能拿 4096×576 的倍数覆盖所有形状**。`shape_bench` 的 9 轮与 `train-bench`
的 25 轮是两次独立复跑，机器负载不同；绝对 ms 不跨表比较，倍数按各自标量参考算。

三条结论：

1. **并发到 4 线程见顶**（约 90–100 Gop/s），8 线程回落 15–30%：工作集 16 MB 左右，
   已经压到内存带宽，再叠超线程只是争用。
2. **软件预取对顺序访问没有收益**（多次运行在 ±5% 噪声内）：硬件预取器已经覆盖。
   它只在跨步/间接访问上才有机会——这里不是。
3. **小规模会把结论测反**：1 M trit 时线程创建开销压过计算，8 线程只有 5.4 Gop/s
   （比单线程慢 3×）。bench 默认 16 M trit 就是为了避开这个陷阱。

## STE 收敛

2×3 线性层、无噪目标、3000 步：

| 变体 | 最终 MSE | 达标（1e-4）步数 | 三值权重 |
|---|---:|---:|---|
| Identity | 0.000000 | 99 | `[[1,0,-1],[0,1,1]]` |
| Clipped | 0.000000 | 99 | 同上 |
| Soft | 0.000000 | 99 | 同上 |

**这个任务太容易，区分不了变体**——三个都收敛到同一组权重。要区分得换带噪/更大模型
（M1），当前只证明"三条路径都通"。

## 跑

```bash
cargo test -p trit-train                       # 37 个（位平面/打包/惰性 q/dW/Adam 单遍/带梯度单遍与标量回退对拍；量化/STE 的 6 个测试在 trit-learn）
cargo run -p trit-train --features bench-tools --release --bin train-bench -- --mtrits 16 --rounds 7 --ste-steps 3000
cargo run -p trit-train --features bench-tools --release --bin train-bench -- --mtrits 1 --rows 4096 --cols 576 --threads 1 --rounds 9 --train-steps 3
cargo run -p trit-train --features bench-tools --release --bin train-bench -- --mtrits 1 --rows 4096 --cols 576 --threads 1 --rounds 9 --train-steps 3 --adam-scalar
cargo run -p trit-train --features bench-tools --release --bin shape_bench
```

基准/剖析 bin（`train-bench`、`shape_bench`）默认不构建，需统一加 `--features bench-tools`。

## 边界与下一步

- 前向点积：`forward()` 走 **`fused::forward_dot`**；SGD `train_step` 走
  **`fused::forward_step`**（`forward_dot_row` + `dense::sgd_update_row` 逐行融合，
  量化点积、MSE、STE `dW`、scale 同一行）；Adam 走
  **`fused::adam_step`**（量化 + `dX`/`qdot` + latent/m/v 同一遍，scale 在 `layer/adam.rs`
  行外更新）；带梯度 SGD 走 **`fused::backward_step`**（`dX`/`qdot`+STE `dW`/scale
  同一遍），都不再构造双导轨。更快的掩码内核在 `trit-ops`，但发布图禁止实验 crate
  互相依赖 → M1 要把内核下沉到可发布 crate 再复用；本轮没有跨 crate 依赖。
- Soft STE 门控在 `dense::sgd_update_row`、`fused::backward_step`、`fused::adam_step`
  三条 AVX2 路径统一为 `max(1-ratio², 0)`，靠 `maxps` 的 NaN 语义省掉 `ordered`
  掩码；有限输入逐位不变。
- Adam 的 `q` 只用于 `dX`/`qdot` 符号，量化除法改为 ±`0.5·s` 阈值比较，阈值附近
  （±2^-12 相对带）回退原除法；m/v 的 `m/bias1`、`v/bias2` 与最终除法 + `sqrt`
  仍是主成本，未改。
- `train_step` 的 `forward_dot`、MSE、STE `dW` 与 scale 更新已压成逐行融合
  （`fused::forward_step`）；`qdot`/`y`/`dy` 不再每步分配，行数据留在缓存里。
- 反向 `dX`/`qdot`、前向、SGD `dW` 与 Adam `dW` 都已融合；`forward()`、SGD `train_step`、
  `train_step_with_grad`、Adam 四条路径都不再 `pack()`。`pack()` 只剩公开检查/对拍用途，
  `q` 缓存改为首次 `q()` 时惰性解码；训练步不读 `q`，因此不付这笔写回。
- 没有 bias/激活/多层/优化器状态（除单层 Adam 探针）；`TernaryLinear` 是探针，不是框架。
- 后续候选：KV cache 的三值压缩、AI-to-AI 三态消息格式（TriCom 类）——都还没做，
  需要先有格式规范与可复算的压缩/延迟读数。
- 前端交接（浏览器面，不是 YARA 解析前端）：`docs/HANDOFF-BITPLANE-BACKWARD-FRONTEND.md`。
