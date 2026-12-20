/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul/mask2/ 下的
arith_core/colmap/stripe_core/stripe_wave/burst_core/burst_scalar/burst_vec/
reuse_head 静态 WGSL 源全文生成/核对；不要手改。
证明见 TritFormal.WgslMask2Variants（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def mask2ArithSource : String :=
  "// The same KW32 geometry for all four arithmetic experiments. Rust appends\n" ++
  "// exactly one arith_plane(), one arith_dot(), and a named compute entry point.\n" ++
  "// mask2.wgsl supplies the bindings, four shared planes, slot(), four(),\n" ++
  "// store_row(), and Acc. Nothing here repacks an input storage buffer.\n" ++
  "fn products4(ap0: u32, an0: u32, bp4: vec4u, bn4: vec4u) -> vec4i {\n" ++
  "    let x = vec4u(ap0); let y = vec4u(an0);\n" ++
  "    let pp = x & bp4; let nn = y & bn4;\n" ++
  "    let pn = x & bn4; let np = y & bp4;\n" ++
  "    return vec4i(countOneBits(pp)) + vec4i(countOneBits(nn))\n" ++
  "         - vec4i(countOneBits(pn)) - vec4i(countOneBits(np));\n" ++
  "}\n" ++
  "fn unions2(ap0: u32, an0: u32, bp4: vec4u, bn4: vec4u) -> vec4i {\n" ++
  "    let x = vec4u(ap0); let y = vec4u(an0);\n" ++
  "    let pp = x & bp4; let nn = y & bn4;\n" ++
  "    let pn = x & bn4; let np = y & bp4;\n" ++
  "    return vec4i(countOneBits(pp | nn)) - vec4i(countOneBits(pn | np));\n" ++
  "}\n" ++
  "\n" ++
  "fn stage_b_arith(tile_col: u32, line: u32, w: u32, lo: u32) {\n" ++
  "    var pos = 0u; var neg = 0u;\n" ++
  "    if (tile_col + line < p.n && lo + w < p.words) {\n" ++
  "        let t = (tile_col + line) * p.words + lo + w;\n" ++
  "        pos = bp[t]; neg = bn[t];\n" ++
  "    }\n" ++
  "    let addr = slot(line, w);\n" ++
  "    bmask[addr] = arith_plane(pos, neg); bsign[addr] = neg;\n" ++
  "}\n" ++
  "\n" ++
  "fn run_arith(wg: vec3u, id: vec3u) {\n" ++
  "    let row0 = wg.y * 16u; let col0 = wg.x * 32u;\n" ++
  "    let tid = id.y * 8u + id.x; let lane_word = tid & 31u;\n" ++
  "    var s: Acc;\n" ++
  "    for (var lo = 0u; lo < p.words; lo += 32u) {\n" ++
  "        for (var line = tid >> 5u; line < 16u; line += 2u) {\n" ++
  "            var pos = 0u; var neg = 0u;\n" ++
  "            if (row0 + line < p.m && lo + lane_word < p.words) {\n" ++
  "                let t = (row0 + line) * p.words + lo + lane_word;\n" ++
  "                pos = ap[t]; neg = an[t];\n" ++
  "            }\n" ++
  "            let addr = slot(line, lane_word);\n" ++
  "            amask[addr] = arith_plane(pos, neg); asign[addr] = neg;\n" ++
  "            stage_b_arith(col0, line, lane_word, lo);\n" ++
  "            stage_b_arith(col0, line + 16u, lane_word, lo);\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        let live = min(p.words - lo, 32u);\n" ++
  "        for (var w = 0u; w < live; w++) {\n" ++
  "            let a = slot(id.y, w); let b = slot(id.x, w);\n" ++
  "            let b0 = vec4u(bmask[b], bmask[b ^ ROW8], bmask[b ^ ROW16], bmask[b ^ ROW24]);\n" ++
  "            let b1 = vec4u(bsign[b], bsign[b ^ ROW8], bsign[b ^ ROW16], bsign[b ^ ROW24]);\n" ++
  "            s.r0 += arith_dot(amask[a], asign[a], b0, b1);\n" ++
  "            s.r8 += arith_dot(amask[a ^ ROW8], asign[a ^ ROW8], b0, b1);\n" ++
  "        }\n" ++
  "        if (p.words - lo > 32u) { workgroupBarrier(); }\n" ++
  "    }\n" ++
  "    let r = row0 + id.y; let c = col0 + id.x;\n" ++
  "    store_row(r, c, s.r0); store_row(r + 8u, c, s.r8);\n" ++
  "}\n" ++
  ""

