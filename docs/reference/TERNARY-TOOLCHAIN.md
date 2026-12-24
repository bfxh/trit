# 三进制构建工具链（TTIR → TRB2）——定位、论文依据与边界

> 状态：**M0–M3 + 2026-11-08 补齐的 6 项遗留全部落地**（`trit-build`），有测试/实测钉住。
> 规则来源：`docs/positioning/TERNARY-BOUNDARIES.md` 的 A/B/C/D 记账；任何"更快/更省"给二进制基线。
> 本文里的论文都经过 OpenAlex 核验（DOI 可查），未核验的标"未证"。

## 0. 一句话

**不重写 LLVM，重写"三进制独有的那一层"。** LLVM/Rust 负责机器码、链接、OS、包管理；
本工具链负责三值语义（K3/Ł3/B3）、`X` 的传播与精确复核、基 3 打包与 GF(3) 检错、
以及三值产物（`TRB2` / 双导轨 Verilog / WGSL 内核）的生成与增量构建。

## 1. 论文与技术（哪些真能借）

| 来源 | DOI / 标识 | 借什么 | 不借什么 |
|---|---|---|---|
| LLVM（Lattner & Adve, CGO 2004） | `10.1109/cgo.2004.1281665` | 分层 IR + pass 契约 + "分析结果可复用" | 二进制后端（SSA、寄存器分配、指令选择） |
| MLIR（CGO 2021） | `10.1109/cgo51591.2021.9370308` | dialect 分层的 lowering 结构：TTIR → 目标方言 | 通用 GPU/张量方言栈 |
| egg（POPL 2021） | `10.1145/3434304` | e-graph 等价饱和做三值代数重写 | 直接套规则：K3 的规则逐条枚举 3^n 自证 |
| BitNet b1.58（2024） | `arXiv:2402.17764` | 三值权重的存储与推理形态（MOD/GGUF 入向） | 训练/推理性能结论 |
| 平衡三进制序列压缩（TVLSI 2019） | `10.1109/tvlsi.2019.2906678` | 基 3 打包/解包的码率与解压路径 | 硬件实现细节 |
| 组合平衡三进制数制（2018） | `10.7753/ijcatr0707.1008` | 三进制整数表示的动机 | 性能对比（无同口径基线） |
| Setun（Brusentsov, 1958） | 历史文献，无 DOI | 只作"三值机器曾真实存在"的动机 | **不作性能证据**（器件与今天不可比） |

结论：可借的是**结构**（分层 IR、pass 管线、e-graph、基 3 打包），
不能借的是**二进制后端的优化结论**——那套东西的收益建立在 2 的幂寻址和固定位宽上。

## 2. 三进制独有的是什么（先分类再说话）

- **A 语义**：`X` 是原子值。K3 下 `a & ~a = 0`（确定），B3 下才是 `X`；这个区分是布尔 + 错误码压不出来的。
- **A 复核**：任何"优化"都能被 3^n 穷举或精确传播证伪；本工具把"化简后不等价"当**构建失败**，不是警告。
- **A 打包**：5 trit/字节 = 243 ≤ 256（1.6 bit/trit），比双导轨 2 bit/trit 省 20%，比理论下限 1.585 只差 0.9%
  （这项在 `trit-codec` 已实现；M0 因发布图约束先用双导轨，见 §3）。
- **B 税**：宿主是二进制，运行前解包/查表；"原生三值器件"不存在于本机。
- **D 无关**：缓存、增量、并行调度、错误恢复——任何进制都要付。

## 3. 架构：TTIR-0 → M3（全部已实现）

```text
.tri / Verilog 子集
      │ 前端：解析 + 预算检查（3^n ≤ 上限）
      ▼
   TTIR-0：AST（K3/Ł3/B3 语义可选）
      │ pass 1：化简（代数规则，标出用到的规则）
      │ pass 2：e-graph 饱和重写（规则逐条自证；代价模型提取）
      │ pass 3：精确复核（穷举等价）
      ▼
   产物层
   ├── truth.csv      真值表（人读/对拍）
   ├── truth.tritbin  TRB2 v3：头 + 变量名 + 5 trit/字节 + GF(3) CRC-3
   ├── lookup.c       主机查表函数（交给 cc/rustc 编译 —— 边界示范）
   ├── direct.c       主机直算函数（`--backend direct|both`：线性 IR + 交换律 CSE + 常量折叠/恒等式化简 + 化简内常量否定 + CSE（含 And/Or/Xor2 结合链）+ DCE + 变量/常量叶子直写（变量复用 ≤5 次；≥6 次保留一条读取）+ 单用节点沿单用边内联（不封顶；调度与表达式展开都用显式栈）+ 根节点直接返回；取反写 `-expr`（仅子式以 `-` 开头时补括号）；二元调用一律写紧凑表索引（`3*l+r` 的基址并入索引常量；不生成 `trit_bin` helper）；生成参数用 `v/n`，单表写紧凑的 `T[]={...}`、多表合并进一个 `T[]` 并把基址写进索引，临时变量合并成一条声明；`.tri` 表达式与 Verilog 网表共用，不展开 3ⁿ 表）
   ├── design.v       双导轨 Verilog（K3/Ł3/B3 均支持）
   ├── design_tb.v    自检 testbench + expected.mem（`--verify-hdl`）
   ├── truth.wgsl     WGSL 查表内核 + truth.gpu.bin（2 bit/trit，`--emit-gpu`）
   └── build.json     输入/选项/产物哈希/复核结论
      │
      └── 驱动：内容哈希缓存（FNV-1a）+ `--check` 产物完整性
```

**产物格式（TRB2）**：
- v2（旧）：`TRB2` | version=2 | algebra u8 | nvars u8 | len u32 LE | 载荷。
- v3（现行）：`TRB2` | version=3 | algebra u8 | nvars u8 | len u32 LE | names_hash u64 LE |
  `nvars × (name_len u8 | UTF-8 名字)` | 载荷。
- 载荷 = `len` 个输出 trit ‖ CRC-3（3 个 trit），按 5 trit/字节小端打包（权重 1/3/9/27/81）。
- `names_hash` 是名字段的 FNV-1a 64；解码 v2 时列名回退 `v0..vN`。名字只允许字母/数字/`_`/`$`，
  避免写回 CSV 表头或 C 注释时逃逸。

**规范形（硬规则）**：末字节里没用到的 trit 槽为 0。否则同一张真值表会有多个字节串
（实测 27 种），「内容哈希 = 身份」就不成立。Rust 解码器、C 运行时（`TRIT_ERR_CANON`）
与 red-team 的解析器都按这条契约拒绝非规范编码。

**为什么 M0 用双导轨、M2 才换基 3**：`trit-codec`（5 trit/字节 + GF(3) CRC-3）是
`publish = false` 的实验层，而本仓发布图门禁**禁止实验 crate 互相依赖**（`trit-build` 也是实验层；门禁：`scripts/publish_graph.py`）。
M0 先做"语义/复核/增量"，打包密度留到 M2。

**M2 的取舍（如实）**：既没有把打包下沉 `trit-core`，也没有依赖 `trit-codec`，而是在
`trit-build/src/trb.rs` 写了一份**同构的精简实现**。代价是同一格式有两份代码，靠
`runtime/trit_runtime.c`（第三份、独立语言）交叉验证来兜底；codec 稳定后应统一，删掉这里的副本。

## 4. 现在能跑什么（实测，2026-10-25；TRB2 v3 行更新于 2026-11-08；直算行更新于 2026-11-26）

```bash
# 源文件：第一行非注释内容 = 表达式
printf '# demo\n(a & b) | !c\n' > demo.tri
trit build demo.tri --out out          # 默认 lean：expr.txt + truth.tritbin
trit build demo.tri --out out --full   # 需要 truth.csv/lookup.c 时加 --full
trit build demo.tri --out out          # cached=true
trit build demo.tri --out out --check  # 校验产物哈希
```

> 2026-11-29 起默认只写规范产物；`truth.csv` / `lookup.c` / `direct.c` / `design.v` 是派生面，用 `--full` 或 `--decode` 生成。

实测结果（`crates/trit-build/tests/build.rs`，3 条集成测试绿）：

