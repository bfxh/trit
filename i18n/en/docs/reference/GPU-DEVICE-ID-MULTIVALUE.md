# GPU Device Identification and Multivalue Kernels (Belnap FOUR / K3 / Binary / MV Chain)

> **Scope**: Two new foundations in `trit-gpu`. (1) Generic GPU identity discovery (cross-backend enumeration, deduplication, stable fingerprint, JSON, open-by-canonical-index), replacing crate-private `--list-gpus`; (2) multivalue logic GPU kernels (Belnap FOUR dual-rail bit-slicing + finite MV chain integer kernel), putting binary, ternary, and quaternary values behind one entry point while preserving ternary and leaving room for future n-valued routes.

> **Snapshot**: 2026-12-28, branch `feat/gpu-device-id-b4`. Code entry points are `crates/trit-gpu/src/device_id.rs`, `crates/trit-gpu/src/bin/trit_gpu_id.rs`, `crates/trit-gpu/src/multivalue.rs`, `crates/trit-gpu/src/b4.wgsl`, `crates/trit-gpu/src/mv_chain.wgsl`, `crates/trit-gpu-raw/src/identity.rs`, `crates/trit-gpu-raw/src/mv.rs`, `crates/trit-gpu-raw/src/mv_raw.rs`, `crates/trit-gpu-raw/src/mv_b4.rs`, `crates/trit-gpu-raw/src/mv_chain.rs`, and `scripts/gpu_id_pool.py`, `crates/trit-gpu/src/wf32_tune_state/multivalue_tune.rs`.

## 0. One-minute conclusions

- **GPU identity**: `trit_gpu::device_id::scan()` enumerates every wgpu backend and merges aliases; each `physical` entry carries `id` (PCI first, then Vulkan `deviceUUID`, then `vendor:device:slug`), `vendor/device`, driver, LUID, limits, and all backend aliases. CLI entry: `cargo run -p trit-gpu --features gpu --bin trit-gpu-id`, supporting `--json`, `--all`, `--quiet`, `--id <fingerprint>`, `--open [N]`.
- **Multivalue closure**: `b4_apply` bit-slices 32 values per dual-rail pair and covers binary (`{F,T}`), ternary (`{F,T,N}`), and Belnap FOUR (`B=(1,1)` allowed); `ValueMode` normalizes conflicts per mode. The CPU reference calls `trit-belnap` directly. On Vulkan, `MultiValueGpu::new()` prefers the `RawMultiValue` persistent command buffer; non-Vulkan or init failure falls back to wgpu pipelines.
- **Arbitrary finite chains**: `chain_apply` mirrors `trit-mv::Chain` on GPU; `levels=1/2/3` cover binary/ternary/quaternary chains, up to `1_000_000` in general; supports four t-norms, t-conorm, negation, residuum, and lattice min/max.
- **Old routes stay intact**: existing ternary dot/matmul/resident inference kernels are untouched; FOUR only relaxes one constraint in the same dual-rail space, n-valued chains live in `mv_chain.wgsl`, and more encodings can be added later.

## 1. GPU device identification

### 1.1 Public entry points

| Entry point | Purpose | Evidence |
|---|---|---|
| `device_id::scan()` | Returns `GpuInventory { physical, adapters }`; `physical` is the canonical selection table, `adapters` keeps every backend adapter as-is | `crates/trit-gpu/src/device_id.rs` |
| `device_id::physical_devices()` | Hardware-only deduplicated GPU list | `crates/trit-gpu/src/device_id.rs` |
| `device_id::open(index, features)` | Opens canonical `physical[index]` and returns `OpenedGpu { instance, adapter, device, queue, info }` | `crates/trit-gpu/src/device_id.rs` |
| `trit-gpu-id` | Text table / `--json` / `--all` / `--quiet` / `--id <fingerprint>` / `--open [N]` self-check CLI | `crates/trit-gpu/src/bin/trit_gpu_id.rs` |
| `trit_gpu_raw::query_device_identity` | Reads `deviceUUID` / `driverUUID` / LUID from `VkPhysicalDeviceIDProperties`; returns `None` on non-Vulkan | `crates/trit-gpu-raw/src/identity.rs` |

