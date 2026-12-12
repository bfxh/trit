// Direct K stripes, no cooperative operand staging. A and transposed B retain
// their original unpadded row strides. Only the optional scratch epilogue uses LDS.
struct Params { m:u32, n:u32, words:u32 }
@group(0) @binding(0) var<storage,read> ap:array<u32>;
@group(0) @binding(1) var<storage,read> an:array<u32>;
@group(0) @binding(2) var<storage,read> bp:array<u32>;
@group(0) @binding(3) var<storage,read> bn:array<u32>;
@group(0) @binding(4) var<storage,read_write> dst:array<i32>;
@group(0) @binding(5) var<uniform> p:Params;
struct Block { a:vec4i, b:vec4i, c:vec4i, d:vec4i }
fn dot4(am:u32, asgn:u32, bm:vec4u, bsgn:vec4u)->vec4i {
    let v=vec4u(am)&bm; let opp=v&(vec4u(asgn)^bsgn);
    return vec4i(countOneBits(v))-2*vec4i(countOneBits(opp));
}
fn partial4(origin:vec2u, lane:u32, stride:u32)->Block {
    // Clamp *line* before dereferencing. Duplicates only feed nonexistent
    // edge outputs, which are suppressed at the store. No special bulk buffer.
    let offs=vec4u(0u,1u,2u,3u);
    let ra=min(vec4u(origin.y)+offs,vec4u(p.m-1u))*p.words;
    let cb=min(vec4u(origin.x)+offs,vec4u(p.n-1u))*p.words;
    var s:Block;
    for(var w=lane;w<p.words;w+=stride){
        let a=ra+vec4u(w); let b=cb+vec4u(w);
        let sa=vec4u(an[a.x],an[a.y],an[a.z],an[a.w]);
        let ma=vec4u(ap[a.x],ap[a.y],ap[a.z],ap[a.w])^sa;
        let sb=vec4u(bn[b.x],bn[b.y],bn[b.z],bn[b.w]);
        let mb=vec4u(bp[b.x],bp[b.y],bp[b.z],bp[b.w])^sb;
        s.a+=dot4(ma.x,sa.x,mb,sb); s.b+=dot4(ma.y,sa.y,mb,sb);
        s.c+=dot4(ma.z,sa.z,mb,sb); s.d+=dot4(ma.w,sa.w,mb,sb);
    }
    return s;
}
fn put1(r:u32,c:u32,v:i32){if(r<p.m && c<p.n){dst[r*p.n+c]=v;}}
fn putrow(r:u32,c:u32,v:vec4i){put1(r,c,v.x);put1(r,c+1u,v.y);put1(r,c+2u,v.z);put1(r,c+3u,v.w);}
fn putblock(o:vec2u,s:Block){putrow(o.y,o.x,s.a);putrow(o.y+1u,o.x,s.b);putrow(o.y+2u,o.x,s.c);putrow(o.y+3u,o.x,s.d);}
fn macro_origin(g:vec3u,t:u32)->vec2u {return vec2u(g.x*16u+(t&3u)*4u,g.y*8u+(t>>2u)*4u);}

// Serial-K control: same direct operands/arithmetic, all 16 outputs per lane.
@compute @workgroup_size(64)
fn main_stripe_solo(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32){
    let o=vec2u(g.x*32u+(tid&7u)*4u,g.y*32u+(tid>>3u)*4u);
    putblock(o,partial4(o,0u,1u));
}

// One end-of-K transpose and reduction. Plane j has its own 64 u32 slots;
// permute the 8 lanes by the low 3 bits of j in both producer and consumer.
var<workgroup> ps:array<i32,1024>;
fn addr(plane:u32,tid:u32)->u32{return (plane<<6u)+(tid^(plane&7u));}
fn stage_row(plane:u32,tid:u32,v:vec4i){
    ps[addr(plane,tid)]=v.x;ps[addr(plane+1u,tid)]=v.y;
    ps[addr(plane+2u,tid)]=v.z;ps[addr(plane+3u,tid)]=v.w;
}
@compute @workgroup_size(64)
fn main_stripe_lds8(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32){
    let lane=tid&7u;let o=macro_origin(g,tid>>3u);
    let s=partial4(o,lane,8u);
    stage_row(0u,tid,s.a);stage_row(4u,tid,s.b);stage_row(8u,tid,s.c);stage_row(12u,tid,s.d);
    workgroupBarrier();
    var xy=vec2i(0);let base=tid&~7u;
    for(var k=0u;k<8u;k++){
        xy+=vec2i(ps[addr(lane,base+k)],ps[addr(lane+8u,base+k)]);
    }
    let r=o.y+(lane>>2u);let c=o.x+(lane&3u);
    put1(r,c,xy.x);put1(r+2u,c,xy.y);
}
