# H2 RTL 原型：串行 tryte GEMV（第一切片）

> 状态：功能仿真与 PnR 已跑通（59,049 组穷举 + 384×384 全尺寸；fmax 18.36 MHz，判据见 §3/§4）；比特流已生成。未上板、未做板级时序验证（2026-12-02）。
> 基线：`trit@d8f01734` + H1 改动。
> 关联：[HARDWARE-H1.md](HARDWARE-H1.md)（嵌入式底座）。

## 1. 结论

- `tryte_mac`：5-trit × 5-trit 点积，**243×243 穷举通过**（59,049 组）+ 3,159 组非规范字节
  全部 `valid=0`。
- `tryte_gemv`：8×10 与 **384×384 全尺寸仿真通过**，输出与 Rust 生成的整数参考逐行一致。
- 384×384 综合（Yosys 0.71 / ECP5）：**392 LUT4 + 123 FF + 15 DP16KD + 6 MULT18X18D**。
- PnR（nextpnr-ecp5，LFE5U-85F / CABGA381）：**fmax = 18.36 MHz**（100 MHz 目标下 FAIL），
  LUT4 744/83,640（0.9%）、DP16KD 15/208（7%）、MULT 6/156（3%）。
- 比特流已生成：`rtl/out/tryte_gemv_384.bit`（1.9 MB，
  sha256 `48ff2311…e3f4a8`）。**IO 未约束**，只能算「能打包」，不能直接上板。
- 吞吐：29,570 拍/次 GEMV。18.36 MHz 下 **1.61 ms/次 = 0.0915 GMAC/s**；
  若修到 100 MHz，才是 0.296 ms / 0.499 GMAC/s。

这是「能算对、能综合、能出比特流」的原型，不是性能核。fmax 低是因为
BRAM 读 → 5-trit 译码 → 累加全压在一拍；H2-b 先切流水，再谈吞吐。

## 2. 文件

| 文件 | 作用 |
|---|---|
| `rtl/tryte_mac.sv` | 5-trit 点积，组合逻辑，规范字节校验 |
| `rtl/tryte_gemv.sv` | 串行 GEMV：同步读权重/激活，取数→MAC 两拍，行结果写回 |
| `rtl/tb_tryte_mac.sv` | 243×243 穷举 + 非规范字节检查 |
| `rtl/tb_tryte_gemv.sv` | 参数化 GEMV 测试台，读 `weights.hex` / `x.hex` / `y.hex` |
| `rtl/run_rtl.sh` | 一键回归：向量 → 穷举 → 8×10 → 384×384 → lint → 综合 |
| `crates/trit-embedded/examples/gen_rtl_vectors.rs` | 生成 packed-tryte 向量与整数参考 |
| `rtl/vectors/small/`、`rtl/vectors/big/` | 8×10 与 384×384 的 hex 向量 |
| `rtl/out/tryte_gemv_384.{cfg,bit,sha256}` | PnR 配置、比特流、校验和 |

打包格式与 `trit-core` 一致：字节 = `d0 + 3*d1 + 9*d2 + 27*d3 + 81*d4`，
`d_i ∈ {0,1,2}` 对应 `False/Unknown/True`。末组不足 5 个 trit 时补 `Unknown`（0），
保证不改变点积。

## 3. 验证读数

```text
TRYTE_MAC PASS cases=59049 invalid_cases=3159
TRYTE_GEMV PASS rows=8 cols=10 gpr=2 cycles~=18
TRYTE_GEMV PASS rows=384 cols=384 gpr=77 cycles~=29570
```

`cycles~` 是测试台按 `ROWS*GPR+2` 估算的拍数，不是板级实测。

## 4. 综合与 PnR

Yosys 0.71（OSS CAD Suite）+ `synth_ecp5`，384×384：

```text
LUT4        392
TRELLIS_FF  123
DP16KD       15
MULT18X18D    6
```

> 旧 Yosys 0.9 把 8 位 `/3,/9,/27,/81` 译码摊成 4,780 LUT4；新 Yosys 用 DSP 推断
> 后降到 392 LUT4 + 6 个 18×18 乘法器。同一份 RTL，工具版本差异很大，读数以新版为准。

nextpnr-ecp5（`--85k --package CABGA381 --freq 100 --lpf-allow-unconstrained`）：

```text
Total LUT4s:   744/83640   (0%)
Total DFFs:    123/83640   (0%)
DP16KD:         15/208     (7%)
MULT18X18D:      6/156     (3%)
Max frequency:  18.36 MHz  (FAIL at 100 MHz)
1 warning, 0 errors
```

关键路径：BRAM `clk-to-q 5.83 ns` → 译码/累加组合逻辑 → 总计约 54 ns。
没有跨时钟域错误；失败项是单拍组合路径太长。

比特流：

```text
-rw-r--r-- 1.9M  rtl/out/tryte_gemv_384.bit
48ff231102e5aa69543656ec4466f3ac89c6724bcbb4cc132b81dadc2ee3f4a8
```

## 5. 限制（必须保留）

1. **没有上板**：比特流是 LFE5U-85F / CABGA381、IO 完全未约束的通用打包结果；
   真实板要补 LPF、时钟约束、IO 电平，再验时序。
2. **fmax 只有 18.36 MHz**，100 MHz 目标未达到；吞吐 0.0915 GMAC/s 是真实 PnR 读数，
   不是 H1 主机标量的 6.3 GMAC/s。
3. 只做 **整数三值 MAC**，没有 f32 表路径；H1 的 f32 内核还没进 RTL。
4. 权重加载口只是寄存器写口，没接 UART/DMA/CDC；上板前要补。
5. 位平面 ALU、片上网络骨架（H2 的另外两项）尚未开始。

## 6. 复算

```bash
cd trit
./rtl/run_rtl.sh

# 384×384 综合 + PnR + 比特流（需 OSS CAD Suite）
source /tmp/oss-cad-suite/environment
cd rtl/vectors/big
yosys -p "read_verilog -sv ../../../rtl/tryte_mac.sv ../../../rtl/tryte_gemv.sv; \
  chparam -set ROWS 384 -set COLS 384 tryte_gemv; \
  synth_ecp5 -top tryte_gemv -json /tmp/tryte_gemv_384.json; stat"
nextpnr-ecp5 --85k --package CABGA381 --json /tmp/tryte_gemv_384.json \
  --textcfg /tmp/tryte_gemv_384.cfg --freq 100 --lpf-allow-unconstrained --timing-allow-fail
ecppack /tmp/tryte_gemv_384.cfg /tmp/tryte_gemv_384.bit
```

## 7. H2-b 待办

- 切流水：BRAM 输出后加一级寄存器，译码/累加拆两拍，目标 fmax ≥ 50 MHz；
- 译码改 243 项 case-ROM，减少 DSP/组合深度；
- 权重 16-bit 打包（两个 tryte/字），BRAM 15 → 8，读带宽翻倍；
- 5 路并行 MAC，目标 100 MHz 下 ≥ 2 GMAC/s；
- 接 UART/DMA 权重加载与 CRC；
- 真实 ECP5-85 板 LPF + 上板误码/吞吐；
- 位平面 ALU（add/sub/and/or/xor/not）与 4×4 mesh NoC 骨架。
