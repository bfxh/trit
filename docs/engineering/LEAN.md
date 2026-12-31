# Lean 4 证明锚点：小仓库如何直证 TriVec

> 状态：**模型层 + 数据桥均已接线**。`interop/lean` 这个零依赖小仓库已经证明
> `TriVec` 的单点操作与位平面公式；代码层（真实 `u64` 字与循环）由
> `verus/` 锚点证明，两者证的是同一句话。bulk 数据桥已落地并通过 768/768 对拍（`docs/specs/S-PLUS-TRIVEC-BRIDGE.evidence.json`）。

## 1. 一句话结论

`interop/lean` 是**一个独立的小 Lake 包**（固定 Lean 4.37.1、零 Mathlib、
`Trit` 库 + `tritLean` 可执行、`Trit/Bulk.lean` 约 330 行），它不需要把 `trit-core` 搬进 Lean，
也不需要枚举 2^n 个位模式，就能对**所有长度、所有下标**证明：

```text
view (fromTernary xs) i        = xs[i]                      -- from_ternary 往返
view (set v i t) i             = t                          -- 写后读（同址）
view (set v i t) j             = view v j        (j ≠ i)     -- 写不影响他址
wf v                           ⇒ wf (set v i t)              -- 写维持结构不变式
view (andv a b) i              = K3.and (view a i) (view b i)
view (orv a b) i               = K3.or  (view a i) (view b i)
view (notv v) i                = K3.not (view v i)
view (andvB3 a b) i            = poisonAnd (view a i) (view b i)
view (orvB3 a b) i             = poisonOr  (view a i) (view b i)
```

这就是“小仓库直证项目”的依据：**三值语义的模型是符号化的**——一条
`∀ i, i < len → …` 的定理覆盖任意长度，不需要样本；位平面公式是对
`Bool` 的等式，逐位成立。需要“真实 64 位字、循环、`Vec`/`Option` 分配”的
部分才需要代码级证明，那正是 Verus 锚点的战场（第 3 节）。

## 2. 小仓库的结构

```text
interop/lean/               独立 Lake 包（lean-toolchain = 4.37.1）
├── lakefile.lean           lean_lib Trit + lean_exe tritLean
├── Trit/K3.lean            K3 语义、位平面 encode/decode、andBits/orBits/notBits
├── Trit/Belnap4.lean       Belnap 四值语义与位平面公式
├── Trit/Pack5.lean         5-trit pack/unpack 往返与错误语义
├── Trit/Bulk.lean          TriVec 模型：view/fromTernary/get/set + 平面公式
├── Trit/BulkEmit.lean      bulk 向量发射（含 --bulk-query 查询流）
├── Main.lean               tritLean：输出 738 条原语义 + 30 条 bulk = 768 条 JSONL
└── Trit.lean               汇总导入
```

`Bulk.lean` 的模型只有三个字段：`len : Nat`、`ones : Nat → Bool`、
`unk : Nat → Bool`。位索引 `i` 就是主库的 `(ones[i / 64] >> (i % 64)) & 1`；
**64 位字的打包/掩码不在 Lean 里建模**，由 Verus 证（见 §3 的分工）。
`wf` 是主库 `from_ternary` / `try_set` 维持的性质：`len` 位内两平面互斥。

## 3. 三个锚点如何拼成一条链

```text
                      ┌──────────────────────────────┐
                      │  语义（K3 / Ł3 / B3 / B4）    │
                      └───────────┬──────────────────┘
              ┌───────────────────┴────────────────────┐
              │                                        │
   ┌──────────▼───────────┐                  ┌─────────▼──────────┐
   │ Lean（模型层，本文件）│                  │ Verus（代码层）     │
   │ Trit/Bulk.lean        │                  │ verus/src/bulk.rs  │
   │ 证：模型 ⊨ 规格       │                  │ 证：u64 代码 ⊨ 模型 │
   │ ∀ 长度、∀ 下标        │                  │ ∀ 字数、∀ 位         │
   └──────────┬───────────┘                  └─────────┬──────────┘
              │                                        │
              └───────────────┬────────────────────────┘
                              │
                   ┌──────────▼───────────┐
                   │ 数据桥（interop）     │
                   │ golden vectors 对拍   │
                   │ tritLean ↔ trit-core  │
                   └──────────────────────┘
```