### 1.2 Identification and dedup rules

- **Hardware filter**: `DeviceType::Cpu`, `DeviceType::Other`, and adapters whose names contain `llvmpipe` / `lavapipe` / `swiftshader` / `warp` / `software` are marked `is_software=true` and excluded from `physical` (still kept in `adapters` for debugging).
- **Cross-backend aliases**: adapters are sorted by backend priority `vulkan > metal > dx12 > gl > browser-webgpu`. Entries with the same strong fingerprint (`pci:` / `uuid:`) merge; entries with different strong fingerprints but identical `vendor:device:normalized-name`, exactly one card of that model so far, and disjoint backends also merge (handles Vulkan having only UUID while DX12 has only PCI); multiple identical cards each with PCI never merge by name.
- **Fingerprint priority**: `pci:<bus>` > `uuid:<deviceUUID>` > `vg:<vendor>:<device>:<slug>` > `name:<slug>`; after merging, obtaining a PCI bus ID upgrades the fingerprint to `pci:`, independent of enumeration order.
- **Canonical ordering**: `physical` sorts discrete-first, then name, vendor, device, `id`, and reassigns `index`; `open` uses the same builder to find the canonical adapter slot instead of guessing from raw enumeration order.
- **Local hardware reading**: `trit-gpu-id` prints 2 physical GPUs — `0: NVIDIA GeForce RTX 4060 Ti` (`pci=0000:81:00.0`, `uuid=e4710c84cf0b962bc6682657159d86fa`, `backends=vulkan,dx12`) and `1: Intel(R) Graphics` (`pci=0000:00:02.0`, `uuid=8680677d060000000002000000000000`, `backends=vulkan,dx12`); `--open 0` and `--open 1` both create devices successfully. The new selection entry matches `physical[].id` exactly: locally, `--id` with `pci:0000:81:00.0` plus `--quiet` prints `0`, and with `--open --quiet` it creates `VkDevice` successfully; an unknown fingerprint exits with `1`. `scripts/gpu_id_pool.py` maps target `--list-gpus` card names and types to the same `id`, falling back to physical indices. Reproduce with: `cargo run --offline -p trit-gpu --features gpu --bin trit-gpu-id`.

### 1.3 JSON fields and boundaries

- JSON has two top-level arrays, `physical` and `adapters`; each entry has `index`, `id`, `name`, `vendor_id`/`vendor_id_hex`, `vendor`, `device_id`/`device_id_hex`, `device_type`, `primary_backend`, `driver`, `driver_info`, `pci_bus_id`, `device_uuid`, `driver_uuid`, `luid`, `luid_valid`, `is_discrete`, `is_software`, `subgroup_min_size`, `subgroup_max_size`, `backends`, and `limits`.
- **Known boundaries**: only the Vulkan backend yields `deviceUUID`; multiple identical cards lacking PCI/UUID on their backends cannot be separated automatically and remain separate entries rather than merging by name; `index` is this module's canonical order, not the vendor driver index; `trit-parts --list-gpus` still uses its original private enumeration and was not forced onto a new dependency; `--id <fingerprint>` matches `physical[].id` only, `--json --id` prints one device object, and `--open --json` adds `opened` and `limits` around the device object.
- **Verification evidence**: `scan_is_deterministic_and_physical_table_is_canonical` and `open_by_canonical_index_matches_the_listed_device` in `crates/trit-gpu/tests/gpu_device_id.rs`; run `cargo test --offline -p trit-gpu --features gpu --test gpu_device_id`.

## 2. Multivalue GPU kernels

### 2.1 Belnap FOUR dual-rail bit-slicing (`b4.wgsl`)