| 项 | 证据 |
|---|---|
| 3 变量 → 27 行真值表 | `--full` 下 `truth.csv` 28 行（含表头）；默认 lean 用 `truth.tritbin` 或 `--decode` 取回 |
| `TRB2` 大小 | v3：19 字节固定头 + 名字段 3×(1+1) + 6 字节载荷 = **31 B**；v2（无名）17 B；M0 的 TRB1 是 35 B |
| 变量名 | v3 存原名，`--decode` 重建的 CSV 表头与原表一致；v2 回退 `v0..vN` |
| 主机对拍 | `--full` 下 `lookup.c` 用 gcc 编译后 27/27 行与 `truth.csv` 一致 |
| 直算对拍 | `direct.c`（`--backend direct --verify-c`）用 cc 编译后 **531,441/531,441** 行与 `truth.csv` 一致（12 变量，本机 0.9 s） |
| 直算 IR 优化 | 交换律规范化后镜像子式共用一个节点；`∧` / `∨` 再展平结合链、去重、排序后重建，镜像结合共用一条链；化简后再按结构 CSE 合并重新出现的同构子式；`prune_dead` 压缩孤儿并重编号；`((a & 1) & b) \| (a & b)` 由 7→3 条语句，`((a & c) & b) \| (a & (b & c))` 由 8→5 条、`direct.c` 705 B；12 变量仍 **531,441/531,441** 行通过 |
| Verilog 直算 | `.v` 源也能开 `--backend direct` 或 `both`：从选中输出反向 DFS，只降扇入锥（其它输出不进 IR）；`NAND/NOR` 落 `Not(And/Or)`、`BUF` 直接别名、`XOR2` 单独一张表；K3/Ł3/B3 各 27/27 行 cc 对拍 |
| 直算常量折叠 | 操作数全是常量的节点按 `Algebra` 现算（`Xor2` 按 `GateKind::XorClassic`），折叠后再 `prune_dead`；全常量树只剩一条 `Const` 语句，`direct.c` 不再注册任何算子表 |
| 直算恒等式化简 | 三种代数通用 `x ∧ T = x`、`x ∨ F = x`、`¬¬x = x`、`x ∧ x = x`、`x ∨ x = x`；K3/Ł3 额外做吸收律 `x ∧ F = F`、`x ∨ T = T` 与格吸收律 `x ∧ (x ∨ y) = x`，B3 因 `U ∧ F = U`、`F ∧ (F ∨ U) = U` 保留原式。别名压平后 DCE；同一 3 输入网表 16→14→12 条语句、1331→1267→1203 B（K3） |
| 直算格吸收链 | K3/Ł3 的格吸收沿同算子链传递：`Or` 沿 `Or`、`And` 沿 `And` 迭代找 `x`，遇异算子停手；`a & (a \| b \| c)` 线性 IR 6→1 条、`direct.c` 395 B、不注册算子表。B3 同式仍 6 条、806 B，保留两张表 |
| 直算公因子提取 | 三代数共同的分配格反向式 `(a ∧ b) ∨ (a ∧ c) = a ∧ (b ∨ c)` 与对偶 `(a ∨ b) ∧ (a ∨ c) = a ∨ (b ∧ c)`；只认两侧同算子节点直接相同的操作数，子式里埋的因子不猜。`(a & b) \| (a & c)` 线性 IR 6→5 条、`direct.c` 767 B；B3 同式 5 条、766 B |
| 直算 Xor2 常量律 | 按 `GateKind::XorClassic.eval`：`x ^ 0 = x`、`x ^ 1 = ¬x`、`x ^ X = X`；`x ^ x` 不化简（`X ^ X = X`）。Verilog `a ^ 1'b0` 只剩一条取变量语句、不注册 `T_XOR2` |
| 直算 Xor2 结合链 | `Xor2` 三代数都结合（任一操作数为 `U` 即 `U`，全已知走布尔异或）：展平嵌套链、按下标排序、重建左深链并共享前缀；**不去重**，`x ^ x` 在 `x = U` 时仍是 `U`。展平记录已展开内部节点，`Xor2(y, y)` 不把 `y` 展两次；镜像链 `((a ^ b) ^ c) ^ (a ^ (b ^ c))` 从 8→6 条语句、`direct.c` 751→667 B（K3）、752→668 B（B3），三代数 `--verify-c` 27/27 |
| 直算连接词常量律 | `⇒` / `⇔` 按代数分派：K3/Ł3 做 `x ⇒ T`、`F ⇒ x`；三代数共用 `T ⇒ x = x`、`x ⇔ T = x`；Ł3 额外 `x ⇒ x = T`、`x ⇔ x = T`，K3/B3 额外 `x ⇒ ¬x`、`¬x ⇒ x`、`x ⇔ X = X`；B3 的 `X ⇒ T`、`F ⇒ X` 保留原式 |
| 直算强加常量律 | `⊕` 按代数分派：K3/B3 的已知值按合取，做 `x ⊕ T = x`、`x ⊕ X = X`；Ł3 是饱和加法，做 `x ⊕ F = x`、`x ⊕ T = T`、`x ⊕ ¬x = T`；变量 `x ⊕ X` 在 Ł3 保留 |
| 直算否定归一 | `¬¬x = x` 与德摩根回收 `¬(¬a ∧ ¬b) = a ∨ b`、`¬(¬a ∨ ¬b) = a ∧ b`，三代数通用；只回收两侧都已取反的 4 节点形状为 1 节点，`!(!a & !b)` 的线性 IR 6→3 条语句、`direct.c` 631 B，单侧取反保留 |
| 直算德摩根链归一 | 在恒等式化简之前把 `¬(¬a ∧ ¬b ∧ ¬c)` 整链落 `a ∨ b ∨ c`，对偶落 `And`；只在 `Not` 直接盖住同算子链且每个叶子都是 `Not` 时命中，任一叶子不是 `Not` 就整棵保留。三代数 3×3×3 逐格对拍；`!(!a & !b & !c)` 线性 IR 9→5 条语句、`direct.c` 698 B（K3）/ 699 B（B3），不注册 `T_NOT` |
| 直算 B3 补元消去 | 只在 B3 做 `x ∧ (¬x ∨ y) = x ∧ y`、`x ∨ (¬x ∧ y) = x ∨ y`，四种操作数顺序都认；命中后重建 `x ∧ y` / `x ∨ y`，不是别名到单个操作数。K3/Ł3 在 `x = U` 处有反例 `U ∧ (U ∨ F) = U ≠ U ∧ F = F`、`U ∨ (U ∧ T) = U ≠ U ∨ T = T`，IR 逐节点保留；`a & (!a \| b)` 线性 IR 5→3 条语句、`direct.c` 636 B，只剩 `T_AND` |
| 直算 B3 毒值吸收 | 只在 B3 做 `x ∧ X = X`、`x ∨ X = X`：`U` 沾上即传染。`a & X` / `a \| X` 从 3 条语句塌成一条 `Const`、`direct.c` 386 B、不注册 `T_AND` / `T_OR`；K3 同式仍 3 条语句（629 B / 623 B），Ł3 保留 `T_AND` / `T_OR` |
| 直算化简内常量否定 | `Not(Const)` 在化简内立即折成 `Const`，父节点本遍即可看到常量；否则父节点已错过 B3 毒值吸收。B3 网表 `(~(a & 1'bx)) & b` 从 3 条语句（550 B，含 `T_AND`）收成一条 `Const`、308 B、不注册表；K3/Ł3 同式保留 `T_AND`，取反走一元负号、不再注册 `T_NOT`，三代数 `--verify-c` 均 9/9 行 |
| 直算取反锥内联（第四十四轮） | 渲染时从 `Not` 出发，把单用子式沿单用操作数递归并进父语句（从 `Not` 的操作数算起最多 3 层）；命中扇出或多用即停，子式仍单独落变量，网表扇出不复制。内联后临时变量重编号为连续 `t0..tn`。混合 `nand/nor/xnor` 网表 9 条语句、1113 B（K3）/ 1112 B（B3）；单门 `nand g(y,a,b)` 3→1 条、732→692 B（B3 731→691 B）；单门 `not g(y,a)` 2→1 条、506→486 B（B3 507→487 B）；`~((a \| b) & c)` 5→1 条、862→782 B（B3 861→781 B）；`a ^ 1'b1` 2→1 条、506→486 B；三代数 `--verify-c` 全过 |
| 直算单用节点内联（第四十七轮） | 从每个会发射的节点出发，凡 `uses==1` 的节点都并进父语句，沿单用操作数最多下钻 3 层；到边界后该节点自己发射、子树重新计深度，扇出节点仍单独落变量。`(a & b) \| c` 5→1 条、741→661 B；`((a & b) \| c) & (d \| e)` 9→1 条、876→716 B；`((a => b) <=> (!a \| b)) ^ c` 6→2 条、853→773 B；11 变量混合式 17→11 条、1405→1273 B；深链 `a & (b \| (c & (d \| (e & f))))` 11→3 条、946→784 B；三代数 `--verify-c` 3^11 行全过 |
| 直算根节点直返（第四十八轮） | 根节点不落临时变量，直接由 `return` 展开；其余单用内联规则与深度 3 不变。`(a & b) \| c` 661→641 B、1→0 条；`((a & b) \| c) & (d \| e)` 716→696 B、1→0 条；`((a => b) <=> (!a \| b)) ^ c` 773→753 B、2→1 条；11 变量混合式 1273→1251 B、11→10 条；深链 784→764 B、3→2 条；`!a` 486→466 B、1→0 条；三代数 `--verify-c` 3^11 行全过 |
| 直算取反去表（第四十九轮） | `Not` 直接写一元负号 `-(...)`，不再生成 `T_NOT[3]` 或 `trit_not()`；三种代数的 `not` 在 `-1/0/1` 上都等价于算术取负。`!a` 466→348 B、1→0 条；11 变量混合式 1251→1133 B、10 条不变；含存活取反的文件少 118 B（表 + helper + 空行），无取反文件不变；新增 `direct_c_size.rs` 六样例字节上界，三代数 `--verify-c` 3^11 行全过 |
| 直算单二元调用展开（第五十轮） | 折叠后全文只有一个二元节点时省掉 `trit_bin` helper，直接写 `T_X[(a + 1) * 3 + (b + 1)]`；两个及以上调用仍共用 helper。`a & b` 557→448 B、`a \| b` 551→442 B、`a => b` 555→446 B、`a <=> b` 558→449 B、`a ^ b` 555→446 B；`a & b \| c` 两调用保持 641 B；单调用样例统一少 109 B；三代数 `--verify-c` 单算子与 3^11 行全过 |
| 直算否定对偶与 helper 择优（第五十一轮） | 化简层把 `x ⇒ F` 改 `¬x`、`¬x ⇒ ¬y` 反证 `y ⇒ x`；`x ⇔ F` / `F ⇔ x` 改 `¬x`、`¬x ⇔ ¬y` 去双层取反，同一 `¬x ⇔ ¬x` 在 Ł3 折 `T`。渲染层同时生成 helper 版与表索引版函数体，按整篇字节数选短者；语句右值也跟随所选版本。`a <=> 0` 442→347 B、`(!a) <=> (!b)` 455→449 B、`(!(a & b)) => (!(c \| d))` 671→582 B；`(a & b) \| c` 641→545 B、`((a & b) \| c) & (d \| e)` 696→614 B、11 变量 1133→1093 B、深链 764→689 B；dense 12 项仍选 helper（1430 B，强推表索引 1446 B）；三代数穷举对拍 |
| 直算叶子临时变量消除（第五十二轮） | 变量/常量叶子不再单独落 `int8_t tN = vars[i];`；变量复用 ≤5 次直接写 `vars[i]`，≥6 次保留一条读取（临时语句约 25 B、每次引用省 5 B，6 次回本），常量叶子总是直写。非叶子仍按单用/深度 3 规则内联。11 变量 1093→893 B、深链 689→669 B、dense 12 项 1430→1254 B；其余 fixtures 不变；三代数 `--verify-c` 11 变量与 dense 全过 |
| 直算单用内联取消深度封顶（第五十三轮） | 内联决策删掉 3 层上限：凡 `uses==1` 的非叶子节点都沿单用边并进父表达式，直到叶子；扇出/多用节点仍单独落一条语句，网表扇出不复制。调度与表达式展开都改用显式栈，两万层单用链不再递归。每个单用临时语句比它的引用多至少约 20 B，所以全量内联在字节上严格更短，代价是深链和密集网变成更长的单条 `return` 表达式。深链 669→649 B、dense 12 项 1254→1174 B、高复用 9 变量样例 1003→963 B；11 变量混合式仍 893 B；三代数 `--verify-c` 上述样例全过 |
| 直算表索引化简（第五十四轮） | 表索引从 `[(l+1)*3+(r+1)]` 写成等价的 `3*l+r+4`，每个展开的二元调用少 14 B；语句右值与根展开共用同一写法。紧凑索引的每次调用固定 12 B，`trit_bin(T,l,r)` 为 19 B，直接索引恒短 7 B，helper 的约 90 B 声明无法摊平，故删除 helper 与双函数体择优。`(a & b) \| c` 545→517 B、`((a & b) \| c) & (d \| e)` 614→558 B、混合式 664→622 B、11 变量 893→753 B、深链 649→579 B、`a & b` 448→434 B、`(!a) => (!b)` 445→431 B、`(!a) <=> (!b)` 449→435 B、`(!(a & b)) => (!(c \| d))` 582→540 B；12 变量 dense 995→841 B、8 变量高复用 963→753 B；`!a` 与 `a <=> 0` 保持 347 B；三代数 `--verify-c` 全过 |
| 直算 C 词法压缩（第五十五轮） | 运算符表从 `static const int8_t T[9] = { ... };` 改成 `static const int8_t T[]={...};`，每张表少 14 B；生成参数 `vars/nvars` 缩短为 `v/n`，变量引用每次少 3 B、两处 `n` 各少 4 B；`Not` 直接写 `-expr`，只在子式以 `-` 开头时补括号，每个存活取反少 2 B。`(a & b) \| c` 517→469 B、`((a & b) \| c) & (d \| e)` 558→504 B、混合式 622→560 B、11 变量 753→665 B、深链 579→522 B、`a & b` 434→403 B、`(!a) => (!b)` 431→398 B、`(!a) <=> (!b)` 435→404 B、`(!(a & b)) => (!(c \| d))` 540→487 B、`!a` / `a <=> 0` 347→331 B；12 变量 dense 842→739 B、8 变量高复用 753→687 B；三代数 `--verify-c` 全过 |
| 直算表合并与声明压缩（第五十六轮） | 只用一张二元表时仍写 `T_AND[]`；两张及以上把用到的表按固定顺序拼成 `T[]`，索引写 `T[3*l+r+base+4]`，表名与每表声明前缀只留一份。临时变量从一条一句合并成 `int8_t t0=...,t1=...;`，首变量少 2 B、后续每个少 12 B；声明符顺序保证后式可读前变量。`(a & b) \| c` 469→429 B、`((a & b) \| c) & (d \| e)` 504→458 B、`((a => b) <=> (!a \| b)) ^ c` 560→476 B、11 变量 665→569 B、深链 522→472 B、`(!(a & b)) => (!(c \| d))` 487→445 B；单表/无表样例不变；扇出 `fan3` 574→492 B、`fan5` 610→510 B；新增 `direct_c_fanout.rs` 字节与三代数 81 行对拍 |
| 直算单表统一与头部压缩（第五十七轮） | 只含一张表时也写 `T[]`，`Table` 只留基址；单表声明与每次引用各少 3–6 B。临时变量类型 `int8_t`→`int`，值域不变、返回时隐式收窄，每个临时变量少 3 B。生成物两行头注释并成一行 `/* trit-build direct-c <代数> vars=... */`，guard 注释收成 `/* n<变量数→X */`，每个文件固定少 152 B。`(a & b) \| c` 429→277 B、`((a & b) \| c) & (d \| e)` 458→306 B、混合式 476→321 B、11 变量 569→417 B、深链 472→320 B、`(!(a & b)) => (!(c \| d))` 445→293 B、单表 `a & b` 403→243 B、`(!a) => (!b)` 398→240 B、`(!a) <=> (!b)` 404→240 B、扇出 `fan3` 492→337 B、`fan5` 510→355 B；`--verify-c` 驱动器改用 `int8_t` 原型，消除与生成函数返回类型不一致的未定义行为 |
| 直算头部与 guard 再压（第五十八轮） | 头部 `/* trit-build direct-c <代数> vars=... */` 收成 `/*<代数> v=a,b,c*/`，保留代数与槽位映射；guard 收成 `if(n<N)return 0;/*X*/`，函数签名去掉空格写成 `int8_t trit_direct(const int8_t*v,unsigned n){`。每个生成物固定少 50 B：`(a & b) \| c` 277→227 B、`((a & b) \| c) & (d \| e)` 306→256 B、混合式 321→271 B、11 变量 417→367 B、深链 320→270 B、`(!(a & b)) => (!(c \| d))` 293→243 B、`!a` / `a <=> 0` 179→129 B、`a & b` 243→193 B、`(!a) => (!b)` / `(!a) <=> (!b)` 240→190 B、扇出 `fan3` 337→287 B、`fan5` 355→305 B |
| 直算 K3 标签、无缩进与三目 guard（第五十九轮） | 头部代数名收成 `K3` / `L3` / `B3` 并删掉 `v=`，写 `/*K3 a,b,c*/`；`#include`、表声明与函数之间不再留空行；函数体去掉四空格缩进；guard 不再单独占一行，直接并进根返回 `return n<N?0:<expr>;`，`/*X*/` 注释随之消失；二元调用右操作数以 `-` 开头时把 `+-` 写成 `-`。每个生成物少 31–36 B，含负右操作数的样例再多 1 B：`(a & b) \| c` 227→195 B、`((a & b) \| c) & (d \| e)` 256→224 B、混合式 271→235 B、11 变量 367→334 B、深链 270→238 B、`!a` / `a <=> 0` 129→98 B、`a & b` 193→161 B、`(!a) => (!b)` 190→157 B、`(!a) <=> (!b)` 190→158 B、`(!(a & b)) => (!(c \| d))` 243→210 B、扇出 `fan3` 287→251 B、`fan5` 305→269 B；新增全常量无变量样例 87 B，锁定 `/*K3*/` 与无 guard 形态 |
| 直算 K3 蕴含降格与 And/Or 表复用（第六十轮） | K3 的 `a ⇒ b = ¬a ∨ b` 在化简层落成 `Or(Not(a), b)`，不再登记 `T_IMPL`；`And` 在已有 `Or` 表时借该表按德摩根 `a ∧ b = ¬(¬a ∨ ¬b)` 改写，省掉整张 9 项 `T_AND`。同一操作数的索引 `3*x+x` 收成 `4*x`；双重取反 `-(-x)` 直接消成 `x`；生成物末尾不再带换行。`(a & b) \| c` 195→172 B、`((a & b) \| c) & (d \| e)` 224→202 B、K3 混合式 235→231 B、11 变量 334→313 B、深链 238→218 B、`!a` 98→97 B、`a & b` 161→160 B、`a <=> 0` 98→97 B、`(!a) => (!b)` 157→156 B、`(!a) <=> (!b)` 158→157 B、`(!(a & b)) => (!(c \| d))` 210→186 B、扇出 `fan3` 251→230 B、`fan5` 269→245 B、全常量 87→86 B；三代数 `--verify-c` 在 e1/e3/e4/e11/fan3/fan5 全过（e4 177147 行） |
| 直算格对偶与单行类型压缩（第六十一轮） | `(p ∨ q) ⊕ (p ∧ q) = p ⊕ q` 对强加 `⊕` 与 Verilog 经典 `^` 同时成立，三代数 3×3 逐格核验；化简层只认同一对 `p/q` 的 `Or`/`And` 直接操作数，命中后重建 `Xor(p,q)` / `Xor2(p,q)`，扇出 `fan5` 从 5 条二元指令降到 3 条，`T_OR`/`T_AND` 两张表整张消失，245→185 B。生成物头注释、`typedef signed char C;`、表声明、函数签名与返回全部压成一行；去掉 `#include <stdint.h>`、参数与表的 `const`，表写 `static C T[]={...};`，统一 C99 `signed char` 返回，临时变量也写 `C tN`。各样例再少 11–26 B：`(a & b) \| c` 172→149 B、`((a & b) \| c) & (d \| e)` 202→179 B、混合式 231→205 B、11 变量 313→290 B、深链 218→195 B、`!a` / `a <=> 0` 97→86 B、`a & b` 160→137 B、`(!a) => (!b)` 156→133 B、`(!a) <=> (!b)` 157→134 B、`(!(a & b)) => (!(c \| d))` 186→163 B、`fan3` 230→204 B、`fan5` 245→162 B、全常量 86→75 B；三代数 `--verify-c` 14 个样例全过（e4 177147 行） |
| 直算头注释去变量名与签名收紧（第六十二轮） | 头注释只留代数标签 `/*K3*/`，删掉变量名表；函数签名从 `C trit_direct(const C*v,unsigned n)` 收紧为 `C trit_direct(C*v,int n)`，去掉输入指针的 `const` 与 `unsigned`。`n` 为负时 `n<N?0:` 仍 fail-closed 返回 `X`，变量名只用于诊断、不影响按 `v[i]` 索引的语义。各样例再少 11–33 B：`(a & b) \| c` 149→132 B、`((a & b) \| c) & (d \| e)` 179→158 B、混合式 205→188 B、11 变量 290→257 B、深链 195→172 B、`!a` / `a <=> 0` 86→73 B、`a & b` 137→122 B、`(!a) => (!b)` 133→118 B、`(!a) <=> (!b)` 134→119 B、`(!(a & b)) => (!(c \| d))` 163→144 B、`fan3` 204→185 B、`fan5` 162→143 B、全常量 75→64 B |
| 直算去 static 与函数名收紧（第六十三轮） | 表声明从 `static C T[]` 去掉 `static`，每张表少 7 B；生成函数名 `trit_direct` 缩成 `f`，每样例少 10 B；签名仍是 `C f(C*v,int n)`，`n` 为负时由 `n<N?0:` fail-closed 返回 `X`。带表样例少 17 B、无表样例少 10 B：`(a & b) \| c` 132→115 B、`((a & b) \| c) & (d \| e)` 158→141 B、混合式 188→171 B、11 变量 257→240 B、深链 172→155 B、`!a` / `a <=> 0` 73→63 B、`a & b` 122→105 B、`(!a) => (!b)` 118→101 B、`(!a) <=> (!b)` 119→102 B、`(!(a & b)) => (!(c \| d))` 144→127 B、`fan3` 185→168 B、`fan5` 143→126 B、全常量 64→54 B。新增 Unix C 回归直接编译生成物并断言 `f(NULL,-1)==0` 且不读输入 |
| 直算槽位 0 改写为 `*v`（第六十四轮） | 变量 0 的叶子从 `v[0]` 改写为 `*v`，仍由 `n<N?0:` 守卫保证 `n>=N` 后才解引用；变量 1 及以上继续写 `v[slot]`。所有带变量 0 的样例少 2 B，全常量无变量样例不变：`(a & b) \| c` 115→113 B、`((a & b) \| c) & (d \| e)` 141→139 B、混合式 171→169 B、11 变量 240→238 B、深链 155→153 B、`!a` / `a <=> 0` 63→61 B、`a & b` 105→103 B、`(!a) => (!b)` 101→99 B、`(!a) <=> (!b)` 102→100 B、`(!(a & b)) => (!(c \| d))` 127→125 B、`fan3` 168→166 B、`fan5` 126→124 B、全常量 54 B 不变；三代数 `--verify-c` 与字节门全过 |
| 增量 | 同源二次构建 `cached=true`，不重写产物 |
| 完整性 | 篡改 `truth.tritbin` 后 `--check` 退出非 0 |
| 复核 | 化简不等价 ⇒ 构建失败，不写任何产物 |