| 层 | 文件 | 证什么 | 覆盖量 |
|---|---|---|---|
| Lean 模型 | `interop/lean/Trit/Bulk.lean` | `view/fromTernary/get/set` 的律、平面公式 ≡ 标量、`wf` 维持 | 38 条定理，∀ `len`/`i` |
| Verus 代码 | `verus/src/bulk.rs` + `bulk/proofs.rs` | 真实 `u64` 平面与 `Vec` 循环的结果视图 ≡ 标量 | 见 `verus/README.md` 的 verified 计数 |
| 数据桥 | `interop/lean/Main.lean` + `interop/runner` | 两边可执行结果逐条一致（原 738 条 + bulk 30 条） | 768/768 |

三层不是互相替代：Lean 不建模 `u64` 打包与 `Vec` 分配，Verus 不建模
Lean 的归纳定义；数据桥把“两边说的是同一件事”变成可执行检查。

## 4. 本轮新增的定理（`Trit/Bulk.lean`，共 38 条）

### 4.1 表示与基础

`not_both_isT_isU`、`ofBitsView_encode`、`ofBitsView_toBits`、`ofBitsView_eq`、
`toBits_ofBits`、`bits_of_wf`。

`bits_of_wf` 是桥梁：`wf` 状态下第 `i` 位的原始位对就是
`toBits (view v i)`，后面所有“位公式 ≡ 标量”的证明都复用它。

### 4.2 单点操作（对应 `from_ternary` / `try_get` / `try_set`）

| 定理 | 内容 |
|---|---|
| `fromTernary_wf` | `from_ternary` 的输出满足 `wf` |
| `fromTernary_view` | `view (fromTernary xs) i = xs[i]`（`i < len`） |
| `set_len` / `set_bits_self` | `set` 不改长度；写后第 `i` 位就是 `toBits t` |
| `set_view_self` | 写后读同址 = 写入值 |
| `set_view_other` | 写后读他址 = 原值（frame） |
| `set_wf` | `wf` 下写不破坏互斥 |
| `set_view_fromTernary(_other/_out)` | `from_ternary` 后写入的三条视图律（含越界读回 `F`） |
| `get?_set?_same` / `get?_set?_other` | 带边界检查版本（对应 `try_get`/`try_set`） |
| `set?_out_of_range` | 越界写返回 `none`，不改状态 |

### 4.3 位平面公式 ≡ 标量

`andBits_valid` / `orBits_valid` / `notBits_valid`（公式输出永远是合法编码）、
`falseBit_eq_or`（`falseBit = !(ones || unknowns)`，与主库 `!(o | x)` 同值）、
`andv_view` / `orv_view` / `notv_view` / `notv_unk_eq` / `notv_ones_eq_code`、
`andvB3_view` / `orvB3_view`，以及四个 `wf` 维持定理。

`K3.andBits` 的公式与 `crates/trit-core/src/bulk.rs` 的
`o_out = o1 & o2`、`f_out = (!o1 & !x1) | (!o2 & !x2)`、`x_out = !(o_out | f_out)`
逐字同形；`notBits` 的 `falseBit` 与主库 `!(ones | unknowns)` 在 `wf` 下同值
（`falseBit_eq_or` + `notv_ones_eq_code`）。B3 的 `x_out = x1 | x2`、
`ones = (o1 & o2) & !x_out` 同样逐字同形。

## 5. 运行与复核

```bash
cd interop/lean
lake build                                   # Trit 库 + tritLean；无 sorry、无 Mathlib
lake exe tritLean > /tmp/lean-vectors.jsonl  # 768 条 conformance JSONL
cd ../runner && cargo run --release -- --bridge /tmp/lean-vectors.jsonl
cd ../runner && cargo run --release -- --bulk-random ../lean/.lake/build/bin/tritLean
```