def mask2ColmapSource : String :=
  "// Frozen Solo4 compute body. The input B column and the corresponding C\n" ++
  "// column use the same compile-time step. No runtime mode and no input repack.\n" ++
  "struct Params { m:u32, n:u32, words:u32 }\n" ++
  "@group(0) @binding(0) var<storage,read> ap:array<u32>;\n" ++
  "@group(0) @binding(1) var<storage,read> an:array<u32>;\n" ++
  "@group(0) @binding(2) var<storage,read> bp:array<u32>;\n" ++
  "@group(0) @binding(3) var<storage,read> bn:array<u32>;\n" ++
  "@group(0) @binding(4) var<storage,read_write> dst:array<i32>;\n" ++
  "@group(0) @binding(5) var<uniform> p:Params;\n" ++
  "struct Block { a:vec4i, b:vec4i, c:vec4i, d:vec4i }\n" ++
  "fn dot4(am:u32, asgn:u32, bm:vec4u, bsgn:vec4u)->vec4i {\n" ++
  "    let v=vec4u(am)&bm; let opp=v&(vec4u(asgn)^bsgn);\n" ++
  "    return vec4i(countOneBits(v))-2*vec4i(countOneBits(opp));\n" ++
  "}\n" ++
  "fn partial4(origin:vec2u, lane:u32, stride:u32)->Block {\n" ++
  "    // Clamp *line* before dereferencing. Duplicates only feed nonexistent\n" ++
  "    // edge outputs, which are suppressed at the store. No special bulk buffer.\n" ++
  "    let offs=vec4u(0u,1u,2u,3u);\n" ++
  "    let ra=min(vec4u(origin.y)+offs,vec4u(p.m-1u))*p.words;\n" ++
  "    let cb=min(vec4u(origin.x)+offs*PANEL,vec4u(p.n-1u))*p.words;\n" ++
  "    var s:Block;\n" ++
  "    for(var w=lane;w<p.words;w+=stride){\n" ++
  "        let a=ra+vec4u(w); let b=cb+vec4u(w);\n" ++
  "        let sa=vec4u(an[a.x],an[a.y],an[a.z],an[a.w]);\n" ++
  "        let ma=vec4u(ap[a.x],ap[a.y],ap[a.z],ap[a.w])^sa;\n" ++
  "        let sb=vec4u(bn[b.x],bn[b.y],bn[b.z],bn[b.w]);\n" ++
  "        let mb=vec4u(bp[b.x],bp[b.y],bp[b.z],bp[b.w])^sb;\n" ++
  "        s.a+=dot4(ma.x,sa.x,mb,sb); s.b+=dot4(ma.y,sa.y,mb,sb);\n" ++
  "        s.c+=dot4(ma.z,sa.z,mb,sb); s.d+=dot4(ma.w,sa.w,mb,sb);\n" ++
  "    }\n" ++
  "    return s;\n" ++
  "}\n" ++
  "fn put1(r:u32,c:u32,v:i32){if(r<p.m && c<p.n){dst[r*p.n+c]=v;}}\n" ++
  "fn putrow(r:u32,c:u32,v:vec4i){put1(r,c,v.x);put1(r,c+PANEL,v.y);put1(r,c+2u*PANEL,v.z);put1(r,c+3u*PANEL,v.w);}\n" ++
  "fn putblock(o:vec2u,s:Block){putrow(o.y,o.x,s.a);putrow(o.y+1u,o.x,s.b);putrow(o.y+2u,o.x,s.c);putrow(o.y+3u,o.x,s.d);}\n" ++
  "\n" ++
  "fn run_colmap(g:vec3u,tid:u32){\n" ++
  "    let x=tid&7u;\n" ++
  "    // For P in {1,2,4,8}, the 8 lanes are partitioned into panels of P.\n" ++
  "    // t within the panel owns columns: panel_start+t+j*P, j=0..3.\n" ++
  "    let col=(x&~(PANEL-1u))*4u+(x&(PANEL-1u));\n" ++
  "    let o=vec2u(g.x*32u+col,g.y*32u+(tid>>3u)*4u);\n" ++
  "    putblock(o,partial4(o,0u,1u));\n" ++
  "}\n" ++
  ""

