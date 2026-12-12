// Direct 4x4 tile per invocation, like stripe_solo; vec4 components now span K.
struct Params {m:u32,n:u32,words:u32}
struct Rails {mask:vec4u,sg:vec4u}
struct Wide {x:vec4i,y:vec4i,z:vec4i,w:vec4i}
struct Cols {x:Rails,y:Rails,z:Rails,w:Rails}
@group(0) @binding(4) var<storage,read_write> dst:array<i32>;
@group(0) @binding(5) var<uniform> p:Params;
fn dotk(a:Rails,b:Rails)->vec4i{
    let v=a.mask&b.mask;return vec4i(countOneBits(v))-2*vec4i(countOneBits(v&(a.sg^b.sg)));
}
fn rowk(a:Rails,b:Cols)->Wide{return Wide(dotk(a,b.x),dotk(a,b.y),dotk(a,b.z),dotk(a,b.w));}
fn plus(a:Wide,b:Wide)->Wide{return Wide(a.x+b.x,a.y+b.y,a.z+b.z,a.w+b.w);}
fn sumk(v:vec4i)->i32{return (v.x+v.y)+(v.z+v.w);}
fn fold4(r:Wide)->vec4i{return vec4i(sumk(r.x),sumk(r.y),sumk(r.z),sumk(r.w));}
fn write4(r:u32,c:u32,x:vec4i){if(r>=p.m){return;} for(var j=0u;j<4u;j++){if(c+j<p.n){dst[r*p.n+c+j]=x[j];}}}
fn origin(g:vec3u,t:u32)->vec2u{return vec2u(g.x*32u+(t&7u)*4u,g.y*32u+(t>>3u)*4u);}
fn lines(i:u32,limit:u32)->vec4u{return min(vec4u(i)+vec4u(0u,1u,2u,3u),vec4u(limit-1u));}
fn cols(c:vec4u,q:u32)->Cols{return Cols(qb(c.x,q),qb(c.y,q),qb(c.z,q),qb(c.w,q));}

@compute @workgroup_size(64)
fn main_burst_fold(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) t:u32){
    let o=origin(g,t);let r=lines(o.y,p.m);let c=lines(o.x,p.n);
    var a0:vec4i;var a1:vec4i;var a2:vec4i;var a3:vec4i;
    for(var q=0u;q<(p.words+3u)/4u;q++){
        let b=cols(c,q);
        a0+=fold4(rowk(qa(r.x,q),b));a1+=fold4(rowk(qa(r.y,q),b));
        a2+=fold4(rowk(qa(r.z,q),b));a3+=fold4(rowk(qa(r.w,q),b));
    }
    write4(o.y,o.x,a0);write4(o.y+1u,o.x,a1);write4(o.y+2u,o.x,a2);write4(o.y+3u,o.x,a3);
}
@compute @workgroup_size(64)
fn main_burst_late(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) t:u32){
    let o=origin(g,t);let r=lines(o.y,p.m);let c=lines(o.x,p.n);
    var a0:Wide;var a1:Wide;var a2:Wide;var a3:Wide;
    for(var q=0u;q<(p.words+3u)/4u;q++){
        let b=cols(c,q);
        a0=plus(a0,rowk(qa(r.x,q),b));a1=plus(a1,rowk(qa(r.y,q),b));
        a2=plus(a2,rowk(qa(r.z,q),b));a3=plus(a3,rowk(qa(r.w,q),b));
    }
    write4(o.y,o.x,fold4(a0));write4(o.y+1u,o.x,fold4(a1));write4(o.y+2u,o.x,fold4(a2));write4(o.y+3u,o.x,fold4(a3));
}