**编辑器支持（M0）**：`trit-lsp` 是 `.tri` 的语言服务器——诊断（与上面的前端同规则）、
运算符悬停（按当前三值语义现算 3×3 真值表）、补全、文档符号。它不复制语法/语义：
解析用 `trit_core::Parser`，真值表用 `trit_eval::eval`。用法见
[crates/trit-lsp/README.md](../../crates/trit-lsp/README.md)。

## 5. 继续靠 LLVM / Rust 的部分（刻意不自己写）

| 职责 | 归谁 | 理由 |
|---|---|---|
| 机器码生成、寄存器分配、指令选择 | LLVM / Cranelift | 与基数无关，重写只是更差 |
| 链接、目标文件格式、调试信息 | LLVM 工具链 | 平台 ABI 由二进制世界定义 |
| 主机侧执行（`lookup.c` 查表 / `direct.c` 直算、Rust harness） | cc / rustc | 三值语义已固化进表或线性 IR 的表，执行不需要三值硬件 |
| 包管理、CI、测试框架 | Cargo / GitHub Actions | 与进制无关 |
| 加密、网络、GUI | 现成库 | 与进制无关 |

**判据**：如果某项在三进制世界里和二进制世界里"要做的事一样"，就不该自己写。

## 9. 双轨并行：谁先、谁吃剩余（`--manifest`）