- **Encoding**: 32 values pack into one `u32` pair (`t_plane`, `f_plane`); `N=(0,0)`, `F=(0,1)`, `T=(1,0)`, `B=(1,1)`. Binary uses only `{F,T}`, ternary only `{F,T,N}`, and FOUR unlocks `B`; this is bit-identical to the existing `pack_dual_rail` ternary layout (`pack_trits` uses the same convention).
- **Mode normalization**: `ValueMode::Belnap4` keeps values as-is; `Kleene3` maps conflicting `B` to unknown `N` (valid ternary inputs stay closed and never produce `B`); `Classical2` keeps only definite true `T` and maps everything else to `F`.
- **Operations**: `B4Op` covers `Not`, `And`, `Or`, `Implies`, `Equiv`, `Xor`, `Consensus`, `Gullibility`, `Conflation`. `Equiv`/`Xor` expand `(a⇒b)∧(b⇒a)` explicitly, handling `B/N` terms that cannot be simplified (`N≡B=T`, `B⊕B=B`).
- **Statistics**: `b4_counts` uses `countOneBits` plus atomics on GPU to count `N/F/T/B`, masking the tail word with `last_mask` so unused bits are excluded.
- **CPU parity**: `reference_b4` calls `trit_belnap::B4`'s `not/and/or/implies/equiv/xor/consensus/gullibility/conflation` directly instead of copying truth tables.

### 2.2 Arbitrary finite MV chains (`mv_chain.wgsl`)

- **Encoding**: one `u32` per element with values `0..=levels`; `levels=1` is the binary chain, `levels=2` ternary, `levels=3` quaternary, up to `1_000_000` in general. Semantics match `trit_mv::Chain` (integer-exact, no floats).
- **Operations**: `ChainOp` covers `Neg`, `WeakAnd` (min), `WeakOr` (max), `TNorm`, `TConorm`, `Residuum`; `TNorm` includes `Minimum`, `Lukasiewicz`, `Drastic`, `NilpotentMinimum` (see `crates/trit-mv/src/lib.rs`), and `Residuum` rejects Drastic.
- **Input validation**: host checks equal lengths, every value `<= levels`, and rejects Drastic residuum; `Chain::new` already enforces the level ceiling and shader additions cannot overflow.
- **CPU parity**: `reference_chain` calls `trit_mv::Chain`'s `neg/weak_and/weak_or/t_norm/t_conorm/residuum` directly.

### 2.3 Unified entry points and verification

| API | Purpose | Evidence |
|---|---|---|
| `MultiValueGpu::new()` | Builds a runner on canonical index 0 (discrete first); returns `None` without a hardware GPU | `crates/trit-gpu/src/multivalue.rs` |
| `MultiValueGpu::from_device(device, queue)` | Reuses caller wgpu device and creates three pipelines | `crates/trit-gpu/src/multivalue.rs` |
| `MultiValueGpu::from_opened(opened)` | Reuses an opened GPU and tries to attach the `RawMultiValue` persistent path | `crates/trit-gpu/src/multivalue.rs` |
| `uses_raw_resident()` / `raw_capacities()` | Reports whether the persistent path is active and the `(b4_ops 字数, b4_counts 字数, chain 元素数)` capacities | `crates/trit-gpu/src/multivalue.rs` |
| `RawMultiValue` | Persistent Vulkan path: `b4_apply` / `b4_counts` / `chain_apply` / `capacities()` | `crates/trit-gpu-raw/src/mv_raw.rs` |
| `b4_apply(op, mode, a, b)` | Bit-sliced logic operations; `b` may be empty for unary ops | `crates/trit-gpu/src/multivalue.rs` |
| `B4FusedGpu::apply(mode, a, b)` / `reference_fused` | One dispatch computes `Equiv`/`Xor`/`Consensus` together with one four-rail readback; `reference_fused` is the CPU parity path | `crates/trit-gpu/src/multivalue/fused.rs`, `crates/trit-gpu/src/b4_fused.wgsl` |
| `b4_counts(values)` | `N/F/T/B` distribution counts | `crates/trit-gpu/src/multivalue.rs` |
| `chain_apply(chain, op, kind, a, b)` | Finite chain operations | `crates/trit-gpu/src/multivalue.rs` |
| `pack_b4` / `pack_trits` / `unpack_b4` / `count_b4` / `reference_b4` / `reference_chain` | Packing, unpacking, and CPU references | `crates/trit-gpu/src/multivalue.rs` |

