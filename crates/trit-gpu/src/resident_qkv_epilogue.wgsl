// 推理专用 Q/K/V 投影 epilogue：64×32 三值 GEMM 写回直接乘行 scale，
// 并转成 heads 主序 [head][token][dh]，省掉 QKV 桥接与两次激活拷贝。
// 共享内存 atile 在 K 循环结束后复用为 32 token × 16 个 vec4 的转置写回缓冲。

struct QkvEpParams {
    m: u32,
    n: u32,
    k: u32,
    words: u32,
    dh: u32,
    _p0: u32,
    _p1: u32,
    _p2: u32,
}

@group(0) @binding(0) var<storage, read> a_pos: array<u32>;
@group(0) @binding(1) var<storage, read> a_neg: array<u32>;
@group(0) @binding(2) var<storage, read> b: array<vec4<f32>>;
@group(0) @binding(3) var<storage, read_write> dst: array<vec4<f32>>;
@group(0) @binding(4) var<uniform> ep: QkvEpParams;
@group(0) @binding(5) var<storage, read> scale: array<vec4<f32>>;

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
fn main_qkv(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_index) lid: u32,
) {
    let tile_m = wid.y;
    let tile_n = wid.x;
    let stride = ep.words * 8u;
    let tr = lid / 16u;
    let tc = lid % 16u;

    var a00 = vec4<f32>(0.0);
    var a01 = vec4<f32>(0.0);
    var a02 = vec4<f32>(0.0);
    var a03 = vec4<f32>(0.0);
    var a10 = vec4<f32>(0.0);
    var a11 = vec4<f32>(0.0);
    var a12 = vec4<f32>(0.0);
    var a13 = vec4<f32>(0.0);

    for (var w = 0u; w < ep.words; w = w + 1u) {
        let idx = lid / 8u;
        let u = lid % 8u;
        for (var k = 0u; k < 2u; k = k + 1u) {
            let row = idx + k * 32u;
            let gm = tile_m * 64u + row;
            var ap = 0u;
            var an = 0u;
            if (gm < ep.m) {
                ap = a_pos[gm * ep.words + w];
                an = a_neg[gm * ep.words + w];
            }
            atile[row * 9u + u] =
                select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(ap, u * 4u))
                - select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(an, u * 4u));
        }
        let gn = tile_n * 32u + idx;
        if (gn < ep.n) {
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
    let c0 = tile_n * 32u + tc;
    let c1 = c0 + 16u;
    var v0 = vec4<f32>(0.0);
    var v1 = vec4<f32>(0.0);
    if (gm4 < ep.m) {
        let sc = scale[gm4 >> 2u];
        let raw0 = vec4<f32>(sum4(a00), sum4(a01), sum4(a02), sum4(a03));
        let raw1 = vec4<f32>(sum4(a10), sum4(a11), sum4(a12), sum4(a13));
        if (c0 < ep.n) {
            v0 = raw0 * sc;
        }
        if (c1 < ep.n) {
            v1 = raw1 * sc;
        }
    }
    atile[tc * 16u + tr] = v0;
    atile[(tc + 16u) * 16u + tr] = v1;
    workgroupBarrier();

    let dh4 = ep.dh >> 2u;
    for (var k = 0u; k < 2u; k = k + 1u) {
        let v = lid + k * 256u;
        let tloc = v / 16u;
        let cvec = v % 16u;
        let token = tile_n * 32u + tloc;
        let col4 = tile_m * 64u + cvec * 4u;
        if (token < ep.n && col4 < ep.m) {
            let head = col4 / ep.dh;
            let loc4 = (col4 - head * ep.dh) >> 2u;
            dst[(head * ep.n + token) * dh4 + loc4] = atile[v];
        }
    }
}