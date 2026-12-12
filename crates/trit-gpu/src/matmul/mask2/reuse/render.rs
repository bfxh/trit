//! Shared WGSL text for the direct register tiles.
//!
//! A split variant keeps the dot-product body byte-for-byte and only wraps the
//! K-word loop in a contiguous `begin..end` range plus an atomic epilogue, so a
//! 2/4-way split cannot silently change the arithmetic or the store pattern.

use std::fmt::Write;
use std::sync::OnceLock;

use super::Micro;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Split {
    S2,
    S4,
}

impl Split {
    pub const ALL: [Self; 2] = [Self::S2, Self::S4];

    pub fn factor(self) -> u32 {
        match self {
            Self::S2 => 2,
            Self::S4 => 4,
        }
    }

    pub fn entry(self, micro: Micro) -> &'static str {
        match (self, micro) {
            (Self::S2, Micro::R4C4) => "main_reuse_r4c4_s2",
            (Self::S2, Micro::R8C4) => "main_reuse_r8c4_s2",
            (Self::S2, Micro::R4C8) => "main_reuse_r4c8_s2",
            (Self::S2, Micro::R8C8) => "main_reuse_r8c8_s2",
            (Self::S4, Micro::R4C4) => "main_reuse_r4c4_s4",
            (Self::S4, Micro::R8C4) => "main_reuse_r8c4_s4",
            (Self::S4, Micro::R4C8) => "main_reuse_r4c8_s4",
            (Self::S4, Micro::R8C8) => "main_reuse_r8c8_s4",
            _ => unreachable!("split variants are named for all four micro tiles"),
        }
    }

    pub fn wgsl(self, micro: Micro) -> &'static str {
        static SOURCES: OnceLock<[String; 8]> = OnceLock::new();
        let all = SOURCES
            .get_or_init(|| std::array::from_fn(|i| Self::ALL[i % 2].render(Micro::ALL[i / 2])));
        &all[self.slot(micro)]
    }

    fn slot(self, micro: Micro) -> usize {
        let pos = Micro::ALL
            .iter()
            .position(|&m| m == micro)
            .expect("split is defined only for a listed micro tile");
        2 * pos + usize::from(self == Self::S4)
    }

    fn render(self, micro: Micro) -> String {
        kernel(micro, self.entry(micro), Some(self.factor()))
    }
}

pub(super) fn kernel(micro: Micro, entry: &str, split: Option<u32>) -> String {
    let (r, c) = micro.dims();
    let mut s = String::from(include_str!("../reuse_head.wgsl"));
    if split.is_some() {
        s.push_str(concat!(
            "@group(0) @binding(6) var<storage,read_write> dst_sum:array<atomic<i32>>;\n",
            "fn add1(r:u32,c:u32,v:i32){if(r<p.m && c<p.n){atomicAdd(&dst_sum[r*p.n+c],v);}}\n",
            "fn addrow(r:u32,c:u32,v:vec4i){add1(r,c,v.x);add1(r,c+1u,v.y);add1(r,c+2u,v.z);add1(r,c+3u,v.w);}\n",
        ));
    }
    writeln!(s,"@compute @workgroup_size(64) fn {entry}(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32) {{").unwrap();
    writeln!(
        s,
        "let r=g.y*{}u+(tid>>3u)*{r}u; let c=g.x*{}u+(tid&7u)*{c}u;",
        8 * r,
        8 * c
    )
    .unwrap();
    for (axis, limit, blocks) in [("r", "m", r / 4), ("c", "n", c / 4)] {
        for q in 0..blocks {
            let k = 4 * q;
            writeln!(s,"let {axis}base{q}=min(vec4u({axis})+vec4u({k}u,{}u,{}u,{}u),vec4u(p.{limit}-1u))*p.words;",k+1,k+2,k+3).unwrap();
        }
    }
    for i in 0..r {
        for j in 0..c / 4 {
            writeln!(s, "var acc{i}_{j}:vec4i;").unwrap();
        }
    }
    match split {
        Some(k) => {
            writeln!(s,"let span=(p.words+{}u)/{k}u; let begin=g.z*span; let end=min(begin+span,p.words); if(begin>=p.words){{return;}}", k - 1).unwrap();
            s.push_str("for(var w=begin;w<end;w+=1u){\n");
        }
        None => s.push_str("for(var w=0u;w<p.words;w+=1u){\n"),
    }
    for (rail, axis, blocks) in [("a", "r", r / 4), ("b", "c", c / 4)] {
        for q in 0..blocks {
            let idx = format!("{axis}idx{q}");
            writeln!(s, "let {idx}={axis}base{q}+vec4u(w);").unwrap();
            for (pre, plane, extra) in [
                ("s", "n", String::new()),
                ("m", "p", format!("^s{rail}{q}")),
            ] {
                let buf = format!("{rail}{plane}");
                writeln!(s,"let {pre}{rail}{q}=vec4u({buf}[{idx}.x],{buf}[{idx}.y],{buf}[{idx}.z],{buf}[{idx}.w]){extra};").unwrap();
            }
        }
    }
    for i in 0..r {
        let a = i / 4;
        let comp = ["x", "y", "z", "w"][i % 4];
        for j in 0..c / 4 {
            writeln!(
                s,
                "acc{i}_{j}+=dot4(ma{a}.{comp},sa{a}.{comp},mb{j},sb{j});"
            )
            .unwrap();
        }
    }
    s.push_str("}\n");
    for i in 0..r {
        for j in 0..c / 4 {
            match split {
                Some(_) => writeln!(s, "addrow(r+{i}u,c+{}u,acc{i}_{j});", 4 * j).unwrap(),
                None => writeln!(s, "putrow(r+{i}u,c+{}u,acc{i}_{j});", 4 * j).unwrap(),
            }
        }
    }
    s.push_str("}\n");
    s
}

/// The shader spans are contiguous integer ranges; mirror them in host code so
/// an off-by-one cannot hide behind a GPU-only check.
#[cfg(test)]
pub fn span(begin_words: u32, words: u32, split: u32) -> (u32, u32) {
    let span = words.div_ceil(split);
    let begin = begin_words * span;
    (begin, (begin + span).min(words))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn splits_partition_every_word_without_overlap() {
        for words in 1..=130 {
            for split in [2, 4] {
                let mut covered = 0;
                for g in 0..split {
                    let (begin, end) = span(g, words, split);
                    if begin >= words {
                        continue; // the shader returns before reading `end`
                    }
                    assert_eq!(begin, covered);
                    assert!(end > begin);
                    covered = end;
                }
                assert_eq!(covered, words);
            }
        }
    }

    #[test]
    fn split_text_has_atomic_epilogue_and_bounded_loop() {
        for micro in [Micro::R8C4] {
            for split in Split::ALL {
                let src = split.wgsl(micro);
                assert!(src.contains(
                    "@group(0) @binding(6) var<storage,read_write> dst_sum:array<atomic<i32>>;"
                ));
                assert!(src.contains("for(var w=begin;w<end;w+=1u){"));
                assert!(src.contains("atomicAdd(&dst_sum[r*p.n+c],v);"));
                assert!(!src.contains("putrow(r+"));
                assert!(src.contains(&format!("fn {}(", split.entry(micro))));
            }
        }
    }
}
