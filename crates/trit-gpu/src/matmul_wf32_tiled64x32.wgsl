// 三值权重 × f32 激活：64×32 共享内存 tile（常驻前向专用）。
// 256 线程按 16×16 排布，各算 4 行 ×2 列输出（行 tr+16k，列 tc/tc+16）；
// 每个 word 每线程载 2 个 A vec4 与 1 个 B vec4，B 全局读次数相对 32×32 减半。

struct Params {
    m: u32,
    n: u32,
    k: u32,
    words: u32,
}

@group(0) @binding(0) var<storage, read> a_pos: array<u32>;
@group(0) @binding(1) var<storage, read> a_neg: array<u32>;
@group(0) @binding(2) var<storage, read> b: array<vec4<f32>>;
@group(0) @binding(3) var<storage, read_write> out: array<f32>;
@group(0) @binding(4) var<uniform> params: Params;

var<workgroup> atile: array<vec4<f32>, 576>; // 64 行 × 9（填充 1 个 vec4）
var<workgroup> btile: array<vec4<f32>, 288>; // 32 列 × 9

fn bit4(word: u32, base: u32) -> vec4<bool> {
    return vec4<bool>(
        (word & (1u << base)) != 0u,
        (word & (1u << (base + 1u))) != 0u,
        (word & (1u << (base + 2u))) != 0u,
        (word & (1u << (base + 3u))) != 0u,
    );
}

@compute @workgroup_size(256)
fn main(
    @builtin(workgroup_id) wid: vec3<u32>,
    @builtin(local_invocation_index) lid: u32,
) {
    let tile_m = wid.y;
    let tile_n = wid.x;
    let stride = params.words * 8u;
    let tr = lid / 16u;
    let tc = lid % 16u;

    var x00 = vec4<f32>(0.0);
    var x01 = vec4<f32>(0.0);
    var x02 = vec4<f32>(0.0);
    var x03 = vec4<f32>(0.0);
    var x10 = vec4<f32>(0.0);
    var x11 = vec4<f32>(0.0);
    var x12 = vec4<f32>(0.0);
    var x13 = vec4<f32>(0.0);

    for (var w = 0u; w < params.words; w = w + 1u) {
        let idx = lid / 8u;
        let u = lid % 8u;
        for (var k = 0u; k < 2u; k = k + 1u) {
            let row = idx + k * 32u;
            let gm = tile_m * 64u + row;
            var ap = 0u;
            var an = 0u;
            if (gm < params.m) {
                ap = a_pos[gm * params.words + w];
                an = a_neg[gm * params.words + w];
            }
            atile[row * 9u + u] =
                select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(ap, u * 4u))
                - select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(an, u * 4u));
        }
        let gn = tile_n * 32u + idx;
        if (gn < params.n) {
            btile[idx * 9u + u] = b[gn * stride + w * 8u + u];
        } else {
            btile[idx * 9u + u] = vec4<f32>(0.0);
        }
        workgroupBarrier();

        for (var j = 0u; j < 8u; j = j + 1u) {
            let b0 = btile[tc * 9u + j];
            let b1 = btile[(tc + 16u) * 9u + j];
            let a0 = atile[tr * 9u + j];
            let a1 = atile[(tr + 16u) * 9u + j];
            let a2 = atile[(tr + 32u) * 9u + j];
            let a3 = atile[(tr + 48u) * 9u + j];
            x00 += a0 * b0;
            x01 += a1 * b0;
            x02 += a2 * b0;
            x03 += a3 * b0;
            x10 += a0 * b1;
            x11 += a1 * b1;
            x12 += a2 * b1;
            x13 += a3 * b1;
        }
        workgroupBarrier();
    }

    let c0 = tile_n * 32u + tc;
    let c1 = c0 + 16u;
    let rbase = tile_m * 64u + tr;
    if (c0 < params.n) {
        if (rbase < params.m) {
            out[rbase * params.n + c0] = x00.x + x00.y + x00.z + x00.w;
        }
        if (rbase + 16u < params.m) {
            out[(rbase + 16u) * params.n + c0] = x01.x + x01.y + x01.z + x01.w;
        }
        if (rbase + 32u < params.m) {
            out[(rbase + 32u) * params.n + c0] = x02.x + x02.y + x02.z + x02.w;
        }
        if (rbase + 48u < params.m) {
            out[(rbase + 48u) * params.n + c0] = x03.x + x03.y + x03.z + x03.w;
        }
    }
    if (c1 < params.n) {
        if (rbase < params.m) {
            out[rbase * params.n + c1] = x10.x + x10.y + x10.z + x10.w;
        }
        if (rbase + 16u < params.m) {
            out[(rbase + 16u) * params.n + c1] = x11.x + x11.y + x11.z + x11.w;
        }
        if (rbase + 32u < params.m) {
            out[(rbase + 32u) * params.n + c1] = x12.x + x12.y + x12.z + x12.w;
        }
        if (rbase + 48u < params.m) {
            out[(rbase + 48u) * params.n + c1] = x13.x + x13.y + x13.z + x13.w;
        }
    }
}