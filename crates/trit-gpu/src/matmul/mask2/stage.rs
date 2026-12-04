//! Workgroup-memory operand staging for the direct-stripe K loop.
//!
//! The stripe sources load sixteen operand words from global memory per K word
//! and consume them immediately. A 16x8 CTA owns eight A rows and sixteen B
//! columns — 48 distinct words — but its 64 lanes issue 64 x 16 = 1024 loads
//! against them, a 21x redundancy that L1 cannot hold once several CTAs share
//! an SM. Staging one CH-word chunk of those rows into workgroup memory first
//! turns the redundant global traffic into LDS traffic, and hoists the
//! `ap ^ an` / `bp ^ bn` plane XORs out of the K loop.
//!
//! The tile, the arithmetic, the bindings and the epilogue are untouched: the
//! helper text below is byte-identical to the stripe sources (a test asserts
//! it) and only the operand fetch moves from the four storage buffers to
//! workgroup memory.

use super::stripe::Stripe;

/// Words staged per chunk for the default variants, and the padded row stride.
/// `LS = CH + 1` so that row r word w lands in bank `(r + w) % 32`: with
/// `LS = CH` every row's word w would hit the same bank and the four rows of a
/// tile would serialise.
const CH: u32 = 32;
const LS: u32 = CH + 1;

const BINDINGS: &str = "\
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
";
const EPILOGUE: &str = "\
fn put1(r:u32,c:u32,v:i32){if(r<p.m && c<p.n){dst[r*p.n+c]=v;}}
fn putrow(r:u32,c:u32,v:vec4i){put1(r,c,v.x);put1(r,c+1u,v.y);put1(r,c+2u,v.z);put1(r,c+3u,v.w);}
fn putblock(o:vec2u,s:Block){putrow(o.y,o.x,s.a);putrow(o.y+1u,o.x,s.b);putrow(o.y+2u,o.x,s.c);putrow(o.y+3u,o.x,s.d);}
fn macro_origin(g:vec3u,t:u32)->vec2u {return vec2u(g.x*16u+(t&3u)*4u,g.y*8u+(t>>2u)*4u);}
";
const LDS8_EPILOGUE: &str = "\
var<workgroup> ps:array<i32,1024>;
fn addr(plane:u32,tid:u32)->u32{return (plane<<6u)+(tid^(plane&7u));}
fn stage_row(plane:u32,tid:u32,v:vec4i){
    ps[addr(plane,tid)]=v.x;ps[addr(plane+1u,tid)]=v.y;
    ps[addr(plane+2u,tid)]=v.z;ps[addr(plane+3u,tid)]=v.w;
}
";
const SCATTER8: &str = "\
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
";

/// Cooperative chunk load, plus the K loop that reads only workgroup memory.
/// Both barriers sit in uniform control flow: the loop bound is `p.words` and
/// the per-lane work is data, never a branch around a barrier.
const STAGE_FNS: &str = "\
fn stage(c0:u32,valid:u32,g:vec3u,tid:u32){
    let rows=AR+BC;
    var i=tid;
    loop{
        if(i>=rows*CH){break;}
        let r=i/CH;let w=i-CH*r;
        if(w<valid){
            let gi=c0+w;
            if(r<AR){
                let k=min(g.y*AR+r,p.m-1u)*p.words+gi;
                let s=an[k];
                sas[r*LS+w]=s;sam[r*LS+w]=ap[k]^s;
            }else{
                let c=r-AR;
                let k=min(g.x*BC+c,p.n-1u)*p.words+gi;
                let s=bn[k];
                sbs[c*LS+w]=s;sbm[c*LS+w]=bp[k]^s;
            }
        }
        i+=64u;
    }
}
fn chunk4(ra0:u32,cb0:u32,lane:u32,stride:u32,valid:u32)->Block{
    var s:Block;
    var w=lane;
    loop{
        if(w>=valid){break;}
        let a0=ra0*LS+w;let a1=a0+LS;let a2=a1+LS;let a3=a2+LS;
        let b0=cb0*LS+w;let b1=b0+LS;let b2=b1+LS;let b3=b2+LS;
        let am=vec4u(sam[a0],sam[a1],sam[a2],sam[a3]);
        let asg=vec4u(sas[a0],sas[a1],sas[a2],sas[a3]);
        let bm=vec4u(sbm[b0],sbm[b1],sbm[b2],sbm[b3]);
        let bsg=vec4u(sbs[b0],sbs[b1],sbs[b2],sbs[b3]);
        s.a+=dot4(am.x,asg.x,bm,bsg);s.b+=dot4(am.y,asg.y,bm,bsg);
        s.c+=dot4(am.z,asg.z,bm,bsg);s.d+=dot4(am.w,asg.w,bm,bsg);
        w+=stride;
    }
    return s;
}
";