用户 2026-10-25 的取舍：**三进制轨（本工具）优先**，二进制轨（cargo/rustc/LLVM）用剩余槽位并发，
双方都别等对方；支持谁由 `--prefer` 决定。

| `--prefer` | 谁先 | 行为 |
|---|---|---|
| `ternary`（默认） | 三进制轨 | 三进制待办且槽位未满 ⇒ 只派三进制；二进制只在三进制排空或槽位已满时上 |
| `binary` | 二进制轨 | 镜像：三进制吃剩余 |
| `balanced` | 清单顺序 | 单 FIFO，按提交顺序 |

**不做抢占**：二进制任务跑起来不会被打断（cargo 没有安全挂起点）；
"优先"的含义只是**不派发**，不是强杀。

清单（路径相对清单文件）：

```json
{"jobs":[
  {"name":"a","kind":"ternary","source":"a.tri"},
  {"name":"lib","kind":"binary","cmd":["cargo","build","-q","-p","trit-core"]},
  {"name":"b","kind":"ternary","source":"b.tri","out":"out/b"}
]}
```

```bash
trit-build --manifest jobs.json --jobs 4 --dry-run        # 只看分配
trit-build --manifest jobs.json --jobs 4                  # 真并行
trit-build --manifest jobs.json --jobs 4 --prefer binary  # 反过来支持二进制
```

实测（本机，7 个任务 / 4 槽位：6 个 `.tri` + 1 个 `cargo build -p trit-core`）：

| 指标 | 值 |
|---|---|
| wall | **171 ms** |
| busy（各任务耗时之和） | 205 ms |
| speedup = busy/wall | 1.2× |
| 三进制单任务 | 4–8 ms（与 163 ms 的 cargo 并行，不被阻塞） |
| 失败 | 0 |

**如实说明**：M0 的三进制任务只有毫秒级，所以"总加速"只有 1.2×——收益体现在
"cargo 跑 163 ms 期间，6 个三进制构建已经全部完成"，而不是把 cargo 变快。
两侧都重（大网表 + 大 crate）时才有明显加速，那要等 M1 的真实工程。

## 10. M1 实测：Verilog 子集进三进制轨

不自己写 Verilog 解析器：直接复用 `trit-circuit::parse_verilog`（与 BLIF/AIGER 共用同一套门模型），
本工具只做"选主输出 → 3^n 仿真 → 与表达式链路对拍 → 出同样的四件产物"。

```bash
trit-build d.v --out out --expect "(a & b) | !c" --full   # full 下 CSV 可逐字节对拍
trit-build multi.v --out out --output z             # 多输出必须点名
```

**对拍判据（硬）**：Verilog 链路（`propagate`，K3/Ł3/B3）与 `.tri` 链路（`simplify` + 穷举）的
真值表**逐行相同**；不同即构建失败，不写 `build.json`。

实测（`d.v` = `(a & b) | !c`，3 输入）：

| 项 | 证据 |
|---|---|
| 行数 | 27（`options.assignments`） |
| 两条链路 | `truth.csv` **逐字节相同** |
| 错表达式 | `--expect "a | b | c"` ⇒ 退出 1、`两条链路不一致`、无 `build.json` |
| 多输出 | 不给 `--output` ⇒ 报错并列出可选输出；`--output z` ⇒ 9 行 |
| 并行清单 | `{"kind":"verilog"}` 归三进制轨，可与二进制任务同跑 |

**M1 遗留已由 M2 补上**：位级双导轨 Verilog **导出**（`--emit-verilog`）在 M2 落地，见 §11。

## 11. M2 实测：TRB2 打包 + 解码 + 双导轨导出

```bash
trit-build e.tri --out out                        # truth.tritbin 是 TRB2 v3（含变量名）
trit-build e.tri --out out --no-csv               # 省掉 truth.csv；精确值仍在 truth.tritbin
trit-build --manifest jobs.json --out out --no-csv  # 并行任务同样省略 truth.csv
trit-build --decode out/truth.tritbin --out dec   # 校验 CRC-3 + names_hash，列名原样恢复
trit-build e.tri --out out --emit-verilog         # design.v（K3/Ł3/B3 均可）
```

