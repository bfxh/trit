// W3 split-K 归约：合并多路部分和，乘行 scale 并加残差，直接写 token-major 输出。

struct W3ReduceParams {
    m: u32,
    n: u32,
    k: u32,
    words: u32,
    chunk: u32,
    splits: u32,
    _p0: u32,
    _p1: u32,
}

@group(0) @binding(0) var<uniform> prm: W3ReduceParams;
@group(0) @binding(1) var<storage, read> part: array<vec4<f32>>;
@group(0) @binding(2) var<storage, read> scale: array<vec4<f32>>;
@group(0) @binding(3) var<storage, read> skip: array<vec4<f32>>;
@group(0) @binding(4) var<storage, read_write> out: array<vec4<f32>>;

@compute @workgroup_size(256)
fn main_w3r(@builtin(global_invocation_id) gid: vec3<u32>) {
    let m4 = prm.m >> 2u;
    let total = prm.n * m4;
    let idx = gid.x;
    if (idx >= total) {
        return;
    }
    let col4 = idx % m4;
    var sum = vec4<f32>(0.0);
    for (var i = 0u; i < prm.splits; i = i + 1u) {
        sum += part[i * total + idx];
    }
    out[idx] = sum * scale[col4] + skip[idx];
}