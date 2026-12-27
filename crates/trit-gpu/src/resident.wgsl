// 0: LN → B, 1: Q/K/V → heads, 2: heads → O, 3: residual, 4: ReLU → B; op 高位 16 表示不写 saved。
struct Shape { t:u32, d:u32, dh:u32, op:u32 }
@group(0) @binding(0) var<uniform> p: Shape;
@group(0) @binding(1) var<storage,read> src: array<f32>;
@group(0) @binding(2) var<storage,read_write> dst: array<f32>;
@group(0) @binding(3) var<storage,read> scale: array<f32>;
@group(0) @binding(4) var<storage,read> skip: array<f32>;
@group(0) @binding(5) var<storage,read_write> saved: array<f32>;

@compute @workgroup_size(128)
fn main(@builtin(global_invocation_id) g:vec3u){
    let i=g.x; let op=p.op&15u; let keep=p.op<16u;
    let padded=op==0u || op==2u || op==4u;
    let pitch=select(p.d,((p.d+31u)/32u)*32u,padded);
    let j=i%pitch;
    let t=i/pitch;
    if t>=p.t {return;}
    if j>=p.d {dst[i]=0.0;return;}
    let head=((j/p.dh)*p.t+t)*p.dh+j%p.dh;
    let dt=j*p.t+t;
    switch op {
        case 0u: {dst[i]=src[t*p.d+j];}
        case 1u: {dst[head]=src[dt]*scale[j];}
        case 2u: {let v=src[head]; if keep {saved[dt]=v;} dst[i]=v;}
        case 3u: {let v=src[dt]*scale[j]; if keep {saved[i]=v;} dst[i]=skip[i]+v;}
        default: {let v=max(0.0,src[dt]*scale[j]); if keep {saved[dt]=v;} dst[i]=v;}
    }
}