CI：`.github/workflows/conformance.yml` 的 `lean 4 semantics` job
（`leanprover/lean-action` → `lake build` → `lake exe tritLean` → `--bridge`）。

复核“无额外公理”：

```bash
cd interop/lean
cat > /tmp/Audit.lean <<'EOF'
import Trit
#print axioms TritFormal.andv_view
#print axioms TritFormal.fromTernary_view
#print axioms TritFormal.set_wf
EOF
lake env lean /tmp/Audit.lean
```

实测输出（2026-12-18，本机 Lean 4.37.1）：

```text
'TritFormal.andv_view' depends on axioms: [propext, Classical.choice]
'TritFormal.fromTernary_view' depends on axioms: [propext, Classical.choice]
'TritFormal.set_wf' depends on axioms: [propext, Classical.choice]
```

与 4.35.0 的实测（仅 `[propext]`）相比，三条都多出了 `Classical.choice`；没有 `sorryAx`，也没有 `Quot.sound`。

## 6. 未证 / 不在本仓库范围

- **bulk 数据桥已落地**：`Main.lean` 在 738 条原语义之后追加 30 条 `TriVec` 向量，
  `interop/vectors/bulk.json`、schema 的 `bulk` profile、runner 的 `run_bulk` 均已接线；
  `runner --bridge` 实测 `768/768 pass, 0 fail, 768 lines`，`--bulk-random` 10,000 对
  随机抽样 `DIFF=0`（证据见 `docs/specs/S-PLUS-TRIVEC-BRIDGE.evidence.json`）。
- **`u64` 打包、padding 掩码、`usize` 溢出**：Lean 模型按无限位平面，
  不建模 64 位窗口与 `len` 外清零；这些由 `verus/` 与 `tests/bridge_bulk.rs` 覆盖。
- **`Vec` / `Option` 的分配与别名**：模型是纯函数，不建模
  `unknowns.get_or_insert_with` 与“清空后置 `None`”的表示归一化；
  Verus 侧按 `wf`（允许 `Some(全零)`）证明视图不变。
- **可信基**：Lean 内核、编译器、以及 `lake` 的构建；与 Verus 的 SMT/z3
  可信基是两套独立假设，这正是双锚点的价值。

## 7. 路线图

1. ~~**Bulk 数据桥**~~（已完成）：`vectors/bulk.json` + schema + runner + `Main.lean`，已纳入 `conformance.yml`，768/768。
2. **公理审计**：CI 增加 `#print axioms` 步骤，禁止 `sorryAx` 进入主分支（门禁：`scripts/lean_axioms.py`）。
3. **对齐表**：把“Lean 定理名 ↔ Verus 证明名 ↔ 主库函数”的对应写成
   `docs/engineering/VERIFICATION.md` 的一张三列对照表（人工维护，CI 检查名字存在）。
4. **SIMD**：见 `VERIFICATION.md` §7 的口径拆分——位级掩码可证，浮点
   AVX2 内核不在 Lean/Verus 的能力范围；Kani 0.68 只闭合了 `MASK_LUT`、`hsum` 顺序、
   空/零掩码与短行 `row_dot_f32` 尾路径（FMA/F16C 指令未建模），其余由
   `trit-ops/src/simd/tests_precision.rs` 与 `tests_f16.rs`（f16 全 65,536 位模式穷举 +
   固定种子随机位模式差分）的真机位精确护栏覆盖。
5. **触碰守卫**：`docs/engineering/PROOF-TOUCH-GUARD.md` 记录证明面未被触碰的核验、审计日志/
   告警与开发者授权例外（通用守卫 `scripts/proof_touch_guard.py`，Lean 域由 `lean.yml` 核验）。