/// One chunked K sweep. `ra0`/`cb0` are the tile's row and column offsets
/// inside the CTA's staged block, so the clamp stays where the stripe source
/// put it: at stage time, on the *line*, never on a word.
const SWEEP: &str = "\
    var s:Block;
    for(var c0=0u;c0<p.words;c0+=CH){
        let valid=min(CH,p.words-c0);
        stage(c0,valid,g,tid);
        workgroupBarrier();
        let c=chunk4(o.y-g.y*AR,o.x-g.x*BC,lane,stride,valid);
        s.a+=c.a;s.b+=c.b;s.c+=c.c;s.d+=c.d;
        workgroupBarrier();
    }
";

const ENTRY_SOLO: &str = "\
@compute @workgroup_size(64)
fn main_stg_solo(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32){
    let o=vec2u(g.x*32u+(tid&7u)*4u,g.y*32u+(tid>>3u)*4u);
    let lane=0u;let stride=1u;
";
const ENTRY_LDS8: &str = "\
@compute @workgroup_size(64)
fn main_stg_lds8(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32){
    let lane=tid&7u;let o=macro_origin(g,tid>>3u);let stride=8u;
";
const SHUFFLE8_ENTRY: &str = "main_stg_shuffle8";
const ENTRY_SHUFFLE8: &str = "\
@compute @workgroup_size(64)
fn main_stg_shuffle8(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32,
    @builtin(subgroup_id) sg:u32,@builtin(num_subgroups) groups:u32,
    @builtin(subgroup_size) width:u32,@builtin(subgroup_invocation_id) sid:u32){
    // Cohort split when the subgroup is whole and 8-wide, serial K otherwise.
    // The choice is data, not control flow: both paths run the same barriers.
    let ok=subgroupAdd(1u)==width && width>=8u && (width&7u)==0u;
    var lane=0u;var stride=1u;var t=tid>>3u;
    if(ok){lane=sid&7u;stride=8u;t=sg+(sid>>3u)*groups;}
    let o=macro_origin(g,min(t,7u));
";
const TAIL_SOLO: &str = "\
    putblock(o,s);
}
";
const TAIL_LDS8: &str = "\
    stage_row(0u,tid,s.a);stage_row(4u,tid,s.b);stage_row(8u,tid,s.c);stage_row(12u,tid,s.d);
    workgroupBarrier();
    var xy=vec2i(0);let base=tid&~7u;
    for(var k=0u;k<8u;k++){
        xy+=vec2i(ps[addr(lane,base+k)],ps[addr(lane+8u,base+k)]);
    }
    let r=o.y+(lane>>2u);let c=o.x+(lane&3u);
    put1(r,c,xy.x);put1(r+2u,c,xy.y);
}
";
const TAIL_SHUFFLE8: &str = "\
    if(ok){
        let xy=scatter8(s,lane);
        if(t<8u){let r=o.y+(lane>>2u);let c=o.x+(lane&3u);put1(r,c,xy.x);put1(r+2u,c,xy.y);}
    }else{
        putblock(o,s);
    }
}
";

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Stage {
    Solo,
    Lds8,
    Shuffle8,
    /// One chunk covering all 128 words of a 512x4096x512 K axis: two barriers
    /// for the whole sweep instead of eight. Costs 24768 shared bytes.
    Shuffle8Wide,
}

