// W3 投影 split-K 主内核：沿 K 词切成 `splits` 路，64×32 三值 GEMM 仅累加原始和，
// 写 token-major 部分和缓冲；由 reduce 内核合并后乘行 scale + 残差。

struct W3SplitParams {
    m: u32,
    n: u32,
    k: u32,
    words: u32,
    chunk: u32,
    splits: u32,
    _p0: u32,
    _p1: u32,
}

@group(0) @binding(0) var<uniform> prm: W3SplitParams;
@group(0) @binding(1) var<storage, read> a_pos: array<u32>;
@group(0) @binding(2) var<storage, read> a_neg: array<u32>;
@group(0) @binding(3) var<storage, read> b: array<vec4<f32>>;
@group(0) @binding(4) var<storage, read_write> part: array<vec4<f32>>;

var<workgroup> atile: array<vec4<f32>, 576>;
var<workgroup> btile: array<vec4<f32>, 288>;

fn bit4(word: u32, base: u32) -> vec4<bool> {
    return vec4<bool>(
        (word & (1u << base)) != 0u,
        (word & (1u << (base + 1u))) != 0u,
        (word & (1u << (base + 2u))) != 0u,
        (word & (1u << (base + 3u))) != 0u,
    );
}

fn sum4(v: vec4<f32>) -> f32 {
    return v.x + v.y + v.z + v.w;
}

@compute @workgroup_size(256)
fn main_w3s(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_index) lid: u32,
) {
    let split = wid.z;
    let tile_m = wid.y;
    let tile_n = wid.x;
    let stride = prm.words * 8u;
    let tr = lid / 16u;
    let tc = lid % 16u;
    let w0 = split * prm.chunk;
    let w1 = min(w0 + prm.chunk, prm.words);

    var a00 = vec4<f32>(0.0);
    var a01 = vec4<f32>(0.0);
    var a02 = vec4<f32>(0.0);
    var a03 = vec4<f32>(0.0);
    var a10 = vec4<f32>(0.0);
    var a11 = vec4<f32>(0.0);
    var a12 = vec4<f32>(0.0);
    var a13 = vec4<f32>(0.0);

    for (var w = w0; w < w1; w = w + 1u) {
        let idx = lid / 8u;
        let u = lid % 8u;
        for (var k = 0u; k < 2u; k = k + 1u) {
            let row = idx + k * 32u;
            let gm = tile_m * 64u + row;
            var ap = 0u;
            var an = 0u;
            if (gm < prm.m) {
                ap = a_pos[gm * prm.words + w];
                an = a_neg[gm * prm.words + w];
            }
            atile[row * 9u + u] =
                select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(ap, u * 4u))
                - select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(an, u * 4u));
        }
        let gn = tile_n * 32u + idx;
        if (gn < prm.n) {
            btile[idx * 9u + u] = b[gn * stride + w * 8u + u];
        } else {
            btile[idx * 9u + u] = vec4<f32>(0.0);
        }
        workgroupBarrier();

        let rbase = tr * 4u;
        for (var j = 0u; j < 8u; j = j + 1u) {
            let b0 = btile[tc * 9u + j];
            let b1 = btile[(tc + 16u) * 9u + j];
            let a0 = atile[rbase * 9u + j];
            let a1 = atile[(rbase + 1u) * 9u + j];
            let a2 = atile[(rbase + 2u) * 9u + j];
            let a3 = atile[(rbase + 3u) * 9u + j];
            a00 += a0 * b0;
            a01 += a1 * b0;
            a02 += a2 * b0;
            a03 += a3 * b0;
            a10 += a0 * b1;
            a11 += a1 * b1;
            a12 += a2 * b1;
            a13 += a3 * b1;
        }
        workgroupBarrier();
    }

    let gm4 = tile_m * 64u + tr * 4u;
    let m4 = prm.m >> 2u;
    let col4 = gm4 >> 2u;
    let base = split * prm.n * m4;
    let c0 = tile_n * 32u + tc;
    let c1 = c0 + 16u;
    if (gm4 < prm.m) {
        let raw0 = vec4<f32>(sum4(a00), sum4(a01), sum4(a02), sum4(a03));
        let raw1 = vec4<f32>(sum4(a10), sum4(a11), sum4(a12), sum4(a13));
        if (c0 < prm.n) {
            part[base + c0 * m4 + col4] = raw0;
        }
        if (c1 < prm.n) {
            part[base + c1 * m4 + col4] = raw1;
        }
    }
}