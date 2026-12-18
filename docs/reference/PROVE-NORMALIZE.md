# `prove --normalize`：有理函数规范形与判等

`trit prove --normalize "<expr>"` 把单个表达式化成 `Z[x…q]` 上的**最简有理式**：
分子与分母各自展开为稀疏多项式，约去整数内容与多变量最大公因子，并把分母首项归一为正。
它是既有 `prove` 判等体系从「证相等」向「给结果」的延伸：`--int` 回答
`(x^2-1)/(x-1) ≡ x+1`，`--normalize` 直接输出 `x + 1`。

给两个表达式时，`trit prove --normalize "<lhs>" "<rhs>"` 分别规范化两侧并判定：

- 两侧规范形项表完全相同：`verdict = "equivalent"`，文本输出「等价」，退出码 `0`；
- 规范形不同：`verdict = "different"`，文本输出「不等价」和一个非负整数反例点，退出码 `2`；
- 任一侧为 `unknown`，或规范形不同但有限搜索找不到非负整数反例点：`verdict = "unknown"`，
  退出码 `1`，不落无法独立复核的 `different` 证书。

数学依据：`Z[x…]` 是唯一分解整环，约尽整数内容与多项式 GCD、分母首项为正的有理式表示唯一；
两侧规范形不同即代表有理函数不同，而证书里的反例点给出可独立代入验证的正面反证。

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

cargo run --release -p trit-cli -- prove --normalize "(x^2-1)/(x-1)" "x+1"
# 左侧规范形：x + 1；右侧规范形：x + 1；判定：等价（退出 0）

cargo run --release -p trit-cli -- prove --normalize "x+1" "x+2"
# 判定：不等价（反例 x = 0, y = 0, z = 0：左 = 1，右 = 2；退出 2）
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
5. 双表达式模式两侧重复 2–4，比较规范形项表；不同时在非负整数格点上搜索反例点（先小网格、
   再确定性伪随机点），代入两侧原表达式，要求两侧分母非零且值不相等。
6. 输出规范形文本或 JSON。整数中间系数越过 `i128` 时返回 `unknown`
   （`reason.kind = "overflow"`），不静默降级。

实现位于 `crates/trit-mdd/src/ratfunc.rs`（`simplify_rat` / `gcd_poly` / `RatFunc`），
单表达式接线位于 `crates/trit-cli/src/prove/normalize.rs`，双表达式判等位于
`crates/trit-cli/src/prove/normalize_equiv.rs`。

## JSON 与证书

### 单表达式：`kind = "rational-normal-form"`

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

### 双表达式：`kind = "rational-equivalence"`

`statement.lhs/rhs` 是两侧**原表达式**；顶层与 `certificate` 内重复保存以下字段：

| 字段 | 含义 |
|---|---|
| `certificate.kind` | 固定 `"rational-equivalence"` |
| `certificate.equal` | 两侧规范形项表是否完全相等 |
| `left_vars` / `right_vars` | 两侧原表达式出现的变量名 |
| `left_cancelled` / `right_cancelled` | 两侧是否发生约分 |
| `left_text` / `right_text` | 两侧规范形显示文本 |
| `left_numerator` / `left_denominator` | 左侧规范形分子/分母稀疏项表 |
| `right_numerator` / `right_denominator` | 右侧规范形分子/分母稀疏项表 |
| `counterexample` | 仅 `different`：`{kind:"integer-witness", point:{x,y,z}, lhs, rhs}`，点是非负整数，`lhs/rhs` 是该点两侧最简有理数值 |

`--cert FILE` 写入紧凑 JSON 证书；`trit prove --check FILE` 按证书种类分派：

- `rational-normal-form`：从 `statement.lhs` 重算规范形，核对 `statement.rhs`、变量表、分子/分母项表；
- `rational-equivalence`：从 `statement.lhs/rhs` 重算两侧规范形，核对顶层与 `certificate` 的
  全部 `left_*`/`right_*` 字段及 `equal` 与 `verdict` 的一致性；`different` 还重新代入反例点，
  确认两侧有定义、不相等且记录值逐字一致；`equivalent` 若带反例直接拒绝。

任何一处不一致都退出 `1` 并给出原因；`--check` 接受合法的 `equivalent` 与 `different`。

## Lean 独立复核

### 规范形 `rational-normal-form`

`lean/TritFormal/ProveCert.lean` 的 `parseNormalize` / `verifyNormalize` +
`lean/scripts/normalize_vectors.lean` 只从证书文本解析 `statement.lhs/rhs`、顶层与
`certificate` 内的变量表、两张稀疏项表，用自己的多项式引擎重新展开两侧，校验：

- 顶层 `vars` 与 `certificate.vars` 一致，只允许 `x/y/z` 且不重复、不超过 3 个；
- 指数向量槽位固定：`x=0 / y=1 / z=2`；`vars` 只登记实际出现的变量名，不按列表位置重排；
- 顶层 `numerator/denominator` 与 `certificate` 内两张表逐项一致，分母非零；
- `lhs * den = num * lhs.den`、`rhs * den = num * rhs.den`、`lhs.num * rhs.den = rhs.num * lhs.den`。

### 判等 `rational-equivalence`

`lean/TritFormal/EquivCert.lean` + `lean/scripts/equiv_vectors.lean` 独立解析判等证书：

- 核对顶层与 `certificate` 内的 `left_*`/`right_*` 重复字段、`equal` 与 `verdict` 一致；
- 对两侧分别验证原表达式 = 规范形项表，且规范形文本解析后也等于同一有理式；
- `equivalent`：Lean 核对两侧规范形项表逐项一致（即两侧表达式等于同一有理式），门禁见 `scripts/prove_align.py`；
- `different`：Lean 核对两侧规范形项表不同，并用证书里的非负整数反例点自行代入两侧原表达式重算，核对分母非零、记录值逐字一致且两侧确实不相等（门禁：`scripts/prove_align.py`）。

### 对拍与反向注入

`scripts/prove_align.py` 现写 8 份规范形证书（含稀疏变量 `z+1`、`(z^2-y^2)/(z-y)`）与
13 份判等证书（7 份等价含约分/整数内容/可再约分/稀疏变量，6 份不等价含 `x*(x-1)*(x-2)` 反例在
`x=3`、稀疏 `z+1` vs `y+1` 与分母反例），把证书压成规范形与 Lean 输出逐字比对。反向注入 6 份
篡改证书：规范形项表系数、规范形右侧原文、稀疏变量槽位（把 z 槽挪到 y 槽）、判等项表、
判等反例记录值、把等价证书改判不等价，Lean 侧全部必须拒绝。**边界**：Lean 锚点验证规范化
等式、判等证据与反例，不实现多项式 GCD；最小性仍由 Rust `--check` 从原表达式重算规范形保证。

## 边界

- `--normalize` 接受一个或两个表达式；与 `--gf2` / `--gf3` / `--int` / `--mod-n` /
  `--witness` / `--check` / `--manifest` / `--cert-digest` 冲突。
- 双表达式 `different` 的反例搜索只在非负整数点上有界进行；若有限搜索找不到反例点，
  结论为 `unknown`（`reason.kind = "no-counterexample"`）而不是伪造证书。
- 与 `trit simplify` 不是同一件事：后者是三值布尔逻辑化简，不处理多项式或有理式。
- 结论只覆盖 `Z` 上的精确展开；`i128` 装不下时明确报 `unknown`，不会换成模结论冒充规范形。