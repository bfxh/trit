// Project writes both GEMM's compact [channel,token] and WF32's padded rows.
struct Shape { t:u32, d:u32, dh:u32, op:u32 }
@group(0) @binding(0) var<uniform> p: Shape;
@group(0) @binding(1) var<storage,read> x: array<f32>;
@group(0) @binding(2) var<storage,read> y: array<f32>;
@group(0) @binding(3) var<storage,read> z: array<f32>;
@group(0) @binding(4) var<storage,read> aux: array<f32>;
@group(0) @binding(5) var<storage,read_write> dst: array<f32>;
@group(0) @binding(6) var<storage,read_write> rows: array<f32>;
@group(0) @binding(7) var<storage,read_write> ds: array<f32>;

@compute @workgroup_size(64)
fn project(@builtin(global_invocation_id) id: vec3u) {
    let j = id.x;
    if j >= p.d { return; }
    let pitch = ((p.d+31u)/32u)*32u;
    var sum = 0.0;
    for (var t = 0u; t < p.t; t++) {
        let dt = j*p.t+t;
        let td = t*p.d+j;
        var g = 0.0;
        switch p.op {
            case 0u, 1u, 2u: { g = x[((j/p.dh)*p.t+t)*p.dh+j%p.dh]; }
            case 3u: { g = x[td]+aux[td]; }
            case 4u: { g = select(0.0,x[dt],aux[t*pitch+j]>0.0); }
            default: { g = x[td]; }
        }
        sum += g*y[dt];
        let v = g*z[j];
        dst[dt] = v;
        rows[t*pitch+j] = v;
    }
    ds[j] = sum;
}

@compute @workgroup_size(128)
fn reorder(@builtin(global_invocation_id) id: vec3u) {
    let i = id.x;
    if i >= p.t*p.d { return; }
    let t = i/p.d;
    let j = i%p.d;
    let dt = j*p.t+t;
    switch p.op {
        case 0u: { dst[i] = x[t*((p.d+31u)/32u)*32u+j]; }
        case 1u: { dst[i] = x[dt]; }
        case 2u: { dst[((j/p.dh)*p.t+t)*p.dh+j%p.dh] = x[dt]; }
        default: { dst[i] = (x[dt]+y[dt])+z[dt]; }
    }
}

var<workgroup> sums: array<f32,256>;
@compute @workgroup_size(256)
fn mse(@builtin(local_invocation_index) lane: u32) {
    let n = p.t*p.d;
    var acc = 0.0;
    for (var i = lane; i < n; i += 256u) {
        let diff = x[i]-y[i];
        dst[i] = 2.0*diff/f32(n);
        acc += diff*diff;
    }
    sums[lane] = acc;
    workgroupBarrier();
    for (var s = 128u; s > 0u; s = s >> 1u) {
        if lane < s { sums[lane] += sums[lane+s]; }
        workgroupBarrier();
    }
    if lane == 0u { ds[0] = sums[0]/f32(n); }
}
