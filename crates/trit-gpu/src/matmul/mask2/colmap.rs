//! Four compile-time permutations of the 32 columns of a Solo4 workgroup.
//! P1 is an A/A control; keep the original Solo4 module and pipeline intact.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Panel {
    P1,
    P2,
    P4,
    P8,
}
macro_rules! spec {
    ($n:literal,$entry:ident) => { ( $n, stringify!($entry), concat!(
        "const PANEL:u32=",stringify!($n),"u;\n", include_str!("colmap.wgsl"),
        "\n@compute @workgroup_size(64) fn ", stringify!($entry),
        "(@builtin(workgroup_id) g:vec3u,@builtin(local_invocation_index) tid:u32){run_colmap(g,tid);}\n"
    )) };
}
impl Panel {
    pub const ALL: [Self; 4] = [Self::P1, Self::P2, Self::P4, Self::P8];
    fn spec(self) -> (u32, &'static str, &'static str) {
        match self {
            Self::P1 => spec!(1, main_colmap_p1),
            Self::P2 => spec!(2, main_colmap_p2),
            Self::P4 => spec!(4, main_colmap_p4),
            Self::P8 => spec!(8, main_colmap_p8),
        }
    }
    pub fn width(self) -> u32 {
        self.spec().0
    }
    pub fn entry(self) -> &'static str {
        self.spec().1
    }
    pub fn wgsl(self) -> &'static str {
        self.spec().2
    }
}
