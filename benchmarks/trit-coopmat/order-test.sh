#!/usr/bin/env bash
# Four processes, all the same order, to isolate the AB/BA order effect from
# run-to-run drift.
set -u
cargo build --release --quiet || exit 1
EXE="$(cargo build --release --quiet --message-format=json 2>/dev/null \
    | sed -n 's/.*"executable":"\([^"]*trit-coopmat\.exe\)".*/\1/p' | tail -1)"
mkdir -p ordertest
for order in "$@"; do
    for i in 1 2 3; do
        f="ordertest/${order}-${i}.jsonl"
        "$EXE" run --shape 512x4096x512 --order "$order" >"$f" 2>/dev/null
        b=$(grep '"event":"median"' "$f" | grep shuffle8 | sed 's/.*"us_per_matmul":\([0-9.]*\).*/\1/')
        c=$(grep '"event":"median"' "$f" | grep coopmat_gemm | sed 's/.*"us_per_matmul":\([0-9.]*\).*/\1/')
        printf '%-3s run%d  baseline=%8s  candidate=%8s\n' "$order" "$i" "$b" "$c"
    done
done