6. **引擎语义安全包**：`docs/engineering/ENGINE-PROOF-MATRIX.md` 汇总引擎热路径的纯规格、refinement、
   反向变异与公理审计；`scripts/lean_engine_matrix.py --verify` 用反向棘轮防止覆盖回退。当前 49 项覆盖、0 pending，覆盖 `trit-eval` 真值表/等价/`Assignment` 元数据与编号编解码、`trit-ir::enumerate` 与 `Ir::{from_expr, eval, to_expr}`、`trit-core::bulk::TriVec` 构造/单点/查询契约、`trit-core::pack` 5-trit/byte 线格式与 canonical padding、`trit-core::f3` 双位平面 GF(3) `sum_mod3` / `dot_mod3`、`trit-core::limits` 显式栈 `check_expr` 深度/节点数预算与 `checked_pow3` / `check_vars`、`trit-core::tristate` 三态转换 / 高阻单位元 / 多驱动冲突收集与总线首冲突、`trit-eval::eval` / `simplify`（含派生 API）、`trit-ops::pack` 与 `MASK_LUT`、`trit-ir::passes` 折叠/CSE/简化/流水线编排，以及 `trit-ir` 的 `cert` / `emit` / `spec` 检查器、`trit-machines` 的 vm/CA/graded/SNN 模型，以及 `trit-ir::skeleton` 节点表视图、`trit-ops::shape` 形状守卫、`trit-ops::quant` 误差报告、`trit-ops::pool` 顶层控制流，以及本批新增的 `trit-ops::trit` 平衡三值标量、`trit-ops::quant::{check, scale}` 校验/量化、`trit-ops::simd::{act, scalar}` 激活/标量回退，以及 `trit-ops::bench` 位转换/nibble/权重轮转、`trit-ops::interval` 区间算术与 `trit-ops::gemv` 阈值分派/拆表等价，以及 `trit-sat::encoder` dual-rail 编码/真值表/二值快速路径/规模模型与 `trit-sat::symbolic` 解码/追加约束/假设文字/对偶最小化，以及本批新增的 `trit-ops::frame` ECC 帧协议（tag/线格式/hex/6-trit 字节/heal 控制流），以及 `trit-ops::pool/**` 子模块（饱和分片、退避、嵌套标记、等待图、worker 启停、`worker_loop` 待处理递减、行分片与全局/锁/线程 key/job/run_lock 辅助），以及本批新增的 `trit-ops::gf3` / `golay` / `golay_syn` / `ecc_packed` 块码（GF(3) 标量/Hamming/ExtendedHamming、三元 Golay `[11,6,5]` 系统编码与 leader 查表、双位平面 5 路加法与 PackedHamming SECDED 分支）。所有 49 个条目都有 `rust_anchors`（`test` 或 `kani`）绑定到真实 Rust 断言：`crates/trit-ir/kani/proofs.rs` 的 2 条 Kani 有界证明、`crates/trit-ir/tests/ir_code_anchor.rs` 的 559 条有界语法穷举差分、新增的 `crates/*/tests/lean_model_anchor.rs`、`crates/trit-core/tests/core_pack_anchor.rs`、`crates/trit-core/tests/core_f3_mod3_anchor.rs`、`crates/trit-core/tests/core_limits_anchor.rs` 与 `crates/trit-core/tests/core_tristate_anchor.rs`、`crates/trit-ir/tests/skeleton_anchor.rs` 与 `crates/trit-ops/tests/lean_{shape,quant,pool,trit,quant_scale,simd_scalar,bench,interval,gemv}_anchor.rs`、`crates/trit-sat/tests/lean_{encoder,symbolic}_anchor.rs`、`crates/trit-ops/tests/lean_frame_anchor.rs` 代码级锚点，以及 `trit-ops/src/{gf3,golay,ecc_packed}.rs` 内置的全空间/对照单元测试，以及 `cert_demo` / `emit_demo` / `spec_demo` / prove 变量表等现有检查器回归测试。引擎证明矩阵的 54 个 source_paths 已全部纳入 `.github/lean-scope.txt` 并随改动触发 Lean job；`.github/lean-pending.txt` 当前为 0 条（无已知未证明缺口），`trit-eval` / `trit-ops` / `trit-sat` 在 `.github/lean-crates.txt` 标为 `proven`，`trit-ir/src/oracle.rs` 与 `trit-sat/src/cert.rs` 已纳入 `lean-scope.txt`（`DratCert.lean` 证 UNSAT 证书检查规则语义，`tests/lean_unsat_anchor.rs` 逐例对拍 Rust 检查器）。