| 项 | 证据（本机 `cargo test -p trit-build` + 实跑） |
|---|---|
| 体积 | 3 变量 27 trit → **31 B**（v3，含 a/b/c 名字）；v2 无名编码 17 B；12 变量 → **106,346 B**（v2 106,300 B） |
| 与旧格式比 | 按 TRB1 位宽（11 + 16·⌈n/64⌉ + 8）算 12 变量 **132,883 B** ⇒ **−19.97%**；TRB1 是算的，不是同机测得（M0 实现已被替换） |
| 解码-重编码 | 3 种语义 × nvars 0..=4，`decode → encode` **逐字节相同**（含 5-trit padding）；v2 仍可解，重编码为 v3 |
| 变量名 | v3 存名字 + FNV-1a 64；`--decode` 重建的 CSV 表头与原表逐字节一致；改名字段会被 names_hash 拒绝 |
| 非法输入 | 字节 ≥243、短一字节、翻位后 CRC、`len ≠ 3^nvars`、末字节闲置槽非零、名字段截断/哈希不符 全部显式报错 |
| C 运行时 | `runtime/trit_runtime.c` **独立**实现 v2/v3 解包 + CRC-3 + names_hash；解出的 27 trit 与 `truth.csv` 逐 trit 相同 |
| 双导轨导出 | K3/Ł3/B3 都导出；`design.v` 经「测试内位级解释器」与「trit-circuit 前端回读 + propagate」两路对拍，27/27 一致，`(1,1)` 非法组合 0 行 |
| 真 HDL | `--verify-hdl` 生成自检 testbench，交 iverilog 14 + vvp 真跑（见 §13） |

**M2 仍未做（如实）**
- 格式实现仍有 Rust（`trb.rs`）+ C（`trit_runtime.c`）两份，靠交叉对拍兜底；统一到 `trit-codec` 是后账。
- 双导轨只覆盖组合逻辑子集；没有综合、时序/面积约束、门延迟模型。
- 导出的 `design.v` 只保证在 iverilog（以及本仓 `trit-circuit` 子集）里语义正确，不保证可综合风格最优。

## 12. M3 实测：位并行算表 + e-graph 重写

```bash
trit-build big.tri --out out --full   # 12 变量 = 531,441 行；下面的 CSV/lookup 读数是 full 模式
```

**位并行**：每轮同时算 64 组赋值。门语义**不手写公式**——先从 `Algebra` 取该门在 3×3
输入组合上的结果表，再按最小项铺到 pos/neg 位平面。K3/Ł3/B3 共用一份代码，
Ł3 的 t-norm、蕴含这些容易写错的地方不需要人工推公式。
行序是硬约束：`code` 以 3 为基、`0→False / 1→Unknown / 2→True`（与 `truth.csv` 的 -1/0/1 对齐）。
`trit-core::bits::Evaluator` 用的是 1↔2 对调的另一套行序，**没有复用它**。

**e-graph**：规则**先自证、后加载**——对规则里出现的 ≤3 个变量穷举 3^k 组取值，
用生产同一份 `trit_eval::eval` 比较左右两边，任何一组不等这条规则就不进图。
因此同一张规则表可以喂三种语义：蕴含消去在 K3 成立、在 Ł3 不成立，会自动只出现在 K3 的规则集里。
重写跑到**不动点**（无新合并即停；`--egraph-rounds` 上限、`--egraph-node-limit` 兜底），
提取支持 `--cost nodes|gates|area|latency` 四种代价模型；整条链再用穷举复核一次。
一轮内的多次合并先累积为 `union_raw`，轮末统一 `rebuild` 一次；`rebuild` 扫描时不再整段
clone 每个 e-class 的 kind 列表。`batch_rebuild_matches_per_union_rebuild_on_random_expressions`
用 64 个确定性随机表达式（6 变量、深度 5）加一个固定宽因子式，在三代数下分别与旧“每次
`union` 都 rebuild”的时序做逐赋值语义差分，作为批量路径的回归护栏。

release 本机多次重复（Windows 24 核，旧/新各 5 次以上，2026-12-01）：

| 项 | 旧实现（每次合并都 rebuild） | 批量 rebuild |
|---|---|---|
| 平衡式 2047 nodes / 172 e-classes / 8 轮 | 7.81–9.14 ms（中位 7.93） | **1.75–1.89 ms（中位 1.80）** |
| 宽因子式 1199 nodes / 253 e-classes / 3 轮 | 10.84–12.31 ms（中位 11.35） | **1.21–2.01 ms（中位 1.27）** |

12 变量小表达式的 e-graph 仍在 164 µs 量级，收益随一轮内合并数增长。

实测（release，**Linux 2 vCPU / 3 GB 云主机**，2026-12-02；旧 `61733f26` 与新实现最终同机各跑 3 次，`--full --threads 1`）：

| 项 | 读数 |
|---|---|
| 12 变量算表 | 标量 **403.8 ms** → 位并行 1 线程 **32.7 ms** → 2 线程 **18.1 ms**（对单线程位并行 **1.8×**） |
| e-graph | 饱和 true；清单记录 rounds / e-nodes / cost / nodes；默认 64 轮上限通常 2–3 轮收敛 |
| 化简 / 重写 / 等价复核 | 18.7 µs / 141.8 µs / 17.4 ms |
| `truth.csv` / `lookup.c` 渲染 | **51.6–51.8 ms（19.56 MB）/ 1.59–1.64 ms**（64 KiB 分块，`io::sink` 只收字节）；旧整串 **57.3–58.4 ms / 1.22–1.33 ms**。`render→Vec` 62.4 ms 是基准额外做一次 19.56 MB 拷贝，不是文件写路径 |
| 12 变量 `--full` 峰值 WorkingSet | **27,456–27,712 KB → 6,500–6,656 KB**（旧/新各 3 次，`/proc/<pid>/status` VmHWM） |
| CLI 端到端（12 变量，冷缓存） | **824 / 805 / 823 ms → 238 / 232 / 249 ms**；中位 **823 → 238 ms**（约 3.5×）。差异主要来自大文件 gzip 从默认档降到快速档 |
| 缓存占盘（同一次 12 变量 full） | **2,065,204 B → 3,899,187 B**（+1.83 MB）；用缓存空间换冷构建时间 |
| 产物 | 与改动前**逐字节相同**：12 变量 full 的 4 个产物 SHA-256 一致；3 变量 `--backend both --emit-verilog` 的 6 个产物（含 `direct.c`、`design.v`）也逐字节一致 |
| 规则集 | 18 条；K3 过 17 条，Ł3 少 `implies-elim`，B3 少吸收律——全部逐条自证 |

**顺带修正的语义坑**：`Expr::Xor` 在本仓是**强加法 ⊕**，K3/B3 下 U 传染
（`F ⊕ U = U`，而格运算 `F ∧ U = F`）。M2 的双导轨导出按布尔异或写，导出的 `design.v`
与 `truth.csv` 对不上；M3 修正并补了 `^` 的导出对拍用例。

**M3 边界（2026-12-02 更新）**
- full 模式算表不是瓶颈：端到端仍含 CSV / `lookup.c` 渲染、临时文件落盘、gzip、FNV 哈希与 manifest 写盘；默认 lean 模式跳过 CSV/lookup 后只剩算表、TRB2 编码与 manifest。
- 多线程按行切块，没有按 e-class 切分。e-graph 已加按根算子的 e-matching 头索引：小图（<512 classes）保持全扫描，大图用头掩码跳过无关规则；8191 nodes / 11060 e-classes 的唯一树从 28.4–29.1 ms 降到 26.5–27.9 ms（约 4–9%），172 classes 的小图仍有约 3% 索引维护开销。规则/class 的触发顺序保持不变，避免节点上限下出现不同饱和结果。
- 代价模型已有 nodes/gates/area/latency。area 是归一化半单位（NOT=1、AND/OR=2、XOR/IMPLIES=4、EQUIV=6），latency 是门级深度；两者都不是工艺库校准值，没有功耗权重。

**流式产物边界（更新）**：`truth.csv` / `lookup.c` 仍按 64 KiB 分块写，临时文件边写边算 FNV，缓存 blob 从临时文件流式 gzip/复制。12 变量 full 峰值在 Linux 上从 27.5–27.7 MB 降到 6.5–6.7 MB；大文件 gzip 改快速档后，冷构建中位从 823 ms 降到 238 ms，缓存占盘从 2.07 MB 增到 3.90 MB。

## 13. 2026-11-08 补齐的 6 项（实测）

六项都是原「未做/未证」清单里的条目，现在有代码、测试与同机读数：

