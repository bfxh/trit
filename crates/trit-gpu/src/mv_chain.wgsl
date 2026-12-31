// 有限 Łukasiewicz 链多值内核（Ł_{n+1}）：每元素一个 u32，整数精确。
// levels = n，取值 0..=n；n=1 是二值链，n=2 是三值 Kleene/Ł3 链，n=3 是四值链，
// 一般 n 可到 1_000_000（与 trit-mv::Chain 上限一致）。Belnap FOUR 不是链，走 b4.wgsl。

struct ChainParams {
    n: u32,
    op: u32,
    kind: u32,
    count: u32,
}

@group(0) @binding(0) var<storage, read> a: array<u32>;
@group(0) @binding(1) var<storage, read> b: array<u32>;
@group(0) @binding(2) var<storage, read_write> out: array<u32>;
@group(0) @binding(3) var<uniform> p: ChainParams;

// kind: 0 Minimum, 1 Lukasiewicz, 2 Drastic, 3 NilpotentMinimum
fn tnorm(kind: u32, x: u32, y: u32, n: u32) -> u32 {
    if (kind == 0u) {
        return min(x, y);
    }
    if (kind == 1u) {
        let s = x + y;
        return select(0u, s - n, s > n);
    }
    if (kind == 2u) {
        if (y == n) {
            return x;
        }
        if (x == n) {
            return y;
        }
        return 0u;
    }
    let s = x + y;
    return select(0u, min(x, y), s > n);
}

@compute @workgroup_size(64, 1, 1)
fn chain_ops(@builtin(global_invocation_id) gid: vec3<u32>) {
    if (gid.x >= p.count) {
        return;
    }
    let x = a[gid.x];
    let y = b[gid.x];
    let n = p.n;
    var r = 0u;
    if (p.op == 0u) {
        // MV negation
        r = n - x;
    } else if (p.op == 1u) {
        r = min(x, y);
    } else if (p.op == 2u) {
        r = max(x, y);
    } else if (p.op == 3u) {
        r = tnorm(p.kind, x, y, n);
    } else if (p.op == 4u) {
        let nx = n - x;
        let ny = n - y;
        r = n - tnorm(p.kind, nx, ny, n);
    } else if (p.op == 5u) {
        if (p.kind == 0u) {
            r = select(y, n, x <= y);
        } else if (p.kind == 1u) {
            let v = (n - x) + y;
            r = min(v, n);
        } else if (p.kind == 3u) {
            if (x <= y) {
                r = n;
            } else {
                r = max(n - x, y);
            }
        }
    }
    out[gid.x] = r;
}