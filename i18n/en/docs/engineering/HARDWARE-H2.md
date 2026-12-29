# H2 RTL Prototype: Serial tryte GEMV (First Slice)

> Status: functional simulation and PnR pass (59,049 exhaustive groups + full-size 384×384; fmax 18.36 MHz, criteria in §3/§4); bitstream generated. Not board-tested, no board-level timing verification (2026-12-02).
> Baseline: `trit@d8f01734` + H1 changes.
> Related: [HARDWARE-H1.md](HARDWARE-H1.md) (embedded base).

## 1. Conclusion

- `tryte_mac`: 5-trit × 5-trit dot product, **243×243 exhaustive pass** (59,049 groups) + all 3,159 non-canonical bytes `valid=0`.
- `tryte_gemv`: 8×10 and **full-size 384×384 simulation pass**, output matches Rust-generated integer reference line by line.
- 384×384 synthesis (Yosys 0.71 / ECP5): **392 LUT4 + 123 FF + 15 DP16KD + 6 MULT18X18D**.
- PnR (nextpnr-ecp5, LFE5U-85F / CABGA381): **fmax = 18.36 MHz** (FAIL against the 100 MHz target), LUT4 744/83,640 (0.9%), DP16KD 15/208 (7%), MULT 6/156 (3%).
- Bitstream generated: `rtl/out/tryte_gemv_384.bit` (1.9 MB, sha256 `48ff2311…e3f4a8`). **IO is unconstrained**; this only counts as "packable", not directly board-ready.
- Throughput: 29,570 cycles per GEMV. At 18.36 MHz that is **1.61 ms each = 0.0915 GMAC/s**; only after fixing to 100 MHz would it be 0.296 ms / 0.499 GMAC/s.

This is a prototype that "computes correctly, synthesizes, and emits a bitstream", not a performance core. fmax is low because BRAM read → 5-trit decode → accumulate are all pressed into one cycle; H2-b pipelines first, then talks throughput.

## 2. Files

| File | Purpose |
|---|---|
| `rtl/tryte_mac.sv` | 5-trit dot product, combinational logic, canonical byte check |
| `rtl/tryte_gemv.sv` | Serial GEMV: synchronous weight/activation read, fetch→MAC two cycles, row result written back |
| `rtl/tb_tryte_mac.sv` | 243×243 exhaustive + non-canonical byte check |
| `rtl/tb_tryte_gemv.sv` | Parameterized GEMV testbench, reads `weights.hex` / `x.hex` / `y.hex` |
| `rtl/run_rtl.sh` | One-shot regression: vectors → exhaustive → 8×10 → 384×384 → lint → synthesis |
| `crates/trit-embedded/examples/gen_rtl_vectors.rs` | Generates packed-tryte vectors and integer reference |
| `rtl/vectors/small/`、`rtl/vectors/big/` | 8×10 and 384×384 hex vectors |
| `rtl/out/tryte_gemv_384.{cfg,bit,sha256}` | PnR config, bitstream, checksum |

The packing format matches `trit-core`: byte = `d0 + 3*d1 + 9*d2 + 27*d3 + 81*d4`, `d_i ∈ {0,1,2}` corresponds to `False/Unknown/True`. When the last group has fewer than 5 trits, pad with `Unknown` (0), guaranteeing the dot product is unchanged.

## 3. Verification Readings

```text
TRYTE_MAC PASS cases=59049 invalid_cases=3159
TRYTE_GEMV PASS rows=8 cols=10 gpr=2 cycles~=18
TRYTE_GEMV PASS rows=384 cols=384 gpr=77 cycles~=29570
```

`cycles~` is the testbench's estimate based on `ROWS*GPR+2`, not a board measurement.

## 4. Synthesis and PnR

Yosys 0.71 (OSS CAD Suite) + `synth_ecp5`, 384×384:

```text
LUT4        392
TRELLIS_FF  123
DP16KD       15
MULT18X18D    6
```

> The old Yosys 0.9 spread 8-bit `/3,/9,/27,/81` decoding into 4,780 LUT4; new Yosys infers DSPs and drops it to 392 LUT4 + 6 18×18 multipliers. The same RTL behaves very differently across tool versions; readings use the new one.

nextpnr-ecp5 (`--85k --package CABGA381 --freq 100 --lpf-allow-unconstrained`):

```text
Total LUT4s:   744/83640   (0%)
Total DFFs:    123/83640   (0%)
DP16KD:         15/208     (7%)
MULT18X18D:      6/156     (3%)
Max frequency:  18.36 MHz  (FAIL at 100 MHz)
1 warning, 0 errors
```

Critical path: BRAM `clk-to-q 5.83 ns` → decode/accumulate combinational logic → total about 54 ns. There are no clock-domain errors; the failure is a single-cycle combinational path that is too long.

Bitstream:

```text
-rw-r--r-- 1.9M  rtl/out/tryte_gemv_384.bit
48ff231102e5aa69543656ec4466f3ac89c6724bcbb4cc132b81dadc2ee3f4a8
```

## 5. Limits (Must Keep)

1. **Not board-tested**: the bitstream is a generic package for LFE5U-85F / CABGA381 with completely unconstrained IO; a real board needs LPF, clock constraints, IO levels, and then timing verification.
2. **fmax is only 18.36 MHz**, missing the 100 MHz target; 0.0915 GMAC/s throughput is a real PnR reading, not H1's host scalar 6.3 GMAC/s.
3. Only **integer ternary MAC**, no f32 table path; H1's f32 kernel has not entered RTL.
4. The weight load port is only a register write port, not connected to UART/DMA/CDC; needed before board bring-up.
5. The bit-plane ALU and on-chip network skeleton (the other two H2 items) have not started.

## 6. Reproduction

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

## 7. H2-b To-Do

- Pipeline: add a register stage after BRAM output, split decode/accumulate into two cycles, target fmax ≥ 50 MHz;
- Replace decode with a 243-entry case-ROM to reduce DSP/combinational depth;
- 16-bit weight packing (two trytes/word), BRAM 15 → 8, double read bandwidth;
- 5-way parallel MAC, target ≥ 2 GMAC/s at 100 MHz;
- Connect UART/DMA weight loading and CRC;
- Real ECP5-85 board LPF + board bit-error/throughput;
- Bit-plane ALU (add/sub/and/or/xor/not) and 4×4 mesh NoC skeleton.