impl Stage {
    pub const ALL: [Self; 4] = [Self::Solo, Self::Lds8, Self::Shuffle8, Self::Shuffle8Wide];
    pub fn base(self) -> Stripe {
        match self {
            Self::Solo => Stripe::Solo,
            Self::Lds8 => Stripe::Lds8,
            Self::Shuffle8 | Self::Shuffle8Wide => Stripe::Shuffle8,
        }
    }
    pub fn entry(self) -> &'static str {
        match self {
            Self::Solo => "main_stg_solo",
            Self::Lds8 => "main_stg_lds8",
            Self::Shuffle8 => "main_stg_shuffle8",
            Self::Shuffle8Wide => "main_stg_shuffle8_wide",
        }
    }
    pub fn subgroup(self) -> bool {
        self.base().subgroup()
    }
    /// The A rows and B columns one CTA owns, i.e. its macro tile.
    pub fn span(self) -> (u32, u32) {
        if self == Self::Solo {
            (32, 32)
        } else {
            (8, 16)
        }
    }
    /// Chunk height and its padded stride.
    pub fn chunk(self) -> (u32, u32) {
        if self == Self::Shuffle8Wide {
            (128, 129)
        } else {
            (CH, LS)
        }
    }
    pub fn shared(self) -> u32 {
        let (ar, bc) = self.span();
        let (_, ls) = self.chunk();
        8 * (ar + bc) * ls + self.base().shared()
    }
    pub fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        self.base().grid(m, n)
    }
    pub fn wgsl(self) -> String {
        let (ar, bc) = self.span();
        let (ch, ls) = self.chunk();
        let (head, tail) = match self {
            Self::Solo => (ENTRY_SOLO, TAIL_SOLO),
            Self::Lds8 => (ENTRY_LDS8, TAIL_LDS8),
            Self::Shuffle8 | Self::Shuffle8Wide => (ENTRY_SHUFFLE8, TAIL_SHUFFLE8),
        };
        let mut src = String::with_capacity(4096);
        src.push_str(BINDINGS);
        src.push_str(EPILOGUE);
        src.push_str(&format!(
            "const CH:u32={ch}u;\nconst LS:u32={ls}u;\nconst AR:u32={ar}u;\nconst BC:u32={bc}u;\n\
var<workgroup> sam:array<u32,{}>;\nvar<workgroup> sas:array<u32,{}>;\n\
var<workgroup> sbm:array<u32,{}>;\nvar<workgroup> sbs:array<u32,{}>;\n",
            ar * ls,
            ar * ls,
            bc * ls,
            bc * ls
        ));
        src.push_str(STAGE_FNS);
        if self == Self::Lds8 {
            src.push_str(LDS8_EPILOGUE);
        }
        if self.subgroup() {
            src.push_str(SCATTER8);
        }
        // Shuffle8Wide shares Shuffle8's body, so the entry point is renamed
        // here rather than duplicated in the source.
        src.push_str(&head.replace(SHUFFLE8_ENTRY, self.entry()));
        src.push_str(SWEEP);
        src.push_str(tail);
        src
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn helpers_are_byte_identical_to_the_stripe_sources() {
        let core = include_str!("stripe_core.wgsl");
        let wave = include_str!("stripe_wave.wgsl");
        for (name, text, src) in [
            ("bindings", BINDINGS, core),
            ("epilogue", EPILOGUE, core),
            ("lds8 epilogue", LDS8_EPILOGUE, core),
            ("scatter8", SCATTER8, wave),
        ] {
            assert!(src.contains(text), "{name} drifted from the stripe source");
        }
    }

    #[test]
    fn every_word_is_reduced_exactly_once() {
        // A chunked lane sweep must visit the same word multiset as the plain
        // `for(w=lane;w<words;w+=stride)` loop: no gap, no double count.
        for ch in [CH, 128] {
            for stride in [1u32, 8] {
                for words in [1u32, 3, 7, 8, 31, 32, 33, 64, 127, 128, 129, 130] {
                    let mut got = Vec::new();
                    for lane in 0..stride {
                        let mut c0 = 0;
                        while c0 < words {
                            let valid = ch.min(words - c0);
                            let mut w = lane;
                            while w < valid {
                                got.push(c0 + w);
                                w += stride;
                            }
                            c0 += ch;
                        }
                    }
                    got.sort_unstable();
                    let want: Vec<u32> = (0..words).collect();
                    assert_eq!(got, want, "ch={ch} stride={stride} words={words}");
                }
            }
        }
    }

    #[test]
    fn staging_covers_every_row_and_column_the_tile_reads() {
        // Solo tiles start at (tid&7)*4 and (tid>>3)*4 inside a 32x32 macro
        // tile; macro_origin steps 16 columns by 4 and 8 rows by 4.
        for (d, rows, cols) in [
            (Stage::Solo, 8u32, 8u32),
            (Stage::Lds8, 2, 4),
            (Stage::Shuffle8, 2, 4),
            (Stage::Shuffle8Wide, 2, 4),
        ] {
            let (ar, bc) = d.span();
            let (ch, ls) = d.chunk();
            assert!((rows - 1) * 4 + 3 < ar, "{} rows", d.entry());
            assert!((cols - 1) * 4 + 3 < bc, "{} cols", d.entry());
            assert_eq!(ls, ch + 1, "{} stride", d.entry());
            assert_eq!(d.shared(), 8 * (ar + bc) * ls + d.base().shared());
        }
    }

    #[test]
    fn every_variant_keeps_its_own_geometry_and_name() {
        for d in Stage::ALL {
            assert_eq!(d.grid(512, 512), d.base().grid(512, 512));
            assert_eq!(d.subgroup(), d.base().subgroup());
            assert!(d.shared() >= d.base().shared());
            let src = d.wgsl();
            assert!(src.contains(d.entry()), "{}", d.entry());
            for b in Stage::ALL {
                assert!(
                    !src.contains(b.base().entry()),
                    "{} leaks {}",
                    d.entry(),
                    b.base().entry()
                );
            }
        }
        let mut names: Vec<_> = Stage::ALL.iter().map(|d| d.entry()).collect();
        names.sort_unstable();
        names.dedup();
        assert_eq!(names.len(), Stage::ALL.len());
    }
}
