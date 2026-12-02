//! Statically named 4/8 by 4/8 direct register tiles. Materialize WGSL once
//! at pipeline construction, not in the timer. No dynamic array of accumulators.
use std::{fmt::Write, sync::OnceLock};
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Micro {
    R4C4,
    R8C4,
    R4C8,
    R8C8,
}
impl Micro {
    pub const ALL: [Self; 4] = [Self::R4C4, Self::R8C4, Self::R4C8, Self::R8C8];
    fn spec(self) -> (usize, usize, usize, &'static str) {
        match self {
            Self::R4C4 => (0, 4, 4, "main_reuse_r4c4"),
            Self::R8C4 => (1, 8, 4, "main_reuse_r8c4"),
            Self::R4C8 => (2, 4, 8, "main_reuse_r4c8"),
            Self::R8C8 => (3, 8, 8, "main_reuse_r8c8"),
        }
    }
    pub fn entry(self) -> &'static str {
        self.spec().3
    }
    pub fn dims(self) -> (usize, usize) {
        let (_, r, c, _) = self.spec();
        (r, c)
    }
    pub fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        let (r, c) = self.dims();
        (n.div_ceil((8 * c) as u32), m.div_ceil((8 * r) as u32), 1)
    }
    pub fn wgsl(self) -> &'static str {
        static SOURCES: OnceLock<[String; 4]> = OnceLock::new();
        &SOURCES.get_or_init(|| Self::ALL.map(Self::render))[self.spec().0]
    }
    fn render(self) -> String {
        let (_, r, c, entry) = self.spec();
        let mut s = String::from(include_str!("reuse_head.wgsl"));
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
        s.push_str("for(var w=0u;w<p.words;w+=1u){\n");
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
                writeln!(s, "putrow(r+{i}u,c+{}u,acc{i}_{j});", 4 * j).unwrap();
            }
        }
        s.push_str("}\n");
        s
    }
}
