# `prove --normalize`：有理函数规范形

`trit prove --normalize "<expr>"` 把单个表达式化成 `Z[x…q]` 上的**最简有理式**：
分子与分母各自展开为稀疏多项式，约去整数内容与多变量最大公因子，并把分母首项归一为正。
它是既有 `prove` 判等体系从「证相等」向「给结果」的延伸：`--int` 回答
`(x^2-1)/(x-1) ≡ x+1`，`--normalize` 直接输出 `x + 1`。

## 例子

```bash
cargo run --release -p trit-cli -- prove --normalize "(x^2-1)/(x-1)"
# 规范形：x + 1

cargo run --release -p trit-cli -- prove --normalize "(x^2-y^2)/(x-y)"
# 规范形：x + y

cargo run --release -p trit-cli -- prove --normalize "(2*x+2)/(4*x+4)"
# 规范形：1/2

cargo run --release -p trit-cli -- prove --normalize "(x+1)/(x+2)"
# 规范形：(x + 1)/(x + 2)   （已互素）
```

常数分数按 `分子/分母` 输出；含变量的结果在分母非 `1` 时输出 `(分子)/(分母)`，保证可被
同一套输入语法重新解析。分母为 `1` 时只输出分子。

## 算法

1. 解析表达式并检查项数下界是否超过 `--max-terms`；超过则返回 `unknown`（退出码 `1`，
   `reason.kind = "term-budget"`），不展开。
2. 按有理数四则运算规则把表达式归约为 `(num, den)`：加减通分、乘除直乘、幂对分子分母
   分别展开，任何 `Div` 的右分子恒为零时返回 `zero-denominator`。
3. 内部用 `BTreeMap<Term, i128>` 稀疏多项式做内容约分与多项式长除，按最高变量递归提取
   本原部分，再用本原伪余式序列（primitive PRS）求多变量 GCD。
4. 除以 `gcd(num, den)`（含整数内容），令分母首项系数为正；零分子规范化为 `0/1`。
5. 输出规范形文本或 JSON。整数中间系数越过 `i128` 时返回 `unknown`
   （`reason.kind = "overflow"`），不静默降级。

实现位于 `crates/trit-mdd/src/ratfunc.rs`（`simplify_rat` / `gcd_poly` / `RatFunc`），
CLI 接线位于 `crates/trit-cli/src/prove/normalize.rs`。

## JSON 与证书

`--format json` 的顶层字段：

| 字段 | 含义 |
|---|---|
| `backend` | 固定 `"normalize"` |
| `verdict` | `"simplified"` 或 `"unknown"` |
| `statement.lhs` | 原表达式 |
| `statement.rhs` | 规范化文本 |
| `vars` | 原表达式中出现的变量名（按 `x y z w u v p q` 顺序） |
| `cancelled` | 是否发生了约分（分子或分母与输入有理式不同） |
| `numerator` / `denominator` | 稀疏项表，键为指数向量、值为十进制系数串 |
| `certificate` | `{"kind": "rational-normal-form", "vars": [...], "numerator": {...}, "denominator": {...}}` |
| `reason` | 仅 `unknown` 时出现：`kind` 为 `term-budget` / `zero-denominator` / `overflow` / `inexact` / `parse` |

`--cert FILE` 写入紧凑 JSON 证书；`trit prove --check FILE` 按 `backend = "normalize"`
分派，从 `statement.lhs` 重算规范形、重新检查 `statement.rhs` 与 `certificate` 内的变量表、
分子/分母项表，一致才退出 `0`。任何一处不一致都退出 `1` 并给出原因。

## 边界

- `--normalize` 只接受一个表达式，与 `--right` / `--gf2` / `--gf3` / `--int` / `--mod-n` /
  `--witness` / `--check` / `--manifest` / `--cert-digest` 冲突。
- 与 `trit simplify` 不是同一件事：后者是三值布尔逻辑化简，不处理多项式或有理式。
- 结论只覆盖 `Z` 上的精确展开；`i128` 装不下时明确报 `unknown`，不会换成模结论冒充规范形。