- **No-GPU validation**: `crates/trit-gpu/tests/wgsl_multivalue_naga.rs` adds `multivalue_wgsl_parses_and_validates_with_naga_without_gpu`; Naga 30 parses and validates `b4.wgsl` and `mv_chain.wgsl`; `every_wgsl_file_is_validated_or_a_known_fragment` in `crates/trit-gpu/tests/wgsl_naga_all.rs` registers and validates `b4.wgsl`, `mv_chain.wgsl`, and `b4_fused.wgsl` (3 tests pass locally).
- **Hardware parity**: the 5 tests in `crates/trit-gpu/tests/multivalue_gpu.rs` cover all nine B4 ops × three modes × multiple tail lengths, K3/binary closure, FOUR count tail masking, `levels=1/2/3/7/15` chains with all t-norm families/residuum, and out-of-range/length rejection; the 2 tests in `crates/trit-gpu/tests/multivalue_raw.rs` verify resident capacity reuse / power-of-two growth without shrinking, plus element-wise agreement between raw and wgpu fallback; the 3 tests in `crates/trit-gpu/tests/multivalue_reference.rs` verify packing round-trips, Belnap/Kleene/Classical reference tables, and chain references; run `cargo test --offline -p trit-gpu --features gpu --test multivalue_gpu --test multivalue_raw --test multivalue_reference --test wgsl_multivalue_naga --test gpu_device_id` (13 tests all pass on this machine); the new 1 test in `crates/trit-count/tests/gpu_multivalue.rs` and `crates/trit-count/examples/gpu_multivalue_exhaustive.rs` (`cargo run --offline -p trit-count --features gpu --example gpu_multivalue_exhaustive`) compare all `221` assignments across 3 modes × 9 ops, with measured `mismatches=0`, `escaping_modes_ops=4`, and `raw_resident=true`.
- **Fused kernel and interleaved A/B**: the 1 test in `crates/trit-gpu/tests/multivalue_fused.rs` passes parity across three modes, tail lengths `1/37/64/65/129`, CPU references, and sequential GPU ops; `crates/trit-gpu/examples/multivalue_fused_ab.rs` (11 interleaved rounds, median, Belnap4) readings: 4K `560.5 -> 108.2 µs` (`5.18×`), 64K `881.9 -> 284.0 µs` (`3.11×`), 1M `6721.5 -> 3489.0 µs` (`1.93×`), `mismatches=0`.
- **Resident multivalue throughput**: `crates/trit-gpu/examples/multivalue_bench.rs` measures `resident_raw=true`: 4096/65536/1048576 elements single Equiv median `133.2/232.7/1978.0 µs` (`30.8/281.6/530.1 Melem/s`), `1.69×/1.48×/1.15×` vs wgpu fallback, `mismatches=0`.
- **Boundaries**: the persistent path covers `b4.wgsl::b4_ops`, `b4.wgsl::b4_counts`, and `mv_chain.wgsl::chain_ops`, they are now wired into the `trit-count` FOUR exhaustive example/test, but still not into the `resident.rs` resident inference graph (see the §4 throughput decision); `trit-count` exhaustive coverage is currently direct truth tables for the 9 single ops, not arbitrary nested expression bytecode; `MultiValueGpu::new()` prefers `RawMultiValue` on Vulkan and falls back to `from_device` wgpu pipelines on non-Vulkan or persistent init failure; the `b4_apply` wgpu fallback still recreates buffers per call; the fused kernel `b4_fused.wgsl` uses a single wgpu four-rail readback and is not wired into `RawMultiValue` yet; there is no Naga→SPIR-V precompile cache yet; `chain_apply` lacks large-scale throughput comparisons.

