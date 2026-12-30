# device-env local container image (when Docker Hub is unavailable)

`device_matrix.py` supports two container kinds:

1. Official Rust image (when network reachable): `--docker-image rust:1.100-bookworm`;
2. Local scratch image: pack Linux-compiled `device_adapt` / `device_env_check`
   with glibc loader/libs into a minimal image, `docker import` suffices, no pull needed.

## Build the local image (Linux or WSL, x86_64)

```bash
# 1) 编译（target 可指向任意可写目录）
CARGO_TARGET_DIR=/tmp/trit-device-target CARGO_TERM_COLOR=never \
  cargo build --locked --release -p trit-gpu \
  --example device_adapt --example device_env_check

# 2) 组装最小 rootfs（只含二进制与运行时库）
STAGE=/tmp/trit-device-stage
rm -rf "$STAGE"
mkdir -p "$STAGE/app" "$STAGE/lib/x86_64-linux-gnu" "$STAGE/lib64"
cp /tmp/trit-device-target/release/examples/device_adapt "$STAGE/app/"
cp /tmp/trit-device-target/release/examples/device_env_check "$STAGE/app/"
cp -L /lib/x86_64-linux-gnu/libc.so.6 "$STAGE/lib/x86_64-linux-gnu/"
cp -L /lib/x86_64-linux-gnu/libm.so.6 "$STAGE/lib/x86_64-linux-gnu/"
cp -L /lib/x86_64-linux-gnu/libgcc_s.so.1 "$STAGE/lib/x86_64-linux-gnu/"
cp -L /lib64/ld-linux-x86-64.so.2 "$STAGE/lib64/"
tar -C "$STAGE" -cf trit-device-env.tar .

# 3) 在 Docker 宿主机导入（Windows 用 Docker Desktop 的 docker.exe）
docker import --platform linux/amd64 trit-device-env.tar trit-device-env:local
```

After import delete the temporary tar at repo root: `rm trit-device-env.tar`.

## Run

```bash
# 两个容器配额做检测：2 CPU / 8 CPU
python scripts/device_matrix.py \
  --skip-docker \
  --docker-local-image trit-device-env:local \
  --docker-local-cpusets 0-1,0-7 \
  --out matrix.json
```

Or manually:

```bash
docker run --rm --cpuset-cpus 0-1 trit-device-env:local /app/device_adapt --seed 7
docker run --rm --cpuset-cpus 0-7 trit-device-env:local /app/device_env_check
```

## Notes

- The image has no shell/rustc, `device_env_check`'s rustc field is `unknown`;
- The image only applies to Linux containers of the same arch/glibc family; cross-distro/ARM64 need separate rebuilds;
- Prefer official `rust:*` images when network is available, the script's `--docker-image` mode
  pulls automatically.