def mask2StripeSource : String :=
  "// Direct K stripes, no cooperative operand staging. A and transposed B retain\n" ++
  "// their original unpadded row strides. Only the optional scratch epilogue uses LDS.\n" ++
  "struct Params { m:u32, n:u32, words:u32 }\n" ++
  "@group(0) @binding(0) var<storage,read> ap:array<u32>;\n" ++
  "@group(0) @binding(1) var<storage,read> an:array<u32>;\n" ++
  "@group(0) @binding(2) var<storage,read> bp:array<u32>;\n" ++
  "@group(0) @binding(3) var<storage,read> bn:array<u32>;\n" ++
  "@group(0) @binding(4) var<storage,read_write> dst:array<i32>;\n" ++
  "@group(0) @binding(5) var<uniform> p:Params;\n" ++
  "struct Block { a:vec4i, b:vec4i, c:vec4i, d:vec4i }\n" ++
  "fn dot4(am:u32, asgn:u32, bm:vec4u, bsgn:vec4u)->vec4i {\n" ++
  "    let v=vec4u(am)&bm; let opp=v&(vec4u(asgn)^bsgn);\n" ++
  "    return vec4i(countOneBits(v))-2*vec4i(countOneBits(opp));\n" ++
  "}\n" ++
  "fn partial4(origin:vec2u, lane:u32, stride:u32)->Block {\n" ++
  "    // Clamp *line* before dereferencing. Duplicates only feed nonexistent\n" ++
  "    // edge outputs, which are suppressed at the store. No special bulk buffer.\n" ++
  "    let offs=vec4u(0u,1u,2u,3u);\n" ++
  "    let ra=min(vec4u(origin.y)+offs,vec4u(p.m-1u))*p.words;\n" ++
  "    let cb=min(vec4u(origin.x)+offs,vec4u(p.n-1u))*p.words;\n" ++
  "    var s:Block;\n" ++
  "    for(var w=lane;w<p.words;w+=stride){\n" ++
  "        let a=ra+vec4u(w); let b=cb+vec4u(w);\n" ++
  "        let sa=vec4u(an[a.x],an[a.y],an[a.z],an[a.w]);\n" ++
  "        let ma=vec4u(ap[a.x],ap[a.y],ap[a.z],ap[a.w])^sa;\n" ++
  "        let sb=vec4u(bn[b.x],bn[b.y],bn[b.z],bn[b.w]);\n" ++
  "        let mb=vec4u(bp[b.x],bp[b.y],bp[b.z],bp[b.w])^sb;\n" ++
  "        s.a+=dot4(ma.x,sa.x,mb,sb); s.b+=dot4(ma.y,sa.y,mb,sb);\n" ++
  "        s.c+=dot4(ma.z,sa.z,mb,sb); s.d+=dot4(ma.w,sa.w,mb,sb);\n" ++
  "    }\n" ++
  "    return s;\n" ++
  "}\n" ++
  "fn put1(r:u32,c:u32,v:i32){if(r<p.m && c<p.n){dst[r*p.n+c]=v;}}\n" ++
  "fn putrow(r:u32,c:u32,v:vec4i){put1(r,c,v.x);put1(r,c+1u,v.y);put1(r,c+2u,v.z);put1(r,c+3u,v.w);}\n" ++
  "fn putblock(o:vec2u,s:Block){putrow(o.y,o.x,s.a);putrow(o.y+1u,o.x,s.b);putrow(o.y+2u,o.x,s.c);putrow(o.y+3u,o.x,s.d);}\n" ++
  "fn macro_origin(g:vec3u,t:u32)->vec2u {return vec2u(g.x*16u+(t&3u)*4u,g.y*8u+(t>>2u)*4u);}\n" ++
  "\n" ++
  "// Serial-K control: same direct operands/arithmetic, all 16 outputs per lane.\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main_stripe_solo(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32){\n" ++
  "    let o=vec2u(g.x*32u+(tid&7u)*4u,g.y*32u+(tid>>3u)*4u);\n" ++
  "    putblock(o,partial4(o,0u,1u));\n" ++
  "}\n" ++
  "\n" ++
  "// One end-of-K transpose and reduction. Plane j has its own 64 u32 slots;\n" ++
  "// permute the 8 lanes by the low 3 bits of j in both producer and consumer.\n" ++
  "var<workgroup> ps:array<i32,1024>;\n" ++
  "fn addr(plane:u32,tid:u32)->u32{return (plane<<6u)+(tid^(plane&7u));}\n" ++
  "fn stage_row(plane:u32,tid:u32,v:vec4i){\n" ++
  "    ps[addr(plane,tid)]=v.x;ps[addr(plane+1u,tid)]=v.y;\n" ++
  "    ps[addr(plane+2u,tid)]=v.z;ps[addr(plane+3u,tid)]=v.w;\n" ++
  "}\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main_stripe_lds8(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32){\n" ++
  "    let lane=tid&7u;let o=macro_origin(g,tid>>3u);\n" ++
  "    let s=partial4(o,lane,8u);\n" ++
  "    stage_row(0u,tid,s.a);stage_row(4u,tid,s.b);stage_row(8u,tid,s.c);stage_row(12u,tid,s.d);\n" ++
  "    workgroupBarrier();\n" ++
  "    var xy=vec2i(0);let base=tid&~7u;\n" ++
  "    for(var k=0u;k<8u;k++){\n" ++
  "        xy+=vec2i(ps[addr(lane,base+k)],ps[addr(lane+8u,base+k)]);\n" ++
  "    }\n" ++
  "    let r=o.y+(lane>>2u);let c=o.x+(lane&3u);\n" ++
  "    put1(r,c,xy.x);put1(r+2u,c,xy.y);\n" ++
  "}\n" ++
  ""