## 3. Retrospective: useful old assets and viable routes

- **GPU pool scheduling now keyed by stable fingerprint**: `scripts/depth_sweep_lease.py` reads the lease key from `GpuSlot.lease_id`, names the lease file `gpu_<quoted>.json`, and records `gpu_id` in the lease JSON; `scripts/gpu_id_pool.py` maps target `--list-gpus` rows to `physical[].id` from `trit-gpu-id --json` by normalized name and type, falling back to physical indices; `detect_gpu_pool` in `scripts/depth_sweep.py` returns `GpuSlot` entries carrying the fingerprint.
- **Reusable device-state tuning**: `crates/trit-gpu/src/wf32_tune_state.rs`, `crates/trit-gpu/src/matmul_wf32_plan/state.rs`, and `crates/trit-gpu/examples/device_calibrate.rs` already form a "device profile + measured candidates + cache" route; `crates/trit-gpu/src/wf32_tune_state/multivalue_tune.rs` now hangs `RawResident`/`WgpuPipeline` multivalue candidates on the same `device_id::id` device-profile key (FNV-1a), with `TuneCache`-style lines persisted through `trit_fsguard`.
- **Reusable resident execution base**: `crates/trit-gpu/src/resident.rs`, `crates/trit-gpu-raw/src/infer.rs`, `crates/trit-gpu/examples/multiqueue_vk.rs`, and `crates/trit-gpu/src/gpu_arena.rs` cover resident single-block execution, native Vulkan record-once/submit-many, multi-queue timeline semaphore probes, and lifetime-graph aliasing; they remain the cheapest reuse surface before wiring multivalue kernels into real models.
- **Reusable logic foundations**: `crates/trit-belnap/src/lib.rs` provides Belnap FOUR and knowledge-order merging (formerly landing in `trit-clean` multi-source merging), while `crates/trit-mv/src/lib.rs` provides finite chains and four exact t-norms; this round wires both to GPU, filling the previous "CPU canonical implementation exists, GPU landing missing" gap without choosing only one.
- **Reusable GPU exhaustive template**: `crates/trit-count/src/gpu.rs` + `crates/trit-count/examples/gpu_exhaustive.rs` already have postfix-bytecode WGSL and CPU exhaustive parity; future FOUR/multivalue truth-table enumeration can reuse that bytecode and parity harness instead of writing another stack.
- **Still design-only routes**: the x86/ARM/mobile SoC multi-backend in `docs/plans/MULTI-CHIP.md`, NPU behavioral simulation in `crates/trit-gpu/examples/device_adapt/npu_sim.rs`, and behavioral device adaptation in `docs/DEVICE-ADAPT.md` are not real hardware capabilities; keep them as policy simulation references, never claims of implemented backends.
- **Negative-result reminders**: `docs/results/LESSONS.md` recorded subgroup SPIR-V being 4.5× slower than SIMT, 2-popcount 1.9% slower, and standalone split-K losing to 3-popc; new multivalue kernels should not blindly apply subgroup/shared-memory tricks and should run interleaved A/B under that standard first.

## 4. Next checklist (in priority order)

