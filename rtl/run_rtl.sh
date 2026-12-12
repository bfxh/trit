#!/usr/bin/env bash
# H2 RTL 回归：向量生成 → 穷举 MAC → 8×10 / 384×384 GEMV → lint → 综合
set -euo pipefail
cd "$(dirname "$0")/.."

echo "[1/6] 生成 packed-tryte 向量"
cargo run -q -p trit-embedded --example gen_rtl_vectors --release -- rtl/vectors

echo "[2/6] 穷举 243×243 tryte MAC"
iverilog -g2012 -o /tmp/tb_tryte_mac rtl/tb_tryte_mac.sv rtl/tryte_mac.sv
vvp /tmp/tb_tryte_mac

echo "[3/6] 8×10 GEMV"
(
    cd rtl/vectors/small
    iverilog -g2012 -o /tmp/tb_tryte_gemv_small \
        ../../../rtl/tb_tryte_gemv.sv ../../../rtl/tryte_gemv.sv ../../../rtl/tryte_mac.sv
    vvp /tmp/tb_tryte_gemv_small
)

echo "[4/6] 384×384 GEMV"
(
    cd rtl/vectors/big
    iverilog -g2012 -P tb_tryte_gemv.ROWS=384 -P tb_tryte_gemv.COLS=384 \
        -o /tmp/tb_tryte_gemv_big \
        ../../../rtl/tb_tryte_gemv.sv ../../../rtl/tryte_gemv.sv ../../../rtl/tryte_mac.sv
    vvp /tmp/tb_tryte_gemv_big
)

echo "[5/6] Verilator lint"
verilator --lint-only -Wall -Wno-fatal -Wno-DECLFILENAME --top-module tryte_gemv \
    rtl/tryte_gemv.sv rtl/tryte_mac.sv

echo "[6/6] Yosys ECP5 综合（单 MAC）"
yosys -p "read_verilog rtl/tryte_mac.sv; synth_ecp5 -top tryte_mac; stat" \
    | grep -A10 "=== tryte_mac"
