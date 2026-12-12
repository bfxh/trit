// Native wgpu SUBGROUP. No assumption that local_invocation_index determines
// physical subgroup lane. Naga 30 accepts these built-ins without an enable line.
fn wave_tile(g:vec3u,sg:u32,groups:u32,rank:u32,active_count:u32){
    for(var t=sg;t<8u;t+=groups){
        let o=macro_origin(g,t);let s=partial4(o,rank,active_count);
        let sum=Block(subgroupAdd(s.a),subgroupAdd(s.b),subgroupAdd(s.c),subgroupAdd(s.d));
        if(rank==0u){putblock(o,sum);}
    }
}
@compute @workgroup_size(64)
fn main_stripe_wave(@builtin(workgroup_id) g:vec3u,@builtin(subgroup_id) sg:u32,@builtin(num_subgroups) groups:u32){
    let lanes=subgroupAdd(1u);let rank=subgroupExclusiveAdd(1u);
    wave_tile(g,sg,groups,rank,lanes);
}
// Three reduce-scatter exchanges. Each active 8-lane cohort reduces 16
// outputs: keep 8, then 4, then 2 scalars per lane. No global partials.
fn scatter8(s:Block,lane:u32)->vec2i{
    let high4=(lane&4u)!=0u;
    let a=select(s.a,s.b,high4)+subgroupShuffleXor(select(s.b,s.a,high4),4u);
    let b=select(s.c,s.d,high4)+subgroupShuffleXor(select(s.d,s.c,high4),4u);
    let high2=(lane&2u)!=0u;
    let x=select(a.xy,a.zw,high2)+subgroupShuffleXor(select(a.zw,a.xy,high2),2u);
    let y=select(b.xy,b.zw,high2)+subgroupShuffleXor(select(b.zw,b.xy,high2),2u);
    let high1=(lane&1u)!=0u;let l=vec2i(x.x,y.x);let h=vec2i(x.y,y.y);
    return select(l,h,high1)+subgroupShuffleXor(select(h,l,high1),1u);
}
@compute @workgroup_size(64)
fn main_stripe_shuffle8(@builtin(workgroup_id) g:vec3u,@builtin(subgroup_id) sg:u32,
    @builtin(num_subgroups) groups:u32,@builtin(subgroup_size) width:u32,@builtin(subgroup_invocation_id) sid:u32){
    let active_count=subgroupAdd(1u);
    // If a subgroup is partial, there may be holes in physical shuffle IDs.
    // Rank/active stride covers every word without ever reading an inactive lane.
    if(active_count!=width || width<8u || (width&7u)!=0u){
        let rank=subgroupExclusiveAdd(1u);wave_tile(g,sg,groups,rank,active_count);return;
    }
    let lane=sid&7u;let cohort=sid>>3u;let per=width>>3u;
    // A subgroup owns t congruent to sg mod groups, independently of width.
    for(var first=sg;first<8u;first+=groups*per){
        let t=first+cohort*groups;let o=macro_origin(g,min(t,7u));
        let xy=scatter8(partial4(o,lane,8u),lane);
        if(t<8u){let r=o.y+(lane>>2u);let c=o.x+(lane&3u);put1(r,c,xy.x);put1(r+2u,c,xy.y);}
    }
}
