# cram-drift-2d (M0a)

**M0a** of CRAM + 3D drift: a 2D obstacle-grid trajectory dataset + BFS oracle.
Design in [`docs/research/CRAM-3D-DRIFT.md`](../../docs/research/CRAM-3D-DRIFT.md).

- 8×8 grid, 20% obstacles, start `(0,0)`, goal is the farthest point in the BFS reachable set (ties take smallest index).
- Paths come from BFS (fixed neighbor order: up, right, down, left), the whole dataset is deterministic.
- Rust is the delivered implementation; `python/bfs_ref.py` is an independent oracle (not delivered) used for line-by-line cross-checking.

## Reproduction

```bash
cargo test --release
cargo run --release -- --tasks 1000 --out dataset.jsonl
python python/bfs_ref.py --check dataset.jsonl
# 行数 1000｜DIFF 0
```

## Image format for driftnet

`--images images.bin` renders each trajectory as **32×32 three-channel NHWC uint8** (8×8 each cell upscaled 4×,
trajectory pixel 255), matching driftnet `crates/qat/src/data.rs`'s read format:
1000 entries = **3,072,000 bytes**. Can be used directly as input to `qat train --data images.bin`;
the generator output head is still 3×32×32, energy side takes the R channel binarized.

## Acceptance

- `cargo test`: 4 property tests (path contiguous / no obstacle hits, length equals BFS distance, unreachable returns None,
  goal is the farthest reachable point).
- Python oracle vs Rust output **DIFF 0** (same seed, same neighbor order).
- This is M0a's oracle; M0b's drift generator and M0c's energy comparison not implemented yet.

## Boundaries

- This package only has 2D data and BFS oracle; the 1-NFE generator and training loop are in `/d/KF/driftnet`
  (`crates/driftnet` inference, `crates/qat` training, ternary weights, reusing `trit@fe93a76`).
- No 3D, no CRAM energy; M0b/M0c add energy terms/post-hoc filtering on top of driftnet,
  **not writing a generator from scratch**.