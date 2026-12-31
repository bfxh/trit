# trit-symbolic

实验层 crate（`publish = false`）：把 Z-Hive v1.1 里**确定性符号求解**的小核搬到 `bfxh/trit`。默认整数是平衡三进制 `TritInt`（digit ∈ {-1, 0, +1}）；同一套有理数、多项式与求解器通过 `ExactInt` 泛型到四进制 `QuatInt`（符号-绝对值，digit ∈ {0,1,2,3}），用于交叉审核和速度对比。

> 不是通用 CAS，也不是完整 14 类 family 的搬运；当前是可用、可测、可审计的小核。

## 优化说明（第二轮）

在保持三/四进制两套独立实现的前提下，对热路径做了几类不改变结果的优化：

- `TritInt`/`QuatInt` 使用无 unsafe 的**栈上内联缓冲区**（最多 24 个 digit），小整数加减/求解中间值不再为每次运算分配 `Vec`；超过阈值才落到堆上。
- 平衡三进制加/减用 `[-3,3]` 小查表完成 `digit + carry`；乘法与 `mul_i64` 归一化用 `[-256,256]` 查表，避免逐位 `rem_euclid(3)` / `/3`。
- `TritInt::from_i64` 直接走 digit 循环，不再先编码成字符串再解析；`to_i64` 也直接累加后 `try_from`。
- 新增 `ExactInt::mul_i64`，`factorial` 用 O(digits) 标量乘快路径；`binomial` 去掉多余 clone。
- `Rat`：分母为 1 / 分子为 1 时跳过 `to_i128`+gcd 往返；同分母加减、整数乘除走更少临时分配的快路径。
- `Poly`：`eval` 从最高次项起算，`mul` 跳过零系数；`TritInt::cmp_abs` 比较绝对值时不再分配。

## 模块

| 文件 | 内容 |
| --- | --- |
| `src/exact_int.rs` | `ExactInt` trait：让 `Rat`/`Poly`/求解器在三进制与四进制上复用同一套代码；含 `mul_i64` 默认实现 |
| `src/trit_int.rs` | `TritInt`：平衡三进制整数，内联 24 digit + 堆溢出；查表加减/归一化；`from_i64`/`to_i64` 跟 `trit-codec::balanced` 互验；带负数排序与 `mul_i64` 回归测试 |
| `src/quat_int.rs` | `QuatInt`：四进制整数（符号-绝对值，低位在前 digit 0..3），内联 24 digit；进位/取位用 `&3`/`>>2` |
| `src/rational.rs` | `Rat<I>`：分子分母为同一进制整数的精确有理数，默认 `Rat<TritInt>`；含同分母/整数快路径 |
| `src/poly.rs` | `Poly<I>`：有理系数多项式，Horner 求值、综合除法、有理根定理、因式分解、展开、求导/积分 |
| `src/exact.rs` | 泛型 `*_in<I>` + 默认三进制包装：斐波那契/前 n 项和、阶乘、组合、素性 |
| `src/lib.rs` | 泛型 `solve_quadratic_in` / `solve_linear_2x2_in`，以及三进制/四进制包装 |
| `src/bin/zsolve.rs` | 手工 CLI 与样例 |
| `src/bin/quat_audit.rs` | 三进制 vs 四进制全量交叉审核（整数/方程/多项式/数列） |
| `src/bin/zbench.rs` | 三进制 vs 四进制微基准（release 模式） |

## 运行

```bash
cargo test -p trit-symbolic
cargo run -p trit-symbolic --bin zsolve
cargo run --release -p trit-symbolic --bin quat_audit
cargo run --release -p trit-symbolic --bin zbench
```

`quat_audit` 当前结果：206,057 项检查、0 不一致（随机整数对 20,000、二次方程 3,000、二元方程组 2,000、多项式 405、数列/组合 624）。它曾抓到一个真实 bug：`TritInt::cmp_signed` 对同长度负数比较会反向（例如 -4 被判大于 -2）；修复后加入回归测试。优化后再次审核仍为 0 不一致。

`zbench` 的第二轮结果（对比第一版）：三进制 int_add 约 3.5x、int_mul 约 1.9x、quadratic 约 2.0x、linear 约 2.3x、factor_string 约 4.2x、poly ops 约 4.5x、fib(120) 约 2.3x、factorial(100) 约 4.0x、binomial(40,20) 约 5.1x；四进制也普遍下降（factor_string / poly ops 约 3x，factorial 约 2.6x），但 fib 受内联开销影响基本持平/略慢，int_mul 持平。完整数字见项目目录 `trit_symbolic_speed_results.md`。

注意：四进制和优化后的三进制已各有胜负（三进制在 factor_string、binomial 更快；四进制在 add、mul、quadratic、linear、fib、factorial 更快；poly ops 基本持平），不再适合用「进制理论上限」来解读单个微基准。第二轮唯一没有下降的项是四进制 `fibonacci(120)`（约 +9%，数值很快超过 24 digit 内联阈值，内联复制开销略占上风）。

## 边界

- 没有浮点、没有神经网络权重；求解结果只取决于输入与精确算术。
- 大整数以对应进制 digit 自动变长，超过 24 digit 后自动使用 `Vec`；`to_i64`/`to_i128` 超范围返回 `None`。
- `isqrt_exact`、`gcd` 等辅助步骤会转到 `i128` 做范围校验；状态与多项式/有理数主体是 `TritInt`/`QuatInt`。
- 素数计数/素性判定外层循环用 `u32`/`u64` 计数器。