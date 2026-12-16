// Frozen Solo4 compute body. The input B column and the corresponding C
// column use the same compile-time step. No runtime mode and no input repack.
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
    let cb=min(vec4u(origin.x)+offs*PANEL,vec4u(p.n-1u))*p.words;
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
fn putrow(r:u32,c:u32,v:vec4i){put1(r,c,v.x);put1(r,c+PANEL,v.y);put1(r,c+2u*PANEL,v.z);put1(r,c+3u*PANEL,v.w);}
fn putblock(o:vec2u,s:Block){putrow(o.y,o.x,s.a);putrow(o.y+1u,o.x,s.b);putrow(o.y+2u,o.x,s.c);putrow(o.y+3u,o.x,s.d);}

fn run_colmap(g:vec3u,tid:u32){
    let x=tid&7u;
    // For P in {1,2,4,8}, the 8 lanes are partitioned into panels of P.
    // t within the panel owns columns: panel_start+t+j*P, j=0..3.
    let col=(x&~(PANEL-1u))*4u+(x&(PANEL-1u));
    let o=vec2u(g.x*32u+col,g.y*32u+(tid>>3u)*4u);
    putblock(o,partial4(o,0u,1u));
}
