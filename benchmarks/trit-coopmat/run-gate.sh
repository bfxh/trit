#!/usr/bin/env bash
# Four independent processes, AB/BA/BA/AB, 5 rounds each, 20 submits per sample.
# Processes run strictly one at a time: a concurrent process would contend for
# the same adapter and invalidate every sample. Each process keeps its own
# JSONL so no run overwrites another.
set -u
# Build rather than hard-code a target path: the worktree's .cargo/config.toml
# sets target-dir, and it moves with the worktree name.
cargo build --release --quiet || exit 1
EXE="$(cargo build --release --quiet --message-format=json 2>/dev/null \
    | sed -n 's/.*"executable":"\([^"]*trit-coopmat\.exe\)".*/\1/p' | tail -1)"
[ -x "$EXE" ] || { echo "could not locate the built trit-coopmat binary" >&2; exit 1; }
out="results"
mkdir -p "$out"
status=0
for shape in "$@"; do
    i=0
    for order in ab ba ba ab; do
        i=$((i + 1))
        f="$out/${shape}-p${i}-${order}.jsonl"
        "$EXE" run --shape "$shape" --order "$order" >"$f" 2>"$out/${shape}-p${i}-${order}.err"
        rc=$?
        printf '%-16s p%d %-3s rc=%s %s\n' "$shape" "$i" "$order" "$rc" \
            "$(grep -o '"median_paired_time_change_percent":[-0-9.]*' "$f" | tail -1)"
        [ "$rc" -ne 0 ] && status=1
    done
done
exit $status