| # | 缺口 | 现在怎么做 | 判据 / 读数 |
|---|---|---|---|
| 1 | `--decode` 不恢复变量名 | TRB2 **v3**：固定头 + `names_hash` + 名字段；Rust/C/red-team 三份解码器同步 | 3 变量 31 B（v2 17 B）；12 变量 106,346 B；解码 CSV 表头逐字节还原；改名字段必红 |
| 2 | Ł3/B3 不能导 Verilog | 从该语义的 3×3 真值表**合成两轨 DNF**；K3 仍用手写少门公式 | 三语义 × 10 组表达式：位级解释器 + `trit-circuit` 回读 + iverilog 三路对拍 |
| 3 | 无 HDL 仿真器 | `--verify-hdl`：生成数组循环的 testbench + `expected.mem`，调 iverilog/vvp | iverilog **14.0**，K3/Ł3/B3 各 27 行全过；故意写坏的 design 触发 `MISMATCH` 退出非 0 |
| 4 | GPU 导出未做 | `--emit-gpu`：`truth.wgsl` 查表内核 + `truth.gpu.bin`（TGPU，2 bit/trit）+ `truth_gpu.json` | wgpu 真机（RTX 4060 Ti）三语义逐 code 对拍；越界 code 输出 0 |
| 5 | e-graph 无饱和/代价 | 跑到不动点（轮数/节点上限兜底），清单报 `saturated`/`rounds`/`eNodes`；`--cost nodes|gates|area|latency` | 同一 e-class：nodes/latency 选 `a≡b`（3 节点 / 深度 1），gates/area 选 `(a∧b)∧c`（2 门 / 面积 4 半单位）——测试钉住 |
| 6 | 位并行单线程 | 按 64 行对齐切块，`std::thread` 并行；`--threads 0` 自动 | 12 变量：23.7 ms → **3.74 ms（6.3×）**；1/2/3/4/8/auto 线程逐 trit 相同 |

`--verify-hdl` 默认仍全量跑 `3^n` 行；交互调试可设 `TRIT_HDL_SAMPLE=N`，按
`ceil(rows/N)` 步长抽样约 N 行，并补检末行。抽样只缩短 HDL 侧仿真，Rust 真值表照旧全量。

```bash
# 3) 真 HDL（本机 iverilog 14；没有则测试自动跳过）
cargo test -p trit-build --test build_lower hdl
trit-build e.tri --out out --verify-hdl --algebra bochvar

# 4) 真 GPU 对拍（需要 wgpu feature 与可用 adapter）
cargo test -p trit-build --features gpu --bin trit-build gpu:: -- --nocapture

# 5) 代价模型 / 饱和状态
trit-build e.tri --out out --cost gates
jq '.verified.egraph' out/build.json

# 6) 线程数不影响产物
trit-build big.tri --out out --threads 1 --full
trit-build big.tri --out out2 --threads 8 --full
cmp out/truth.csv out2/truth.csv && cmp out/truth.tritbin out2/truth.tritbin
```

**仍然不主张的**：GPU 导出是**查表内核**，不是把表达式综合成门级 GPU 电路；HDL 只跑
iverilog 结构级仿真，没有综合/时序收敛；端到端构建仍被 19.6 MB CSV 写盘主导。

## 14. 构建产物：默认 lean + 内容寻址 blob + gzip（2026-11-29 落地）

构建存储现在分两层：**产物层**和**缓存层**。产物层默认只写规范产物；缓存层不追求“多存历史”，追求“同内容只存一次、能压、能回收”。

```bash
trit-build big.tri --out out              # 默认 lean：expr.txt + truth.tritbin + build.json
trit-build big.tri --out out --full       # 额外写 CSV/lookup.c/direct.c 等派生面
trit-build big.tri --out out --compact    # 显式 lean（默认行为，保留兼容）
trit-build big.tri --out out --no-cache   # 一次性构建：只写 out/，不写 .trit-cache
trit-build --cache stats --out out        # 逻辑/唯一/实际字节、manifest 数/字节、去重/压缩节省
trit-build --cache gc --out out           # 删没有 manifest 引用的 blob
trit-build --cache prune --cache-keep 64 --out out  # 只留最近 64 份 manifest，再回收旧 blob
trit-build --cache prune --cache-max-bytes 1073741824 --out out  # 按 blob 存储字节预算回收旧 manifest
trit-build --cache top --cache-top 10 --out out     # 按 stored 字节列出最大的 10 个 blob
trit-build big.tri --out out --cache-prune-after --cache-keep 64  # 构建成功后顺手 prune
trit-build big.tri --out out --cache-prune-after --cache-max-bytes 536870912  # 构建后压到 512 MiB
trit-build big.tri --out out --full --compress-text  # truth.csv.gz + lookup.c.gz；解压后逐字节等于文本产物
trit-build --decode out/truth.tritbin --out dec  # 用规范产物重生成 CSV/lookup.c
```

实现口径：

- `<out>/.trit-cache/blobs/<hash>[.gz]` 是内容寻址 blob；相同内容只写一次。
- 文本产物 gzip 冷存；压缩不划算时存 raw。大文件（≥4 MiB）用快速 gzip 档，12 变量 `truth.csv` 冷构建因此从 823 ms 降到 238 ms，代价是缓存占盘 2.07 MB → 3.90 MB。
- **`--compress-text`**：把 `truth.csv` / `lookup.c` 分别写成 `truth.csv.gz` / `lookup.c.gz`，不另留未压缩副本；`truth.tritbin` 仍是规范二进制。gzip 的 mtime 固定为 0，同一输入产物逐字节可复现。`--verify-c` 要逐行读 `truth.csv`，与 `--compress-text` 互斥并直接报错。
- 压缩文本只改编码，不改内容：测试用 `flate2::read::GzDecoder` 解压后与普通 full 构建的 `truth.csv` / `lookup.c` 做逐字节比较。
- `build.json` / `.trit-cache/<key>.json` 的每个产物记录 `bytes / hash / stored`。
- 产物缺失时 `cache_hit` 从 blob 物化；产物被篡改仍判 miss，走重建。
- `.trit-cache/<key>.json` 会随源/选项变化累积；`--cache gc` 会把旧清单当引用，blob 永远删不掉。`--cache prune --cache-keep N` 按 mtime 只留最新 N 份清单，再回收无引用 blob；`--cache-max-bytes M` 再按“最新清单优先 + 唯一 blob 存储字节”压到预算内（第一份超大清单仍保留，不会把缓存清空）；`build.json` 不在缓存目录，不动。
- **`--no-cache`**：一次性构建只把产物写进 `out/`，不建 `.trit-cache`、不写 manifest；适合 CI/演示/明确不二次构建的场景。产物与普通构建逐字节一致，只是 `stored` 字段退化为原始字节。
- **`--cache top --cache-top N`**：按 `stored` 字节降序列出最大 blob，附 `encoding` 和引用它的 manifest 数；只读，不删。
- **`--cache-prune-after`**：构建成功后按 `--cache-keep` / `--cache-max-bytes` 顺手执行 prune；默认关闭，避免普通构建误删别的 worktree 仍需要的缓存。
- `.tri` 路径上 `--expect` / `--output` 不参与产物，缓存键已按源类型归一化，不再为同一源生成多份等价 manifest；Verilog 路径仍保留这两个键。
- **`--verify-c` / `--verify-hdl` 都不进缓存键**：命中后补跑请求的验证。C 对拍写回 `verified.c`；HDL 从 `truth.tritbin` 重建 `design_tb.v` / `expected.mem` 后跑 iverilog，写回 `verified.hdl`。`--verify-hdl` 与 `--emit-verilog` 共用 `design.v` 的缓存键；tb/mem 只在这次验证时生成，不再让验证意图分裂产物缓存。
- **默认 lean**：只产出 `expr.txt` + `truth.tritbin` + `build.json`，连 CSV 序列化都跳过。
- **`--full`**：写 `truth.csv` / `lookup.c` / `direct.c` / `design.v` 等派生面；`--emit-verilog` / `--verify-hdl` / `--emit-gpu` / `--verify-c` / `--backend direct|both` 会自动回到 full。
- `--compact` 是默认 lean 的显式写法；显式 `--compact` 与上述派生面同用会报错，不会静默丢产物。
- `--backend table` 本身不强制 full：默认 lean 下只出规范产物；要 `lookup.c` 就加 `--full`。

实测（10 变量 `a & b & ... & j`，3^10 = 59,049 行，本机 NTFS）：

| 指标 | 读数 |
|---|---|
| 默认 lean 产物（`expr.txt` + `truth.tritbin` + `build.json`） | **12,990 B（12.7 KiB）**；本机 debug 单次 67.9 ms |
| `--full` 产物（table 后端，含 CSV/lookup） | **2,166,506 B（2.07 MiB）**；本机 debug 单次 239.3 ms |
| lean / full | **0.60%**（省约 2.05 MiB；时间约 1/3.5，主要省掉 CSV 序列化） |
| 完整构建的缓存统计 | 逻辑 2,165,662 B / 实际 blob 218,419 B |
| lean 的缓存统计 | 逻辑 12,286 B / 实际 blob 424 B |
| 同源第二次构建（table → both） | 逻辑 4,331,598 B / 实际 blob 218,603 B；去重 2,165,662 B |

（67.9 ms / 239.3 ms 是同机 debug 单次读数，只说明 lean 省掉了 CSV 序列化与写盘，不作为性能承诺。）

边界（如实）：

- **默认 lean 不写 `truth.csv` / `lookup.c`**；要人读或 C 主机侧产物就加 `--full`，或用 `--decode` 从 `truth.tritbin` 重生成。
- 缓存层只省“重复/历史 blob”，不替代产物本身；单次构建的总落盘由 lean/full 决定。
- gzip 对 CSV/C 文本收益大；`truth.tritbin` 虽然是 5 trit/字节，10 变量实测 12,286 B → 424 B（真值表很规整、冗余高），换成高熵载荷压缩比会下来，按实测算，不按文件类型拍脑袋。
- 缓存仍是本地单机 CAS；跨机共享要另接远端 CAS，manifest 格式不用改。