def mask2StripeWaveSource : String :=
  "// Native wgpu SUBGROUP. No assumption that local_invocation_index determines\n" ++
  "// physical subgroup lane. Naga 30 accepts these built-ins without an enable line.\n" ++
  "fn wave_tile(g:vec3u,sg:u32,groups:u32,rank:u32,active_count:u32){\n" ++
  "    for(var t=sg;t<8u;t+=groups){\n" ++
  "        let o=macro_origin(g,t);let s=partial4(o,rank,active_count);\n" ++
  "        let sum=Block(subgroupAdd(s.a),subgroupAdd(s.b),subgroupAdd(s.c),subgroupAdd(s.d));\n" ++
  "        if(rank==0u){putblock(o,sum);}\n" ++
  "    }\n" ++
  "}\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main_stripe_wave(@builtin(workgroup_id) g:vec3u,@builtin(subgroup_id) sg:u32,@builtin(num_subgroups) groups:u32){\n" ++
  "    let lanes=subgroupAdd(1u);let rank=subgroupExclusiveAdd(1u);\n" ++
  "    wave_tile(g,sg,groups,rank,lanes);\n" ++
  "}\n" ++
  "// Three reduce-scatter exchanges. Each active 8-lane cohort reduces 16\n" ++
  "// outputs: keep 8, then 4, then 2 scalars per lane. No global partials.\n" ++
  "fn scatter8(s:Block,lane:u32)->vec2i{\n" ++
  "    let high4=(lane&4u)!=0u;\n" ++
  "    let a=select(s.a,s.b,high4)+subgroupShuffleXor(select(s.b,s.a,high4),4u);\n" ++
  "    let b=select(s.c,s.d,high4)+subgroupShuffleXor(select(s.d,s.c,high4),4u);\n" ++
  "    let high2=(lane&2u)!=0u;\n" ++
  "    let x=select(a.xy,a.zw,high2)+subgroupShuffleXor(select(a.zw,a.xy,high2),2u);\n" ++
  "    let y=select(b.xy,b.zw,high2)+subgroupShuffleXor(select(b.zw,b.xy,high2),2u);\n" ++
  "    let high1=(lane&1u)!=0u;let l=vec2i(x.x,y.x);let h=vec2i(x.y,y.y);\n" ++
  "    return select(l,h,high1)+subgroupShuffleXor(select(h,l,high1),1u);\n" ++
  "}\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main_stripe_shuffle8(@builtin(workgroup_id) g:vec3u,@builtin(subgroup_id) sg:u32,\n" ++
  "    @builtin(num_subgroups) groups:u32,@builtin(subgroup_size) width:u32,@builtin(subgroup_invocation_id) sid:u32){\n" ++
  "    let active_count=subgroupAdd(1u);\n" ++
  "    // If a subgroup is partial, there may be holes in physical shuffle IDs.\n" ++
  "    // Rank/active stride covers every word without ever reading an inactive lane.\n" ++
  "    if(active_count!=width || width<8u || (width&7u)!=0u){\n" ++
  "        let rank=subgroupExclusiveAdd(1u);wave_tile(g,sg,groups,rank,active_count);return;\n" ++
  "    }\n" ++
  "    let lane=sid&7u;let cohort=sid>>3u;let per=width>>3u;\n" ++
  "    // A subgroup owns t congruent to sg mod groups, independently of width.\n" ++
  "    for(var first=sg;first<8u;first+=groups*per){\n" ++
  "        let t=first+cohort*groups;let o=macro_origin(g,min(t,7u));\n" ++
  "        let xy=scatter8(partial4(o,lane,8u),lane);\n" ++
  "        if(t<8u){let r=o.y+(lane>>2u);let c=o.x+(lane&3u);put1(r,c,xy.x);put1(r+2u,c,xy.y);}\n" ++
  "    }\n" ++
  "}\n" ++
  ""

