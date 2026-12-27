// 三值权重 × f32 激活：16×16 共享内存 tile。
// C[m][n] = Σ_k A[m][k] · B[n][k]；A 为双导轨三值位平面，B 为列主序 f32。
// 一个 workgroup 算 16 行 × 16 列，B 的 16 列 × 32 个 k 装进共享内存后被 16 行复用。

struct Params {
    m: u32,
    n: u32,
    k: u32,
    words: u32,
};

@group(0) @binding(0) var<storage, read> a_pos: array<u32>;
@group(0) @binding(1) var<storage, read> a_neg: array<u32>;
@group(0) @binding(2) var<storage, read> b: array<vec4<f32>>;
@group(0) @binding(3) var<storage, read_write> out: array<f32>;
@group(0) @binding(4) var<uniform> params: Params;

var<workgroup> atile: array<vec4<f32>, 128>;
var<workgroup> btile: array<vec4<f32>, 144>; // 16 列 × 9（填充 1 个 vec4，避开 bank 冲突）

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
    let row = lid / 16u;
    let col = lid % 16u;
    let stride = params.words * 8u;

    var acc = vec4<f32>(0.0);

    for (var w = 0u; w < params.words; w = w + 1u) {
        if (lid < 128u) {
            // B：128 线程各搬 1 个 vec4（16 列 × 8 个 vec4）。
            let c = lid / 8u;
            let j = lid % 8u;
            let gn = tile_n * 16u + c;
            if (gn < params.n) {
                btile[c * 9u + j] = b[gn * stride + w * 8u + j];
            } else {
                btile[c * 9u + j] = vec4<f32>(0.0);
            }
        } else {
            // A：另 128 线程各展开 1 个 vec4（4 个三值），较 16 线程串行高 8× 并行。
            let a = lid - 128u;
            let r = a / 8u;
            let u = a % 8u;
            let gm = tile_m * 16u + r;
            var ap = 0u;
            var an = 0u;
            if (gm < params.m) {
                ap = a_pos[gm * params.words + w];
                an = a_neg[gm * params.words + w];
            }
            atile[r * 8u + u] = select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(ap, u * 4u))
                - select(vec4<f32>(0.0), vec4<f32>(1.0), bit4(an, u * 4u));
        }
        workgroupBarrier();

        for (var j = 0u; j < 8u; j = j + 1u) {
            acc += atile[row * 8u + j] * btile[col * 9u + j];
        }
        workgroupBarrier();
    }

    let global_m = tile_m * 16u + row;
    let global_n = tile_n * 16u + col;
    if (global_m < params.m && global_n < params.n) {
        out[global_m * params.n + global_n] = acc.x + acc.y + acc.z + acc.w;
    }
}