测试：

```bash
cargo test -p trit-build --test build_core build::
# 覆盖：默认 lean、--full 产物、--decode 重生成、删产物从 blob 还原、
#       篡改产物仍 miss、cache stats 压缩/去重读数、cache gc 删未引用 blob、
#       cache prune 保留最新 manifest 并回收旧 blob、cache top 按 stored 排序、
#       --no-cache 不建缓存目录、--cache-prune-after 构建后回收、.tri 忽略选项不裂键
#       --verify-c 命中同一 both 产物后补跑 C 对拍（Unix）
#       --verify-hdl 命中 --emit-verilog 的 design.v 后重建 tb/mem 并真跑 iverilog
#       --cache-max-bytes 在 keep 上限内按体积预算回收旧 manifest
```

### 14.1 cargo 层：SAT 依赖可选 + `lean` 构建档（2026-11-29 落地）

产物层之外，编 `trit-build` 本身也砍了三刀。

**（1）`trit-circuit` 的 SAT 能力收进 `sat` feature。** 默认仍开，`trit-cli`、ATPG/bridge 行为不变；`trit-build` 以 `default-features = false` 消费，只拿 `parse_verilog` / `to_verilog` / `Circuit` / `propagate` 这些基础 API：

- `atpg`、`bridge`、`coverage`、`sat_cnf`、`circuit/xpessimism` 及其 re-export 全部 `#[cfg(feature = "sat")]`。
- 关 SAT 后 `trit-circuit` 依赖树（含根包）**53 → 20**（少 33 个）：`varisat` 及其传递的 `regex`、`syn 1`、`thiserror 1`、`leb128` 等不再进图。
- 口径：`cargo tree -p <crate> --locked --edges normal --prefix none` 去重计数；同一 crate 的不同版本分别计。

**（2）`trit-build` 的 `clap` 改成最小可用集。** `default-features = false`，只留 `std / derive / help / usage / error-context / suggestions`，去掉彩色终端链（`anstream`、`anstyle-parse/query/wincon`、`colorchoice`、`windows-sys` 等；`anstyle` 基础类型还在）：

- `trit-build` 依赖树（含根包）**50 → 39**，少 11 个包；`--help`、未知参数提示、`tip: a similar argument exists` 都保留，只是不再上色。
- 关 SAT + 最小 `clap` 后，`cargo tree` 里已没有 `varisat`，也没有 `anstream`。

**（3）根 `Cargo.toml` 新增 `[profile.lean]`。** 继承 `dev`，但 `incremental = false`、`debug = false`；日常 `dev` 仍保留增量缓存，`lean` 只给 CI / 产物构建 / 存储测量用：

```bash
cargo build --profile lean -p trit-build
```

本机隔离 target 干净构建 `trit-build`（**单包口径，不是全工作区**）：

| 构建档 | target | 说明 |
|---|---|---|
| `dev`（无 SAT + 最小 clap） | **211.8 MiB** | `debug = "line-tables-only"`，有增量缓存 |
| `lean`（无 SAT + 最小 clap） | **114.9 MiB** | 无增量、无本仓 debug，比 dev 再少 45.8% |

改造前同口径 `dev` 记录为 **327.8 MiB**；与当前 211.8 MiB 比约 **−35%**，但机器负载与 sccache 状态不同，只作体积参考，不当作严格 A/B。时间上 `lean` 干净构建 13.31s 是 sccache 暖缓存读数；sccache 的 `SCCACHE_BASEDIRS` 现已补上 本仓源码根 和 8 个 worktree 源码根（此前只列 target 根），避免源码绝对路径不同导致跨 worktree 键不同；2026-11-29 复测 38 个请求仍主要因 `multiple input files` / `incremental` / `crate-type (bin)` 不可缓存，因此不宣称命中率提升（见 `docs/engineering/BUILD-PERF.md` §3）。

全工作区的主 target 在 仓库外的主 target（`$CARGO_TARGET_DIR/trit`），当前约 **2.0 GiB**（清理 `trit-build` 旧产物后复测），其中仍含 `debug/incremental` 与 `debug/deps`；`lean` 档不产生增量目录，是压增量缓存的正路。默认 `dev` 为了改一行重编不变慢，保留增量。过期根 仓库内旧 `target/`（963.7 MiB，`.cargo/config.toml` 生效前的遗留）已 `cargo clean` 删除；外部 clone 的同名 target 曾记录 **31.2 GB** 孤儿 target 并删除；2026-11-29 复查同名目录再次出现（约 1.5 GiB），对应 外部 clone 的外部 clone 仍有进程在合并 PR，因此保留未动，不再拿当前仓库的 worktree 清单直接判孤儿。两份测量用 target 已删；本轮主 target 因清理 `trit-build` 旧产物从 2.53 GiB 降到约 2.0 GiB。清理后 该盘从 0 GiB 余量回到 **78.2 GiB**。

孤儿 target 的防复发入口：`python scripts/wt_target.py --orphans` 只报告既没有同名 worktree、也没有同名代码检出的 `trit-*` target；`--prune-orphans` 才显式删除。2026-11-29 实测报告 0 个候选，外部 clone 未被误判。

`wt_target.py` 同时承担构建缓存巡检：`--status --sizes --cache-report` 报告 `.trit-cache` 目录、manifest 数和体积；`--prune-caches --cache-keep N [--cache-max-bytes M]` 才显式调用 `trit-build --cache prune`。公共 CI 不持久化 `out/`，不跑真实 prune；`.github/workflows/ci.yml` 无条件跑 `wt_target --self-test`，把 prune 参数拼装和失败分支纳入门禁。

测试与检查：

- `cargo check -p trit-build --locked`：通过，无 warning。
- `cargo test -p trit-build --locked`：**227 passed / 1 ignored**（Windows；Unix 另有 1 个 `--verify-c` 缓存命中测试）。覆盖 `cache_prune`、`cache_top`、`--cache-max-bytes`、`--no-cache`、`--cache-prune-after`、`.tri` 缓存键归一化、HDL 缓存命中补跑；新增 36 个测试含 54 组随机表达式 × 独立 oracle 对拍、缓存多清单/预算/损坏恢复、CLI 契约。
- `cargo test -p trit-circuit`（默认 SAT）：lib **215 passed**，integration 另 1 + 6 passed。
- `cargo test -p trit-circuit --no-default-features`：lib **177 passed**，integration 另 1 passed；SAT 专用 bench/example/fuzz target 由 `required-features` 跳过。
- `cargo clippy -p trit-circuit --no-default-features --all-targets -- -D warnings`：通过。
- `cargo clippy -p trit-build -- -D warnings`：通过；`cargo clippy -p trit-build --all-targets -- -D warnings` 也通过（2026-11-29 复验，`hdl` 测试 target 已不再是缺口）。
- `python scripts/wt_target.py --self-test`：**27/27 passed**（含外部 clone 不被判孤儿、`--prune-orphans` 只删候选、`.trit-cache` 递归扫描/跳过 target/.git、假 `trit-build` 的 prune 参数拼装与缺二进制分支）；`--orphans` 实测 0 个候选。
- `cargo fmt --all -- --check` 的唯一 diff 在 `crates/trit-policy/tests/frontier_design.rs`，是既存未格式化，不是本次改动。

边界：

- `trit-circuit` 的默认 feature 仍是 `sat`；只有明确不需要 ATPG/bridge/X-pessimism 的消费者才该关，关了之后这些 API 不存在。
- `lean` 是**额外档位**，不改默认 `dev` 的增量行为；要用它就得显式 `--profile lean`。
- `clap` 最小集没有 `color`；帮助、用法、错误上下文、拼写建议仍在，只是终端输出不上色。要颜色时给 `trit-build` 的 `clap` 加回 `color` feature。
- 这次裁的是 SAT + clap 终端链，没有动 `wgpu`；GPU 仍是 `--features gpu` 显式开启。

## 15. 2026-12-02 后续：性能回收、证据矩阵、e-matching 与成本模型

### 15.1 性能回收

Linux 2 vCPU / 3 GB，`--full --threads 1`，12 变量 531,441 行，旧 `61733f26` 与新实现最终各 3 次：

- 端到端：旧 824 / 805 / 823 ms，新 238 / 232 / 249 ms；中位 **823 → 238 ms**。
- 峰值 VmHWM：旧 27,456–27,712 KB，新 6,500–6,656 KB。
- 渲染：`truth.csv` render→sink 51.6–51.8 ms（19,567,883 B），旧整串 57.3–58.4 ms；`lookup.c` 1.59–1.64 ms，旧 1.22–1.33 ms。`render→Vec` 62.4 ms 是基准额外拷贝，不是产物写盘。
- 缓存占盘：2,065,204 B → 3,899,187 B。大文件（≥4 MiB）gzip 用快速档；这是时间换空间的明确 tradeoff。
- 正常 `--full` 产物与改动前逐字节相同（`expr.txt` / `truth.tritbin` / `truth.csv` / `lookup.c`）。

### 15.2 产物证据矩阵

`crates/trit-build/tests/artifact_matrix.rs`：

