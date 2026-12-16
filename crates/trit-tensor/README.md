# trit-tensor：把矩阵乘法的“新记录”变成可复核的证书

`publish = false`，不属于稳定 API。

一个双线性矩阵乘法方案就是 `(m, n, k)` 加若干秩一项：

```text
α_s = ⟨u_s, A⟩ · ⟨v_s, B⟩        （一次标量乘）
C  += α_s · w_s
```

方案成立，当且仅当对全部六元组 `(i1, j1, j2, l2, i3, l3)` 都有
`Σ_s u_s[i1,j1] · v_s[j2,l2] · w_s[i3,l3] == δ(i1, i3)·δ(j1, j2)·δ(l2, l3)`（`m·n·k` 条对角项为 1，
其余 `m²·n²·k² − m·n·k` 条交叉项为 0）。本 crate 只做这一件事：把声明变成“逐 Brent 方程精确成立 / 不成立”，顺带给出 rank、加法数、
系数位宽和递归指数。

## 为什么不用浮点

判定只有两态。`1e-12` 的容差会把“错一个系数”放大成“近似成立”，所以全程 `i128`
有理数、每步约分，溢出直接报错。宁可拒答，不给近似。

## 用法

```bash
cargo run -p trit-tensor -- verify crates/trit-tensor/schemes/strassen_2x2x2.json
cargo run -p trit-tensor -- verify <方案.json> --json
cargo run -p trit-tensor -- scan <目录>
cargo run -p trit-tensor -- self-check
```

`scan` 递归走完整棵目录树，自动识别稠密/稀疏两种格式，逐份验证并按比值（`rank ÷ m·n·k`）
从省到贵排表；有一份验不过，退出码就是 1。目录仓库 `matmul-explicit-schemes` 的 `r07/`
29 份方案实测全过，比值最好的 0.585795（`11×25×32`，rank 5155，指数 2.655499）。

`self-check` 的当前读数（可复算）：

```text
Strassen 2×2×2：rank 7（0.875000，指数 2.807355）；加 18（线性 10 + 输出 8）；系数 ≤1 bit；8/8 三元组
朴素 2×2×2：    rank 8（1.000000，指数 3.000000）；加 4（线性 0 + 输出 4）；系数 ≤1 bit；8/8 三元组
2 级张量积：    rank 49（4×4×4，0.765625，指数 2.807355）；64/64 三元组
3 级张量积：    rank 343（8×8×8，0.669922，指数 2.807355）；512/512 三元组
```

7 乘 18 加与文献的 Strassen 计数一致；张量积每升一级，指数不变、比值按 `n³` 收缩。

## 数据格式

```json
{
  "name": "Strassen 1969",
  "m": 2, "n": 2, "k": 2,
  "terms": [
    { "u": [1, 0, 0, 1], "v": [1, 0, 0, 1], "w": [1, 0, 0, 1] }
  ]
}
```

- `u` 是 `m×n`、`v` 是 `n×k`、`w` 是 `m×k`，都按行主序摊平。
- 系数只收整数与 `"a/b"` 字符串；小数一律拒收（浮点字面量解析进来就已经失真了）。
- 维度上限 64，项数上限 8192（目录里的高分记录到 5000+ 项；实测 5155 项 1.2 秒验完），
  验证预算 `三元组数 × 项数 ≤ 1e8`。超了报错，不静默降级。
- 输出是 JSON 证书：`ok`、`rank`、`checked/total`、`additions`（拆成线性/输出）、
  `max_coeff_bits`、`ratio`、`exponent`、`first_bad`。失败时 `first_bad` 给出第一个
  不成立的三元组与实际值。

## 加法口径

- `linear_adds`：每项合成 `⟨u, A⟩`、`⟨v, B⟩` 的加，`nnz − 1`。
- `output_adds`：每个输出把各项累加的加，`Σ nnz(w) − 有项的输出个数`。
- `additions`：两者之和。Strassen 在 `2×2×2` 上是 18，朴素是 4（每个输出一次加）。

## 边界

- 只验证**给定**方案，不搜索新方案，也不做递归乘法引擎。
- `trit-gpu` 的三值 matmul 是运行期内核；这里是“方案证明”，两者不共享代码。
- 不要拿它证伪 rank 下界：本 crate 只能说明“这个分解不成立”，不能说明“不存在更小的分解”。

## 门禁

```bash
cargo test -p trit-tensor
cargo clippy -p trit-tensor --all-targets --locked -- -D warnings
cargo fmt -p trit-tensor
```