- [x] Wire `b4.wgsl` / `mv_chain.wgsl` into the `trit-gpu-raw` persistent command buffer: `RawMultiValue` keeps persistent staging/device buffers, descriptor pool, and a once-recorded command buffer, and `MultiValueGpu::new()` prefers the resident path (`multivalue_raw.rs` 2 tests pass locally)
- [x] Add `id` selection (`--id <fingerprint>`) and shell-friendly `--quiet` to `trit-gpu-id`, and switch GPU lease scripts to the stable fingerprint (`pci:0000:81:00.0` selection verified locally, `depth_sweep.py --self-test` 43/43 passes)
- [x] Let the `trit-count` GPU exhaustive evaluator reuse `multivalue.rs` packing/truth-table parity to cover FOUR Kleene/Belnap closure (`gpu_multivalue_exhaustive.rs` 221 assignments with `mismatches=0`, `gpu_multivalue.rs` 1 test passes)
- [x] Register multivalue kernel candidates in `wf32_tune_state` / `TuneCache`, cached by the device profile from `trit-gpu-id` (`wf32_tune_state/multivalue_tune.rs`: `profile_fingerprint` hashes `GpuDevice.id` with FNV-1a, `MvTuneCache` stores `RawResident`/`WgpuPipeline`, `multivalue_tune.rs` 2 tests pass locally)
- [x] Implement the `Equiv`/`Xor`/`Consensus` fused kernel in `b4_fused.wgsl` and `multivalue/fused.rs` (one dispatch writes Equiv/Consensus four rails; Xor unpacks by swapping Equiv rails): the 1 test in `multivalue_fused.rs` passes on hardware, and `multivalue_fused_ab.rs` interleaved A/B shows `5.18×/3.11×/1.93×` at 4K/64K/1M with `mismatches=0`
- [x] Keep ternary and binary routes alive: the fused API is parameterized via `ValueMode`, `mv_chain.wgsl`/`Chain::levels` are unchanged, the `b4` exhaustive run covers Belnap4/Kleene3/Classical2, and the 5 tests in `multivalue_gpu.rs` plus 3 in `multivalue_reference.rs` pass locally
- [x] Run the resident multivalue throughput/latency benchmark and record the inference-graph decision: `multivalue_bench.rs` measures raw resident 1M single op at `1978.0 µs` (`530.1 Melem/s`, `1.15×` the wgpu fallback) and fused 1M three ops at `3489.0 µs`; do not wire it into the `resident.rs` inference graph yet (the current resident graph is a WF32 matrix path with no four-value logic node, so keep it as a standalone optional API); both benchmarks report `mismatches=0`

## Unproven section

- Readings here come from one local run on RTX 4060 Ti + Intel iGPU; no real-hardware acceptance on AMD, Apple Metal, Android, or a GPU-less CI environment, and the Metal path can only rely on `wgpu::AdapterInfo` fields by code inspection (no Vulkan UUID).
- `device_id`'s cross-backend merge rule uses vendor/device/normalized-name plus disjoint backends only; multiple identical cards missing both PCI and UUID may produce extra entries — this is intentional rather than guessing.
- The resident multivalue path is verified only on Vulkan (local RTX 4060 Ti + Intel iGPU); non-Vulkan falls back to wgpu along the `RawMultiValue::new` returning `None` path; `gpu_id_pool.py` maps by name+type when card names match and falls back to physical index when D3D12/Vulkan enumeration names differ.
- `MvTuneCache` records candidate choices keyed by `(profile_fingerprint, op, mode, elems)` without automatic calibration writeback; `pick_measured` takes measured readings from the caller, and interleaved raw-vs-wgpu A/B readings are still only small-sample local runs (11 rounds, three sizes in `multivalue_bench.rs` / `multivalue_fused_ab.rs`).
- No full memory/throughput benchmark for multivalue kernels: this round only measures single-op Equiv resident-vs-fallback latency and Equiv+Xor+Consensus fused latency; `multivalue_gpu.rs` verifies per-element correctness and boundaries, not production inference throughput; the `resident.rs` decision is based on the current WF32 inference graph having no four-value logic node.
- FOUR exhaustive coverage currently covers direct truth tables and `b4_counts` parity for the 9 single ops over Belnap4 (4/16 cases), Kleene3 (3/9 cases), and Classical2 (2/4 cases); non-closed ops in Kleene3/Classical2 (Gullibility/Conflation/Consensus depending on mode) are reported as escape counts and witnesses rather than treated as errors; arbitrary nested B4 expression bytecode exhaustiveness is not covered yet.
- The routes in `docs/plans/MULTI-CHIP.md`, `docs/DEVICE-ADAPT.md`, and `npu_sim.rs` remain design/simulation and are outside this round's hardware verification scope.