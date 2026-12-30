# trit-wspace unproven section (summary)

Gathers the "unproven section" of each results doc in one place, so it is not only written at the end of a single file. Each entry gives its source and what is needed to prove it.

## 1. Real model / task metrics

| Item | Current state | How to prove |
|---|---|---|
| End-to-end gain of f32 bias | Layer 0's three segments remeasured with real STS activations ([WSP-E2E-REAL-ACT.md](WSP-E2E-REAL-ACT.md)): query −18.4%, intermediate −10.3%, output −0.06%; full 6-layer f32/ternary forward landed ([WSP-BERT6-RESULTS.md](WSP-BERT6-RESULTS.md)), real input `rel_l2 1.16 / cos 0.47`; STS 64 pairs Pearson 0.733 / 0.546 / 0.247 (linear only / LN ternary / all ternary); per-channel scale 0.432; column-sidecar k≤16 no gain; int8 activations 0.7331; **GPTQ per-column compensation 0.8065** (§3.11), **per-group(32) + GPTQ 0.8272** (§3.12, 64 pairs); 128 pairs 0.7893 (§3.13); **full 1379 pairs: f32 baseline 0.8274, absmean 0.6870, GPTQ 0.7123, group=32 0.7143** (§3.14, GPTQ net gain +0.025, per-group nearly ineffective) | Larger rank sidecar; QAT; mixed precision |
| Larger models for WSP4 | Tested only on all-MiniLM-L6-v2 (103 tensors, 5,985,699 B); 82.7% of WSP2 | Larger model/GPU; different sparsity |
| DARE block-level rescaling | `dare` covers coordinate/row/layer/block dropout and reporting (`crates/trit-wspace/src/dare.rs`); block-level rescaling details unproven | Compare on real task vectors |
| Learned proposer | 4→8→1 random network + sampled oracle; holds out edits within a single artifact | Cross-task/cross-artifact holdout; real task oracle |
| Real task accuracy | This crate has no MATH-500/retrieval task readings | Real f32 model → ternary weights → task metrics |

## 2. Containers / interop

| Item | Current state | How to prove |
|---|---|---|
| GGUF ↔ llama.cpp | `TYPE_TRIT=100` is a custom type, upstream doesn't recognize it; tensor names not mapped to `blk.N.*` | Add the type or a converter on the llama.cpp side; test loading |
| GGUF does not preserve f32 bias magnitude | 103 tensors round-trip 67/103 byte-identical; 36 `.weight` with `biasf` differ only in biasf/checksum | Extend TYPE_TRIT data section or sidecar file |
| WSP3/WSP4 random access | Both are whole-stream compressed, cannot read randomly by block | Block-wise compression (independent code tables per block), accept compression ratio loss |
| WSP2 index | Fixed 64-row blocks; no mmap; default only checks length + trailer checksum | Adaptive blocks; mmap; full check on read |
| WSPM whole-model container | Blobs read fully into memory, no streaming/mmap or per-tensor random read; manifest `skipped`/original `source` don't enter the container (rebuilt manifest's `source` points to the container itself); MCP not wired | Streaming pack; chain with `read-block` for per-tensor read; MCP tools |
| GPU readings | `trit-gpu`'s `wspace_gpu` example only tests WF32 matmul (batch 512 6.6×, intermediate 4.1×) | Wire GPU into `analyze`/`repair` candidate batch evaluation (needs batch API + dependency boundary design) |

## 3. Editing / transactions / concurrency

| Item | Current state | How to prove |
|---|---|---|
| tile edits | Only rectangular blocks, only trits; no cross-layer copy/swap | Non-rectangular masks; cross-layer moves; tile-level diff |
| Concurrent write lock | advisory; only constrains CLI `run`; MCP not wired; cross-host/NFS unproven; stale 10 minutes | MCP integration; NFS lock semantics; lock renewal for long commands |
| Audit log | `patch --log` append mode; repeated application creates duplicate entries | Idempotency key/dedup; concurrent append lock already covered by CLI |

## 4. Publish / implementation boundaries

| Item | Current state | How to prove |
|---|---|---|
| `trit-codec` experimental layer | `publish = false`; `publish_graph` forbids publishable crates from depending on experimental layers | Promote or split out a publishable sub-crate |
| MCP tool surface | 21 tools; tile/index/lock/learned/gguf not all in MCP | Add MCP tools and schemas |

## 5. How to add new readings

- Every results doc's "unproven section" must be synced here (or at least linked).
- New readings must include: reproducible command, input distribution, sample count, random seed, machine/platform.
- Negative results must be written too (WSP3/rANS already handled this way).