def mask2BurstSource : String :=
  "// Direct 4x4 tile per invocation, like stripe_solo; vec4 components now span K.\n" ++
  "struct Params {m:u32,n:u32,words:u32}\n" ++
  "struct Rails {mask:vec4u,sg:vec4u}\n" ++
  "struct Wide {x:vec4i,y:vec4i,z:vec4i,w:vec4i}\n" ++
  "struct Cols {x:Rails,y:Rails,z:Rails,w:Rails}\n" ++
  "@group(0) @binding(4) var<storage,read_write> dst:array<i32>;\n" ++
  "@group(0) @binding(5) var<uniform> p:Params;\n" ++
  "fn dotk(a:Rails,b:Rails)->vec4i{\n" ++
  "    let v=a.mask&b.mask;return vec4i(countOneBits(v))-2*vec4i(countOneBits(v&(a.sg^b.sg)));\n" ++
  "}\n" ++
  "fn rowk(a:Rails,b:Cols)->Wide{return Wide(dotk(a,b.x),dotk(a,b.y),dotk(a,b.z),dotk(a,b.w));}\n" ++
  "fn plus(a:Wide,b:Wide)->Wide{return Wide(a.x+b.x,a.y+b.y,a.z+b.z,a.w+b.w);}\n" ++
  "fn sumk(v:vec4i)->i32{return (v.x+v.y)+(v.z+v.w);}\n" ++
  "fn fold4(r:Wide)->vec4i{return vec4i(sumk(r.x),sumk(r.y),sumk(r.z),sumk(r.w));}\n" ++
  "fn write4(r:u32,c:u32,x:vec4i){if(r>=p.m){return;} for(var j=0u;j<4u;j++){if(c+j<p.n){dst[r*p.n+c+j]=x[j];}}}\n" ++
  "fn origin(g:vec3u,t:u32)->vec2u{return vec2u(g.x*32u+(t&7u)*4u,g.y*32u+(t>>3u)*4u);}\n" ++
  "fn lines(i:u32,limit:u32)->vec4u{return min(vec4u(i)+vec4u(0u,1u,2u,3u),vec4u(limit-1u));}\n" ++
  "fn cols(c:vec4u,q:u32)->Cols{return Cols(qb(c.x,q),qb(c.y,q),qb(c.z,q),qb(c.w,q));}\n" ++
  "\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main_burst_fold(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) t:u32){\n" ++
  "    let o=origin(g,t);let r=lines(o.y,p.m);let c=lines(o.x,p.n);\n" ++
  "    var a0:vec4i;var a1:vec4i;var a2:vec4i;var a3:vec4i;\n" ++
  "    for(var q=0u;q<(p.words+3u)/4u;q++){\n" ++
  "        let b=cols(c,q);\n" ++
  "        a0+=fold4(rowk(qa(r.x,q),b));a1+=fold4(rowk(qa(r.y,q),b));\n" ++
  "        a2+=fold4(rowk(qa(r.z,q),b));a3+=fold4(rowk(qa(r.w,q),b));\n" ++
  "    }\n" ++
  "    write4(o.y,o.x,a0);write4(o.y+1u,o.x,a1);write4(o.y+2u,o.x,a2);write4(o.y+3u,o.x,a3);\n" ++
  "}\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main_burst_late(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) t:u32){\n" ++
  "    let o=origin(g,t);let r=lines(o.y,p.m);let c=lines(o.x,p.n);\n" ++
  "    var a0:Wide;var a1:Wide;var a2:Wide;var a3:Wide;\n" ++
  "    for(var q=0u;q<(p.words+3u)/4u;q++){\n" ++
  "        let b=cols(c,q);\n" ++
  "        a0=plus(a0,rowk(qa(r.x,q),b));a1=plus(a1,rowk(qa(r.y,q),b));\n" ++
  "        a2=plus(a2,rowk(qa(r.z,q),b));a3=plus(a3,rowk(qa(r.w,q),b));\n" ++
  "    }\n" ++
  "    write4(o.y,o.x,fold4(a0));write4(o.y+1u,o.x,fold4(a1));write4(o.y+2u,o.x,fold4(a2));write4(o.y+3u,o.x,fold4(a3));\n" ++
  "}\n" ++
  ""