- 3/6 变量 × `table`/`direct`/`both` × 冷缓存/热缓存/输出损坏/缓存 blob 损坏，默认门禁跑；12 变量同矩阵标 `#[ignore]`，用 `--ignored` 复算，最终实测 12.21 s。
- 同一源在三个后端下，`truth.csv` 与 `truth.tritbin` 哈希一致；热缓存命中；输出损坏让 `--check` 变红并重建；blob 损坏后重建能再次命中。
- `artifacts/tables.rs` 新增 64 KiB 分块边界单测：8 变量 CSV / 10 变量 lookup 都跨过块边界，分块输出与一次性输出逐字节相同；2 变量 CSV 另有手写期望表。

### 15.3 e-matching 头索引

`egraph/index.rs` 维护每个根 class 的头算子位图（Not / And / Or / Xor / Implies / Equiv）和候选列表；`rewrite_with` 仍按 class 升序、规则表顺序触发，只在 class 数 ≥512 时用头掩码跳过不可能匹配的规则，因此节点上限下的饱和结果不因索引改变。

- 唯一树：4096 leaves / 8191 nodes / 11060 e-classes，旧 28.4–29.1 ms → 新 26.5–27.9 ms（约 4–9%）。
- 小图 172 classes 仍有约 3% 维护开销（1.96→2.03 ms），所以设了 512 的启用阈值；索引不是完整 join 索引，嵌套匹配仍逐 e-node。

### 15.4 area / latency

`--cost area|latency` 已进 CLI、`build.json` 与 `expr.txt`：

- `area`：NOT=1、AND/OR=2、XOR/IMPLIES=4、EQUIV=6 的半单位归一化面积；变量/常量为 0。
- `latency`：叶 0，NOT=1，二元门=1+max(左右)，即最长门级数。
- 同一 e-class 的测试：nodes/latency 选 `a≡b`，gates/area 选 `(a∧b)∧c`；四种模型的报告代价都回算一致。
- 这是相对模型，不是标准单元库的硅面积或时序签核。

### 15.5 可选压缩文本产物

`--compress-text` 写 `truth.csv.gz` / `lookup.c.gz`，不写未压缩副本；`truth.tritbin` 仍是规范二进制。测试用 `GzDecoder` 解压后与普通 full 产物逐字节比较，并验证两次构建的 gzip 哈希相同；`--verify-c` 与压缩互斥，避免读到 `.gz` 却按文本行解析；`--manifest` 的 ternary 任务同样透传 `--compress-text`，并有集成测试。

## 6. 阶段与验收

| 阶段 | 内容 | 验收判据 |
|---|---|---|
| **M0（已完成）** | `.tri` → 化简 + 穷举复核 → TRB1/CSV/C + 缓存 | 3 条集成测试；C 主机 27/27 对拍；`--check` 篡改必红 |
| **M1（已完成）** | Verilog 子集**读入** + 双链路对拍 + 并行清单 + 双导轨**导出** | 两条链路逐行一致 ✅；导出与真值表逐 trit 一致 ✅（§11） |
| **M2（已完成）** | 基 3 打包 + GF(3) CRC-3、TRB2 解码器（`--decode`）+ C 运行时、`--emit-verilog` | 解码-重编码逐字节相同 ✅；非法字节显式报错 ✅；体积基线 20% ↓ ✅；C 运行时逐 trit 对拍 ✅ |
| **M2.1（2026-11-08 补齐）** | TRB2 v3 变量名、Ł3/B3 双导轨、HDL 真仿真、GPU（WGSL）导出 | 名字还原 ✅；三语义回读 ✅；iverilog 14 真跑 ✅；RTX 4060 Ti wgpu 对拍 ✅（§13） |
| **M3（已完成）** | e-graph 重写（规则逐条 3^n 自证）+ 位并行算表替掉逐赋值穷举 | 规则自证 100%（不过就不加载）✅；产物与 M2 逐字节相同 ✅；12 变量算表 299→23.8 ms ✅（§12） |
| **M3.1（2026-11-08 补齐）** | e-graph 饱和求解 + `nodes/gates` 代价模型、位并行多线程 | 饱和状态进清单 ✅；两种模型选出不同表达式 ✅；12 变量 23.7→3.74 ms（6.3×）✅（§13） |
| **M3.2（2026-12-02）** | 产物性能回收 + 3/6/12 后端/缓存矩阵 + e-matching 头索引 + area/latency + 可选 `.gz` 文本 | 12 变量冷构建中位 823→238 ms，峰值 27.5–27.7→6.5–6.7 MB；产物逐字节不变；12 变量矩阵通过 ✅（§15） |

## 7. 不做什么

- **不做二进制后端**：没有三值硬件之前，ILP/寄存器分配/向量化都该留给 LLVM。
- **不做通用语言**：`.tri` 只是一种“可复核的三值表达式”，语法故意最小；扩展要等真实 Verilog 前端。
- **不承诺速度**：本工具的收益是“更小、可查错、可复核”，不是“更快”。任何速度声明给同机基线。
- **不把 `X` 当 `-1`**：这是 `TERNARY-BOUNDARIES.md` 的硬规则，工具层同样适用。

## 8. 未验证清单

- 真实 Verilog 工程的 M1 前端（端口/时序/多驱动）未做；当前只覆盖组合逻辑子集。
- `direct.c` 的 Verilog 链路同样只覆盖组合子集与单一选中输出（多输出需 `--output`），
  不做综合/门级优化；网表里有多个驱动或组合环时显式报错，不猜。
  常量折叠只折「操作数全是常量」的节点；化简内把 `Not(Const)` 立即折成常量，让父节点本遍看到它，
  不另设回折 pass，也不把 `U` 推广到其他二元算子；恒等式化简做三代数通用的
  `x ∧ T`、`x ∨ F`、双重否定、幂等律，K3/Ł3 额外做吸收律与格吸收律，B3 的反例
  （`U ∧ F = U`、`F ∧ (F ∨ U) = U`）明确保留原式；格吸收只沿同算子链传递，
  遇异算子停手，不猜「子式里含 x」；公因子只提两侧直接相同的操作数，不往子式里挖；B3 另有只在毒值语义成立的
  补元消去 `x ∧ (¬x ∨ y) = x ∧ y`、`x ∨ (¬x ∧ y) = x ∨ y`，K3/Ł3 不适用；B3 的
  `x ∧ X` / `x ∨ X` 直接吸收成 `X`，K3 的 `F ∧ X = F` 与 Ł3 的 `F ∧ X = F` / `T ∨ X = T`
  保留原式；`Xor2` 只做常量律，不做 `x ^ x`；
  `⇒` / `⇔` 只做减少节点的常量律，B3 的 `X ⇒ T`、`F ⇒ X` 与 Ł3 的 `x ⇒ ¬x` 保留原式；
  `⊕` 只做单位元/吸收元，K3/B3 的 `x ⊕ F` 与 Ł3 的 `x ⊕ X` 保留原式；二元德摩根只回收
  两侧操作数都已取反的形状，单侧取反仍保留 `Not`；三叶以上的同算子链由化简前的
  `negchain` 整体归一，但要求每个叶子都已经是 `Not`，不猜子式里含取反；它在 CSE 之前跑，
  链遍历对同算子节点做 visited 去重，重复子式不会反复下钻，代价随当前外层 `Not` 的链节点线性；
  结合链规范化：`∧` / `∨` 展平、去重、排序；Verilog `^`（`Xor2`）只展平、排序、共享前缀，
  不去重；不把 `⊕` / `⇔` 当成可结合的算子。渲染阶段从每个会发射的节点出发把
  `uses==1` 的子式沿单用操作数并进父语句，不设深度上限；根节点直接 `return` 展开；
  命中扇出或多用即停；变量/常量叶子直接重写，变量复用 ≥6 次时保留一条读取，
  剩余临时变量重编号为连续 `t0..tn`；取反直接写一元负号，不再发 `T_NOT`。全量内联的
  依据是每个单用临时语句比它的引用多至少约 20 B，字节上严格更短；代价是表达式行更长，
  未做 C 编译时间/可读性最优证明。下钻只沿单用边，扇出节点不复制。
- e-graph 规则在 K3 下的完备性未证；规则库 18 条。已有按根算子/头掩码的 e-matching 索引，但不是完整的 join 索引（仍按 class 顺序扫，嵌套子式匹配仍逐 e-node），也没有形式化等价证明。
- `TRB2` 的 Python/JS 解码器未写；当前只有 Rust（`trb.rs`）与 C（`runtime/trit_runtime.c`）两份实现。
- `design.v` 过了 iverilog 14 结构级仿真，但**没有综合、时序/面积收敛、门延迟模型**；
  verilator/yosys 路径未测。
- 双导轨是两轨布尔基（`F=(0,1)/U=(0,0)/T=(1,0)`）；没有证明这是 Ł3/B3 的最优编码，
  只证明了当前合成 DNF 可行且逐行等价。
- GPU 导出是 WGSL **查表内核**（TGPU 位平面），不是把表达式综合成门级 GPU 电路；
  没提供成品主机 harness（按 `truth_gpu.json` 的绑定布局接入）。
- e-graph 多线程只按行切块，没有按 e-class 并行；代价模型有 nodes/gates/area/latency，area/latency 是归一化模型，未用工艺库标定，也没有功耗权重。
- 12 变量 full 的大头仍在 19.6 MB CSV 的渲染/落盘/gzip；本轮把缓存 gzip 降档并回收了冷构建时间，但没有消除文本产物的字节量。
- 性能只有构建时间（毫秒级），没有与 LLVM 同口径的对比——本阶段不主张性能优势。
- Setun/平衡三进制的历史细节只引二手文献，未核原始论文。
