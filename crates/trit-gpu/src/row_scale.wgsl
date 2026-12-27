//! `dst[i] = src[i] * s[i / k]`：把「按行乘 scale」搬进显存。
//!
//! 存在的理由：`dlat = dw · s` 原先在主机上做（D=512 一步 246 万次乘），
//! 还得把 10 MB 的 `dlat` 传回显存。dW 现在直接落在显存里，这一乘就该在它旁边做。

struct RowScale {
    n: u32,
    k: u32,
    _a: u32,
    _b: u32,
};

@group(0) @binding(0) var<uniform> rs_p: RowScale;
@group(0) @binding(1) var<storage, read> rs_src: array<f32>;
@group(0) @binding(2) var<storage, read> rs_s: array<f32>;
@group(0) @binding(3) var<storage, read_write> rs_dst: array<f32>;

@compute @workgroup_size(64)
fn row_scale(@builtin(global_invocation_id) gid: vec3<u32>) {
    let i = gid.x;
    if (i >= rs_p.n) {
        return;
    }
    rs_dst[i] = rs_src[i] * rs_s[i / rs_p.k];
}