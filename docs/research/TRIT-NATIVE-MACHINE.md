# NTVM-1：原生三值向量执行模型

状态：`[A]` 原生执行模型、`step`/`runFuel`/故障语义与 tryte 编解码在 Lean 中闭环，
Rust 黄金向量由 `decide` 自动对齐；`[B]` 本机 VM 对 VM 读数（2026-12-22）；
`[D]` 宿主仍是二进制 CPU，直接编译的 Rust 标量参考仍更快。

## 问题与口径

[`TRIT-CPU.md`](TRIT-CPU.md) 与 [`TRIT-PACKED-F3.md`](TRIT-PACKED-F3.md) 的主语都是
**二进制 CPU 上如何模拟三值**：位平面、查表、打包表示。这一轮换主语：先把三值做成
指令集里的一等值，再问它跟“同抽象层级的布尔双轨 VM”比有没有真实优势。

NTVM-1（Native Ternary Vector Machine）的规格：

- 81 个 lane（`3^4`）一行，平衡三值 `{-1, 0, +1}` 存在两片 `u128` 位平面
  `(pos, neg)` 里；`Neg = -1 / False`、`Zero = 0 / Unknown`、`Pos = +1 / True`。
- 9 个向量寄存器（`3^2`），243 个字数据内存（`3^5`），程序最多 243 条指令。
- 原生指令：K3 `AND / OR / XOR / NEG`、F₃ `ADD3 / MUL3`、跨 81 lane 的
  `DOT3 / SUM3` 归约、按标量 flag 三选一的 `BR3`。同一个 `NEG` 同时是 K3 NOT 与
  平衡三进制取负。
- 编码是 5-trit tryte（值域 `0..242`，1.6 bit/trit）；普通指令 2 字节
  `code = opcode + 27 * arg`，拆成两个 tryte，`BR3` 为 4 字节。所有 operand
  做 canonical 校验，非法 tryte、越界寄存器/地址/跳转、缺 `HALT`、燃料耗尽都
  fail-closed。

这不是新发明的数学，而是把仓库已有的三值语义（K3、F₃ 加法/乘法、加权点积）压缩进
一个最小可执行的执行模型；`crates/trit-machines/src/native.rs` 是入口，
`lean/TritFormal/NativeMachine.lean` 是它的形式模型。

## 实现与形式化

- `crates/trit-machines/src/native/word.rs`：标量 `Trit` 真值表、`TritWord` 81-lane
  位平面 ALU、`sum3 / dot3` 的 `count_ones()` 两平面实现、切片/编码桥接。
- `crates/trit-machines/src/native/asm.rs`：`Op`、`AsmError`、tryte `encode / decode`
  和严格 canonical 检查。
- `crates/trit-machines/src/native/machine.rs`：`Machine` 状态、`run(program, fuel)`
  返回 `RunReport`，越界/缺停止/燃料不足返回 `Fault`。
- `crates/trit-machines/src/native/text.rs`：逐行文本汇编器/反汇编器，支持 `#` 注释、
  标签前向/后向引用（`name:`）、`r0..r8`、`[0]..[242]`、`N/Z/P` 与 `-1/0/+1` 及
  `NEG/ZERO/POS` 别名；反汇编输出规范数字目标，保证良构程序可重新汇编。
- `crates/trit-machines/src/native_cli.rs` 与 `src/main.rs`：`trit-machines native`
  子命令，提供 `asm FILE`（JSON：`instructions/bytes/hex`）、`disasm HEX` 与
  `run FILE [--fuel N] [--mem ADDR=NZP]`（JSON：步数/flag/寄存器/非零内存）。
  `crates/trit-machines/examples/native/*.tvm` 提供 `dot3`、`br3`、`loop_fuel`、
  `k3_demo` 四个示例。
- `crates/trit-machines/src/native/tests.rs` 与 `native/tests/tool_tests.rs`：14 个单元
  测试覆盖标量真值表对照 `trit_core::value::Ternary`、64 组随机 81-lane 逐 lane 对照、
  全部指令编码往返、非法输入拒绝、编码后程序端到端运行、`BR3` 三个目标分支、
  fail-closed 故障，以及文本汇编/反汇编往返、标签与别名、行号错误和示例一致性；
  `tests/native_cli.rs` 另有 3 个 CLI 集成测试。
