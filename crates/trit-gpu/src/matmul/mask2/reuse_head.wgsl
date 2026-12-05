// Direct u32 rails: identical dot4 and guarded scalar stores to Solo4.
struct Params { m:u32, n:u32, words:u32 }
@group(0) @binding(0) var<storage,read> ap:array<u32>;
@group(0) @binding(1) var<storage,read> an:array<u32>;
@group(0) @binding(2) var<storage,read> bp:array<u32>;
@group(0) @binding(3) var<storage,read> bn:array<u32>;
@group(0) @binding(4) var<storage,read_write> dst:array<i32>;
@group(0) @binding(5) var<uniform> p:Params;
fn dot4(am:u32, asgn:u32, bm:vec4u, bsgn:vec4u)->vec4i {
    let v=vec4u(am)&bm; let opp=v&(vec4u(asgn)^bsgn);
    return vec4i(countOneBits(v))-2*vec4i(countOneBits(opp));
}
fn put1(r:u32,c:u32,v:i32){if(r<p.m && c<p.n){dst[r*p.n+c]=v;}}
fn putrow(r:u32,c:u32,v:vec4i){put1(r,c,v.x);put1(r,c+1u,v.y);put1(r,c+2u,v.z);put1(r,c+3u,v.w);}
