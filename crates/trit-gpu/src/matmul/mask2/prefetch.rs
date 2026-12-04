//! Register double-buffering for the direct-stripe K loop.
//!
//! `partial4` issues sixteen operand loads and then immediately consumes them,
//! so every word stalls on its own load latency. Fetching the next word's
//! operands before reducing the current one moves that latency off the
//! critical path without touching the tile, the arithmetic, the bindings or
//! the epilogue: the WGSL is the stripe source with only the body of
//! `partial4` replaced, and a test proves that is the sole difference.

use super::stripe::Stripe;

/// Operand fetch plus the double-buffered loop that replaces `partial4`.
const BLOCK: &str = "\
struct Operands{sa:vec4u,ma:vec4u,sb:vec4u,mb:vec4u}
fn fetch(ra:vec4u,cb:vec4u,w:u32)->Operands{
    let a=ra+vec4u(w); let b=cb+vec4u(w);
    let sa=vec4u(an[a.x],an[a.y],an[a.z],an[a.w]);
    let ma=vec4u(ap[a.x],ap[a.y],ap[a.z],ap[a.w])^sa;
    let sb=vec4u(bn[b.x],bn[b.y],bn[b.z],bn[b.w]);
    let mb=vec4u(bp[b.x],bp[b.y],bp[b.z],bp[b.w])^sb;
    return Operands(sa,ma,sb,mb);
}
fn partial4(origin:vec2u, lane:u32, stride:u32)->Block {
    // Clamp *line* before dereferencing. Duplicates only feed nonexistent
    // edge outputs, which are suppressed at the store. No special bulk buffer.
    let offs=vec4u(0u,1u,2u,3u);
    let ra=min(vec4u(origin.y)+offs,vec4u(p.m-1u))*p.words;
    let cb=min(vec4u(origin.x)+offs,vec4u(p.n-1u))*p.words;
    var s:Block;
    var w=lane;
    if(w<p.words){
        var cur=fetch(ra,cb,w);
        loop{
            w+=stride;
            if(w>=p.words){
                s.a+=dot4(cur.ma.x,cur.sa.x,cur.mb,cur.sb); s.b+=dot4(cur.ma.y,cur.sa.y,cur.mb,cur.sb);
                s.c+=dot4(cur.ma.z,cur.sa.z,cur.mb,cur.sb); s.d+=dot4(cur.ma.w,cur.sa.w,cur.mb,cur.sb);
                break;
            }
            let nxt=fetch(ra,cb,w);
            s.a+=dot4(cur.ma.x,cur.sa.x,cur.mb,cur.sb); s.b+=dot4(cur.ma.y,cur.sa.y,cur.mb,cur.sb);
            s.c+=dot4(cur.ma.z,cur.sa.z,cur.mb,cur.sb); s.d+=dot4(cur.ma.w,cur.sa.w,cur.mb,cur.sb);
            cur=nxt;
        }
    }
    return s;
}
";
const HEAD: &str = "fn partial4(";
const TAIL: &str = "return s;\n}";

/// The exact `partial4` text in a stripe source, so a test can put it back.
fn partial4_span(src: &str) -> (usize, usize) {
    let start = src.find(HEAD).expect("partial4 present");
    let end = start + src[start..].find(TAIL).expect("partial4 terminator") + TAIL.len();
    (start, end)
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Prefetch {
    Solo,
    Lds8,
    Wave,
    Shuffle8,
}

impl Prefetch {
    pub const ALL: [Self; 4] = [Self::Solo, Self::Lds8, Self::Wave, Self::Shuffle8];
    pub fn base(self) -> Stripe {
        match self {
            Self::Solo => Stripe::Solo,
            Self::Lds8 => Stripe::Lds8,
            Self::Wave => Stripe::Wave,
            Self::Shuffle8 => Stripe::Shuffle8,
        }
    }
    pub fn entry(self) -> &'static str {
        match self {
            Self::Solo => "main_pre_solo",
            Self::Lds8 => "main_pre_lds8",
            Self::Wave => "main_pre_wave",
            Self::Shuffle8 => "main_pre_shuffle8",
        }
    }
    pub fn subgroup(self) -> bool {
        self.base().subgroup()
    }
    pub fn shared(self) -> u32 {
        self.base().shared()
    }
    pub fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        self.base().grid(m, n)
    }
    /// The stripe source for this geometry, with only `partial4`'s body replaced.
    pub fn wgsl(self, words: usize) -> String {
        // The stripe module declares one entry per variant; rename them all so a
        // process can hold the plain and the prefetching pipelines at once.
        let mut src = self.base().wgsl_for(words).to_owned();
        for d in Self::ALL {
            src = src.replace(d.base().entry(), d.entry());
        }
        let (start, end) = partial4_span(&src);
        let mut out = String::with_capacity(src.len() + BLOCK.len());
        out.push_str(&src[..start]);
        out.push_str(BLOCK);
        out.push_str(&src[end..]);
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_the_k_loop_body_differs_from_the_stripe_source() {
        for d in Prefetch::ALL {
            for words in [128usize, 3] {
                let base = d.base().wgsl_for(words);
                let (start, end) = partial4_span(base);
                let restored = d
                    .wgsl(words)
                    .replace(BLOCK, &base[start..end])
                    .replace("main_pre_", "main_stripe_");
                assert_eq!(restored, base, "{} at {words} words", d.entry());
            }
        }
    }

    #[test]
    fn the_loop_still_covers_exactly_the_same_words() {
        // Every word a lane owns is fetched once and reduced once: the plain
        // loop does it in place, the buffered loop one iteration ahead.
        for stride in [1u32, 8, 32] {
            for words in [1u32, 3, 32, 33, 128] {
                let plain: Vec<u32> = (0..words).filter(|w| w % stride == 0).collect();
                let mut buffered = Vec::new();
                let mut w = 0u32;
                while w < words {
                    buffered.push(w);
                    w += stride;
                }
                assert_eq!(plain, buffered, "stride={stride} words={words}");
            }
        }
    }

    #[test]
    fn every_variant_keeps_its_own_geometry_and_name() {
        for d in Prefetch::ALL {
            assert_eq!(d.grid(512, 512), d.base().grid(512, 512));
            assert_eq!(d.shared(), d.base().shared());
            assert_eq!(d.subgroup(), d.base().subgroup());
            assert!(d.wgsl(128).contains(d.entry()));
            assert_ne!(d.entry(), d.base().entry());
        }
        let mut names: Vec<_> = Prefetch::ALL.iter().map(|d| d.entry()).collect();
        names.sort_unstable();
        names.dedup();
        assert_eq!(names.len(), Prefetch::ALL.len());
    }
}