def mask2BurstScalarSource : String :=
  "// Odd row strides have no implicit pad. Gather only existing words; zero fill the rest.\n" ++
  "@group(0) @binding(0) var<storage,read> ap:array<u32>;\n" ++
  "@group(0) @binding(1) var<storage,read> an:array<u32>;\n" ++
  "@group(0) @binding(2) var<storage,read> bp:array<u32>;\n" ++
  "@group(0) @binding(3) var<storage,read> bn:array<u32>;\n" ++
  "fn qa(line:u32,q:u32)->Rails{\n" ++
  "    var pos=vec4u(0u);var sg=vec4u(0u);let w=q*4u;let base=line*p.words;\n" ++
  "    for(var j=0u;j<4u;j++){if(w+j<p.words){pos[j]=ap[base+w+j];sg[j]=an[base+w+j];}}\n" ++
  "    return Rails(pos^sg,sg);\n" ++
  "}\n" ++
  "fn qb(line:u32,q:u32)->Rails{\n" ++
  "    var pos=vec4u(0u);var sg=vec4u(0u);let w=q*4u;let base=line*p.words;\n" ++
  "    for(var j=0u;j<4u;j++){if(w+j<p.words){pos[j]=bp[base+w+j];sg[j]=bn[base+w+j];}}\n" ++
  "    return Rails(pos^sg,sg);\n" ++
  "}\n" ++
  ""

def mask2BurstVecSource : String :=
  "// Same four underlying storage buffers, viewed as groups of four packed words.\n" ++
  "// Host dispatches this module only if words % 4 == 0 (row bases aligned).\n" ++
  "@group(0) @binding(0) var<storage,read> ap:array<vec4u>;\n" ++
  "@group(0) @binding(1) var<storage,read> an:array<vec4u>;\n" ++
  "@group(0) @binding(2) var<storage,read> bp:array<vec4u>;\n" ++
  "@group(0) @binding(3) var<storage,read> bn:array<vec4u>;\n" ++
  "fn qa(line:u32,q:u32)->Rails{let i=line*(p.words>>2u)+q;let sg=an[i];return Rails(ap[i]^sg,sg);}\n" ++
  "fn qb(line:u32,q:u32)->Rails{let i=line*(p.words>>2u)+q;let sg=bn[i];return Rails(bp[i]^sg,sg);}\n" ++
  ""

def mask2ReuseHeadSource : String :=
  "// Direct u32 rails: identical dot4 and guarded scalar stores to Solo4.\n" ++
  "struct Params { m:u32, n:u32, words:u32 }\n" ++
  "@group(0) @binding(0) var<storage,read> ap:array<u32>;\n" ++
  "@group(0) @binding(1) var<storage,read> an:array<u32>;\n" ++
  "@group(0) @binding(2) var<storage,read> bp:array<u32>;\n" ++
  "@group(0) @binding(3) var<storage,read> bn:array<u32>;\n" ++
  "@group(0) @binding(4) var<storage,read_write> dst:array<i32>;\n" ++
  "@group(0) @binding(5) var<uniform> p:Params;\n" ++
  "fn dot4(am:u32, asgn:u32, bm:vec4u, bsgn:vec4u)->vec4i {\n" ++
  "    let v=vec4u(am)&bm; let opp=v&(vec4u(asgn)^bsgn);\n" ++
  "    return vec4i(countOneBits(v))-2*vec4i(countOneBits(opp));\n" ++
  "}\n" ++
  "fn put1(r:u32,c:u32,v:i32){if(r<p.m && c<p.n){dst[r*p.n+c]=v;}}\n" ++
  "fn putrow(r:u32,c:u32,v:vec4i){put1(r,c,v.x);put1(r,c+1u,v.y);put1(r,c+2u,v.z);put1(r,c+3u,v.w);}\n" ++
  ""

end TritFormal.WGSL
