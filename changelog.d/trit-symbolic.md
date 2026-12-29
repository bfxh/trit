### Added（精确三进制/四进制符号求解核）

- 新增实验 crate `trit-symbolic`（`publish = false`）：平衡三进制 `TritInt`、四进制符号-绝对值 `QuatInt`、共享 `ExactInt` 抽象、精确有理数 `Rat`、多项式 `Poly`、数列/组合数（斐波那契、阶乘、二项式），以及二次方程与二元一次方程组精确求解。
- 提供 `zsolve` CLI、`quat_audit` 交叉审核器与 `zbench` 微基准；`quat_audit` 共 206,057 项三元/四元对拍检查，0 mismatch。单测 29 项全绿。
- 热路径使用 24 digit 栈上内联缓冲、加减/乘标量查表与 `ExactInt::mul_i64` 分档；release 基准中 `solve_quadratic` 469.9 ns、`solve_linear_2x2` 445.7 ns、`poly` 运算 669.9 ns（三进制），四进制 404.3 / 408.6 / 650.5 ns。
- 修复发现的三进制 `TritInt::cmp_signed` 负数同长度排序反向问题，并补回归测试；同步登记 module budget baseline。