- `lean/TritFormal/NativeMachine.lean`：独立建模 `Trit` 与 `Word n`，证明
  `neg_eq_notK`、`neg_involutive`、`add3_assoc / comm / zero / neg`、
  `mul3_add3_distrib_left`、`toD_add3 / mul3`、`wordDot_eq_weighted`、
  `wordDot_compress`、`dotProgram_correct`；核心定理 `native_dot_separation`
  把一条原生 `DOT3` 接到 [`TRIT-LINEAR.md`](TRIT-LINEAR.md) 的加权二进制查询下界
  （自适应 `n+1`、固定 `2n`）上：原生指令做一次点积，只许 bit 查询的对手需要更多次。
  状态语义补齐为 `Fault`（`pcOutOfBounds` / `stepLimit`）、`Status`
  （`running` / `halted` / `faulted`）、`step`、`runFuel` 与带燃料耗尽的 `run`，并证明
  `runFuel_done / runFuel_add`、`step_loop / runFuel_loop / loop_fuel_exhausted`、
  `aluProgram_correct`（`ADD3`/`MUL3`/`SUM3`/`DOT3`）、`logicProgram_correct`
  （`NEG`/`BAND`/`BOR`/`BXOR`/`STORE`）、`sumProgram_correct`、`br3Program_correct`
  （三分支）与 `br3OutOfBoundsProgram_faults`。
- `lean/TritFormal/NativeCodec.lean`：规范 5-trit tryte 编解码模型
  `encodeOp / encodeProg / decode`，证明 `decode_encode`、`decode_rejects_invalid_tryte`
  与带合法性结论的 `decode_encode_and_valid`：
  拒绝 `< 0` 或 `≥ 243` 的非法 tryte、非法 opcode/字段、截断和超过 243 条的程序。
- `crates/trit-machines/examples/native_vectors.rs` 与
  `lean/TritFormal/NativeVectors.lean`：Rust 生成全部指令字节、编解码往返及
  `DOT3`/`SUM3`/ALU/逻辑/`BR3`/循环燃料/PC 越界的黄金向量；Lean 侧用 `decide`
  逐条重算，`scripts/native_lean_align.py` 逐字核对生成文件，防止两侧语义漂移。
- `crates/trit-machines/benches/native.rs`：无依赖 `harness = false` 基准，先做同输入
  同输出断言，再计时。

## 结果：原生 VM vs 布尔双轨 VM

环境：Linux 云主机，AMD EPYC 9Y24（2 vCPU），rustc 1.100.1，release 默认优化，未绑核；
`ROUNDS = 2048`，每轮在计时外预克隆状态，计时只含 VM 执行与输出读取，每次 5 个样本取中位；
下表是连续 5 个独立进程的中位读数（括号内为跨进程范围）。

两个负载：

1. **`k3_chain`**：81 lane 输入上做 24 轮 K3 `XOR / AND / OR / NEG` 链。
   原生程序 101 条指令、202 字节；布尔双轨 VM 把每条三元指令展开为 2–7 条布尔指令，
   321 步、按固定 4 字节/指令计 1284 字节。两边输出与标量参考逐 lane 相等。
2. **`golay_syndrome`**：三元 Golay `[11,6,5]` 的 35 行加权伴随式，每行一次
   81-lane `DOT3`（有效 lane 77 个，尾部补零）。原生 141 条指令、282 字节；
   布尔双轨 666 步、2664 字节。两边输出与独立标量参考逐项相等。

| 负载 | 原生 steps / bytes | 布尔 VM steps / bytes | 原生 ns | 布尔 VM ns | 标量 ns | 原生 / 布尔 | 原生 / 标量 |
|---|---:|---:|---:|---:|---:|---:|---:|
| `k3_chain` | 101 / 202 | 321 / 1284 | ~400 | ~700 | ~164 | **1.76×**（1.69–1.92×） | ~0.41× |
| `golay_syndrome` | 141 / 282 | 666 / 2664 | ~924 | ~1664 | ~458 | **1.80×**（1.79–1.81×） | ~0.49× |

读法：

