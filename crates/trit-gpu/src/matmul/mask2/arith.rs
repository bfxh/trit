//! Matched arithmetic paths. Static WGSL text, no runtime mode or override.
use super::Kernel;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Formula {
    Raw4,
    Union2,
    Hot2,
    Staged2,
}

// Same tile/epilogue within both pairs. A: merge the four signed products
// on raw rails. B: move the xor-of-rails from the word loop to cooperative load.
pub const ARITH_KERNELS: [Kernel; 4] = [
    Kernel::Calc(Formula::Raw4),
    Kernel::Calc(Formula::Union2),
    Kernel::Calc(Formula::Hot2),
    Kernel::Calc(Formula::Staged2),
];

macro_rules! kernel {
    ($entry:ident, $plane:literal, $dot:literal, $popc:literal) => {
        (stringify!($entry), concat!(
            include_str!("../mask2.wgsl"), "\n", include_str!("arith_core.wgsl"),
            "\nfn arith_plane(pos:u32,neg:u32)->u32 { return ", $plane, "; }\n",
            "fn arith_dot(a:u32,an0:u32,b:vec4u,bn4:vec4u)->vec4i { return ", $dot, "; }\n",
            "@compute @workgroup_size(8,8) fn ", stringify!($entry),
            "(@builtin(workgroup_id) wg:vec3u,@builtin(local_invocation_id) id:vec3u){run_arith(wg,id);}\n"
        ), $popc)
    };
}
impl Formula {
    pub const ALL: [Self; 4] = [Self::Raw4, Self::Union2, Self::Hot2, Self::Staged2];
    fn spec(self) -> (&'static str, &'static str, u32) {
        match self {
            Self::Raw4 => kernel!(main_k32_raw4, "pos", "products4(a,an0,b,bn4)", 4),
            Self::Union2 => kernel!(main_k32_union2, "pos", "unions2(a,an0,b,bn4)", 2),
            Self::Hot2 => kernel!(main_k32_hot2, "pos", "four(a ^ an0,an0,b ^ bn4,bn4)", 2),
            Self::Staged2 => kernel!(main_k32_staged2, "pos ^ neg", "four(a,an0,b,bn4)", 2),
        }
    }
    pub fn entry(self) -> &'static str {
        self.spec().0
    }
    /// Exact standalone WGSL given to wgpu for this pipeline.
    pub fn wgsl(self) -> &'static str {
        self.spec().1
    }
    pub fn popc_per_word_pair(self) -> u32 {
        self.spec().2
    }
}
