# Multi-environment / multi-container verification matrix (2026-11-14)

On the same `feat/device-adapt` code, run on the native host, WSL Linux, and two real containers
(2 CPU / 8 CPU cpuset):

- `device_adapt` (synthetic device simulation + QAT policy, 64 lines of JSON);
- `device_env_check` (OS/arch/core count/SIMD backend + CPU full-plan latency + NPU model values).

**Boundary**: these environments share the same physical machine (native Windows / WSL / Docker Desktop),
not cross-hardware; the matrix verifies **portability and environment detection**, not cross-machine performance conclusions.

## 1. Results

| Environment | Type | adapt | status | Cores | SIMD backend | rustc |
|---|---|---|---:|---:|---|---|
| native Windows | host | 64 lines | **PASS** | 24 | popcnt | 1.99.0 |
| WSL Ubuntu-24.04 | Linux | 64 lines | **DRIFT** | 24 | popcnt | 1.98.0-nightly |
| container `cpuset=0-1` | Linux container | 64 lines | **DRIFT** | **2** | popcnt | unknown (scratch image has no rustc) |
| container `cpuset=0-7` | Linux container | 64 lines | **DRIFT** | **8** | popcnt | unknown |

- **Structural invariants pass**: all 4 environments have 64 lines; the first 13 lines (7 anchors + 4
  calibration + 2 plan_wins) are **bit-for-bit identical**, `plan_wins` counts are exactly the same
  (train `[13,371,6,51,294,0,384,33]`, test `[0,80,0,2,72,0,80,14]`).
- **Policy train/eval drift**: WSL and the two containers vs native max metric difference **0.794**
  (`worst` sample ratio 1.951 vs 1.157); train-set accuracy native 0.963 vs
  Linux 0.931. Cause mixes OS, Rust version (1.99 vs 1.98 nightly) and training float
  path; **the simulation pre-stage is reproducible, post-training policy readings are not bit-reproducible**.
- **Consistent between containers**: the two containers use the same Linux binary, `device_adapt` output
  **byte-for-byte identical** (`cmp` passed), showing cpuset quota doesn't affect the synthetic policy; the difference is only in
  environment detection's CPU plan latency.
- **Environment detection works**: containers report `cpus=2/8` respectively; CPU full-plan latency on 512×4096×512
  (24 threads → 2/8 threads):

  | Environment | cpu_u64 | cpu_simd |
  |---|---:|---:|
  | native Windows (24) | 6.707 ms | 17.655 ms |
  | WSL (24) | 6.163 ms | 12.074 ms |
  | container (2) | 34.231 ms | 56.578 ms |
  | container (8) | 10.039 ms | 17.693 ms |

## 2. Docker network limits and local image

Direct Docker Hub access on this machine times out, and mirror pulls are incomplete; the default `rust:1.100-bookworm` /
`rust:1.88-bookworm` containers **did not run** this round. To complete real container verification, built a local scratch image
`trit-device-env:local` (4.9MB) from a WSL-compiled Linux binary + glibc loader/libs, then started two containers with `--cpuset-cpus`.

- Official image mode is still kept: when network is reachable,
  `python scripts/device_matrix.py --docker-image rust:1.100-bookworm` will
  auto pull + run;
- Local image build steps in `containers/device-env/README.md`;
- Local image has no shell/rustc, so `device_env_check`'s rustc field is `unknown`;
  that is part of the detection result.

## 3. Reproduction

```bash
# 原生 + WSL + 两个本地容器（不进 Docker Hub）
python scripts/device_matrix.py \
  --skip-docker \
  --docker-local-image trit-device-env:local \
  --docker-local-cpusets 0-1,0-7 \
  --out matrix.json

# 网络可用时：官方 Rust 镜像（1.100 + 1.88）
python scripts/device_matrix.py \
  --docker-image rust:1.100-bookworm \
  --docker-image rust:1.88-bookworm \
  --out matrix-official.json
```

`device_matrix.py` outputs PASS / DRIFT / FAIL:

- **PASS**: 64 lines, pre-stage and metrics all identical;
- **DRIFT**: structure/pre-stage/plan_wins identical, but post-training metrics differ (all WSL/containers in this matrix
  are of this kind);
- **FAIL**: nonzero exit code, or line count/structure/pre-stage/plan_wins mismatch.

## 4. Conclusions and next steps

1. **Simulator and policy interface are stable across environments**: device sampling, plan coverage, plan_wins are
   fully identical on Windows/Linux/containers.
2. **Training is not reproducible across compilers**: to treat readings as a hard contract, needs fixed-point/integer training,
   or set an explicit tolerance for DRIFT; the current matrix chooses to report explicitly rather than hide.
3. **Container isolation detection works**: cpuset 2 vs 8 correctly identified, CPU plan latency changes with quota;
   same binary produces identical output across containers.
4. **Unproven**: GPU containers (nvidia runtime exists but wgpu container not run), different CPU architectures
   (ARM64), different distros, cross-physical-machine. Next step is GPU container and ARM64 matrix.