- **在“VM 解释执行”这一同抽象层级上，原生三值指令是正收益**：指令数少 3.2× / 4.7×，
  代码字节少 6.4× / 9.4×，墙钟快约 1.8×（k3 1.76×、Golay 1.80×）。原因是 `DOT3` 一条
  指令替代了布尔 VM 的 13 条（掩码、两平面与/或、两次 `popcount`、立即数构造），K3 的
  `XOR` 也把 7 条两轨布尔指令压成一条；同步少了约 2–3 倍的取指/派发与程序字节。
- **但原生 VM 仍慢于直接编译的 Rust 标量参考（0.41× / 0.49×）**：标量参考没有解释器
  取指、操作数解码与逐指令分支，且 LLVM 可对定长 81-lane 循环做展开/向量化。
  这是宿主实现的边界，不是三值语义本身的边界；本轮没有做 JIT/AOT 编译到二进制宿主，
  也不把“VM 对 VM 的约 1.8×”写成“打败所有二进制实现”。
- 计时口径修正过一次：首版基准在正确性断言时直接跑了 `Machine` / `BoolVm` 本体，随后
  又 `clone` 这份已经停在 `HALT` 的脏状态，等于只测了 `clone` 与停机返回，两行读数
  都假性地落在 83–94 ns。现在基态保持 `pc = 0`，正确性在 clone 上跑，计时在计时外预克隆
  2048 份干净状态、只计执行，`black_box` 读取完整内存并做输出校验和；上表是修正后的读数。

## 如何复算

```bash
cargo test --locked -p trit-machines
cargo test --locked -p trit-machines --test native_cli
cargo run --locked -p trit-machines -- native asm crates/trit-machines/examples/native/dot3.tvm
cargo run --locked -p trit-machines -- native run crates/trit-machines/examples/native/dot3.tvm --mem 0=P --mem 1=P
cargo run --locked -p trit-machines -- native disasm 00001b013f090d00
cargo bench --locked -p trit-machines --bench native
python3 scripts/native_lean_align.py
cd lean && lake build
```

基准先断言原生输出 == 标量参考 == 布尔双轨 VM 输出，任一不一致直接 panic；表中 steps /
bytes / ns / 倍数都由程序打印。

## 边界与未证栏

- `[B]` 只是这一台 Linux 云主机、这一版 rustc 的两个负载读数，未绑核、未跨机器复测，
  不外推到所有三值负载或所有二进制 VM。
- 布尔双轨基线是基准文件内的解释型 `BoolVm`（只实现基准用到的 10 个操作码，代码字节
  按固定 4 字节/指令估算），不是优化过的 JIT 或真实硬件；比较的是“同一个解释器循环里
  三值指令 vs 两轨布尔指令”，不是“NTVM-1 vs 最优二进制系统”。
- 原生 VM 的 `run` 仍逐指令解码并做边界检查；没有做 Superinstruction、JIT、SIMD 打包
  81 lane 到 AVX-512 或把程序静态验证后去掉运行时检查，因此对直接编译的 Rust 标量参考
  仍为负。若未来做 AOT/JIT，需另立同输入同输出基准，不能拿本轮 VM 数字冒充。
- Lean 已覆盖机器小步/燃料语义、显式故障、`SUM3`/`ADD3`/`MUL3`/`BR3` 程序与规范
  tryte 编解码的正反性质，并用 Rust 生成黄金向量由 `decide` 复核；但 Lean `Word n`
  与 Rust `TritWord` 位平面实现之间没有逐位精化定理，仍由 Rust 单元测试、64 组随机
  逐 lane 对照和基准的全输出断言保证。
- 文本汇编/反汇编器（`text.rs`）与 CLI 仍在 Lean 定理模型之外：它们作为核心指令集/
  编解码的格式与 IO 层纳入 `.github/lean-scope.txt` 证明域，改动必须触发 Lean 全量验证、
  native 黄金向量对齐与 Rust 测试；Lean 证明覆盖机器语义与二进制 tryte 层，不覆盖文本语法
  或命令行 I/O 的完整正确性。
- 黄金向量只覆盖有限组程序与输入；`decide` 对齐的是生成出来的具体向量，不等于对任意
  程序或任意 81-lane 输入的完备等价证明。
- 81 是 3 的倍数，均匀 `splat(t).sum3()` 恒为 `Zero`；基准与测试里需要非均匀输入构造
  flag，不能把这个数学事实误当实现 bug。