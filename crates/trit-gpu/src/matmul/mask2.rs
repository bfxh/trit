//! Opt-in experiments. The legacy benchmark order and production choices are unchanged.
//! All variants in a plan use the same device, four input buffers, output, and CPU oracle.

pub mod arith;
use super::{Inputs, gpu::Gpu, ternary::Session};
use crate::bench::gpu_ops::{compute_pipeline, submit_compute};
use crate::bench::{SAMPLES, WARMUPS, batch_ns_per, read_u32s};
use arith::{ARITH_KERNELS, Formula};

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Kernel {
    Naive,
    Tiled,
    Reg2,
    Reg4,
    O3,
    O2,
    Split4,
    Mask2,
    Mask2Split2,
    Mask2K16,
    Mask2K16Split2,
    Calc(Formula),
}

/// Adjacent pairs have the same microtile, arithmetic and epilogue; only KW differs.
pub const SLAB_KERNELS: [Kernel; 4] = [
    Kernel::Mask2,
    Kernel::Mask2K16,
    Kernel::Mask2Split2,
    Kernel::Mask2K16Split2,
];
// Each column is a clock position. Over four rounds each entry visits each
// position once, while matched pairs always stay adjacent. Mirror the entire
// row in a second process to balance even the fifth (extra) round.
const SLAB_ORDER: [[usize; 4]; 4] = [[0, 1, 3, 2], [2, 3, 1, 0], [1, 0, 2, 3], [3, 2, 0, 1]];

impl Kernel {
    pub fn entry(self) -> &'static str {
        match self {
            Self::Calc(f) => f.entry(),
            Self::Naive => "main",
            Self::Tiled => "main_tiled",
            Self::Reg2 => "main_tiled2",
            Self::Reg4 => "main_tiled4",
            Self::O3 => "main_tiled2o3",
            Self::O2 => "main_tiled2o2",
            Self::Split4 => "main_splitk",
            Self::Mask2 => "main_mask2",
            Self::Mask2Split2 => "main_mask2_s2",
            Self::Mask2K16 => "main_mask2_k16",
            Self::Mask2K16Split2 => "main_mask2_k16_s2",
        }
    }
    fn slab_words(self) -> Option<u32> {
        match self {
            Self::Mask2 | Self::Mask2Split2 => Some(32),
            Self::Mask2K16 | Self::Mask2K16Split2 => Some(16),
            _ => None,
        }
    }
    pub fn shared_bytes(self) -> u32 {
        match self {
            Self::Naive => 0,
            Self::Reg4 => 4608,
            Self::Calc(_) | Self::Mask2 | Self::Mask2Split2 => 12288,
            Self::Mask2K16 | Self::Mask2K16Split2 => 6144,
            _ => 2304,
        }
    }
    fn grid(self, m: u32, n: u32) -> (u32, u32, u32) {
        match self {
            Self::Calc(_) => (n.div_ceil(32), m.div_ceil(16), 1),
            Self::Naive => ((m * n).div_ceil(64), 1, 1),
            Self::Reg4 => (n.div_ceil(32), m.div_ceil(32), 1),
            Self::Mask2 | Self::Mask2Split2 | Self::Mask2K16 | Self::Mask2K16Split2 => (
                n.div_ceil(32),
                m.div_ceil(16),
                if matches!(self, Self::Mask2 | Self::Mask2K16) {
                    1
                } else {
                    2
                },
            ),
            _ => (
                n.div_ceil(16),
                m.div_ceil(16),
                if self == Self::Split4 { 4 } else { 1 },
            ),
        }
    }
}

pub struct TrialDevice(Gpu);
impl TrialDevice {
    /// With a name, select ONLY a matching Vulkan adapter; never silently use another one.
    pub fn open(vulkan_name: Option<&str>) -> Result<Self, String> {
        pollster::block_on(async {
            if let Some(name) = vulkan_name {
                let mut desc = wgpu::InstanceDescriptor::new_without_display_handle();
                desc.backends = wgpu::Backends::VULKAN;
                let instance = wgpu::Instance::new(desc);
                let adapters = instance.enumerate_adapters(wgpu::Backends::VULKAN).await;
                let names: Vec<_> = adapters.iter().map(|a| a.get_info().name).collect();
                let adapter = adapters
                    .into_iter()
                    .find(|a| {
                        a.get_info()
                            .name
                            .to_lowercase()
                            .contains(&name.to_lowercase())
                    })
                    .ok_or_else(|| {
                        format!("no matching Vulkan adapter {name:?}; available={names:?}")
                    })?;
                Gpu::from_adapter(adapter)
                    .await
                    .map(Self)
                    .map_err(|e| e.to_string())
            } else {
                Gpu::open()
                    .await
                    .map(Self)
                    .ok_or_else(|| "no usable compute device; use the explicit cpu mode".into())
            }
        })
    }
    pub fn info(&self) -> &wgpu::AdapterInfo {
        &self.0.info
    }
    pub fn limits(&self) -> wgpu::Limits {
        self.0.device.limits()
    }

    /// Prepare once; no CPU packing, uploads, or pipeline creation in the timed batches.
    pub fn plan<'a>(&'a self, inp: &'a Inputs, kinds: &[Kernel]) -> Result<Plan<'a>, String> {
        let (m, k, n) = (inp.m, inp.k, inp.n);
        if m == 0
            || n == 0
            || k == 0
            || k > i32::MAX as usize
            || m > (u32::MAX - 31) as usize
            || n > (u32::MAX - 31) as usize
        {
            return Err("positive dimensions and an i32-exact dot product required".into());
        }
        let w = k.div_ceil(32);
        let checked = |x: usize, y: usize| {
            x.checked_mul(y)
                .filter(|&z| z <= u32::MAX as usize)
                .ok_or("packed index exceeds u32")
        };
        let (aw, bw, cw) = (checked(m, w)?, checked(n, w)?, checked(m, n)?);
        let macs = cw.checked_mul(k).ok_or("logical MAC count exceeds usize")?;
        if (
            inp.words,
            inp.a_pos.len(),
            inp.a_neg.len(),
            inp.b_pos.len(),
            inp.b_neg.len(),
            inp.expected.len(),
        ) != (w, aw, aw, bw, bw, cw)
        {
            return Err("packed shapes/oracle length do not match dimensions".into());
        }
        let l = self.limits();
        if kinds.is_empty()
            || l.max_storage_buffers_per_shader_stage < 6
            || l.max_bindings_per_bind_group < 7
            || (aw.max(bw).max(cw) as u64) * 4
                > l.max_buffer_size.min(l.max_storage_buffer_binding_size)
        {
            return Err(
                "empty kernel list or bindings/buffers exceed device limits; use cpu".into(),
            );
        }
        for &kind in kinds {
            let (gx, gy, gz) = kind.grid(m as u32, n as u32);
            let (wx, wy) = match kind {
                Kernel::Naive => (64, 1),
                Kernel::Tiled => (16, 16),
                _ => (8, 8),
            };
            if gx.max(gy).max(gz) > l.max_compute_workgroups_per_dimension
                || wx * wy > l.max_compute_invocations_per_workgroup
                || wx > l.max_compute_workgroup_size_x
                || wy > l.max_compute_workgroup_size_y
                || kind.shared_bytes() > l.max_compute_workgroup_storage_size
            {
                return Err(format!(
                    "{} needs group {wx}x{wy}, {} shared bytes, grid {gx}x{gy}x{gz}; try reg2 or cpu",
                    kind.entry(),
                    kind.shared_bytes()
                ));
            }
        }
        let gpu = &self.0;
        let session = Session::new(gpu, inp);
        let shader_for = |width: u32, label: &'static str, src: &'static str| {
            kinds
                .iter()
                .any(|k| k.slab_words() == Some(width))
                .then(|| {
                    gpu.device
                        .create_shader_module(wgpu::ShaderModuleDescriptor {
                            label: Some(label),
                            source: wgpu::ShaderSource::Wgsl(src.into()),
                        })
                })
        };
        let k32 = shader_for(32, "mask2-16x32-kw32", include_str!("mask2.wgsl"));
        let k16 = shader_for(
            16,
            "mask2-16x32-kw16",
            concat!(
                include_str!("mask2.wgsl"),
                "\n",
                include_str!("mask2_k16.wgsl")
            ),
        );
        let launches = kinds
            .iter()
            .map(|&kind| {
                let arith_module;
                let module = if let Kernel::Calc(f) = kind {
                    arith_module = gpu
                        .device
                        .create_shader_module(wgpu::ShaderModuleDescriptor {
                            label: Some(f.entry()),
                            source: wgpu::ShaderSource::Wgsl(f.wgsl().into()),
                        });
                    &arith_module
                } else {
                    match kind.slab_words() {
                        Some(32) => k32.as_ref().expect("K32 module prepared"),
                        Some(16) => k16.as_ref().expect("K16 module prepared"),
                        _ => session.shader(),
                    }
                };
                let grid = kind.grid(m as u32, n as u32);
                Launch {
                    kind,
                    grid,
                    pipeline: compute_pipeline(
                        &gpu.device,
                        &session.pipeline_layout,
                        module,
                        kind.entry(),
                        kind.entry(),
                    ),
                }
            })
            .collect();
        Ok(Plan {
            gpu,
            session,
            launches,
            expected: &inp.expected,
            poison: vec![i32::MIN; cw],
            macs,
            n,
        })
    }
}
struct Launch {
    kind: Kernel,
    grid: (u32, u32, u32),
    pipeline: wgpu::ComputePipeline,
}
pub struct Plan<'a> {
    gpu: &'a Gpu,
    session: Session,
    launches: Vec<Launch>,
    expected: &'a [i64],
    poison: Vec<i32>,
    macs: usize,
    n: usize,
}
impl Plan<'_> {
    fn submit(&self, launch: &Launch) {
        submit_compute(
            &self.gpu.device,
            &self.gpu.queue,
            &launch.pipeline,
            &self.session.bind,
            &self.session.out,
            launch.grid,
            launch.grid.2 > 1,
        );
    }
    fn poison(&self) {
        // Otherwise a skipped store can inherit the correct answer from a different kernel.
        // Upload and drain OUTSIDE each timed batch. Required atomic clear is INSIDE every submit.
        self.gpu
            .queue
            .write_buffer(&self.session.out, 0, bytemuck::cast_slice(&self.poison));
        self.gpu.queue.submit([]);
        self.gpu
            .device
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll poison");
    }
    fn checked_read(&self, k: Kernel) -> Result<Vec<i32>, String> {
        let bits = read_u32s(
            &self.gpu.device,
            &self.gpu.queue,
            &self.session.out,
            self.expected.len(),
        )
        .ok_or("readback failed")?;
        if bits.len() != self.expected.len() {
            return Err("incomplete readback".into());
        }
        let values: Vec<i32> = bits.into_iter().map(|bits| bits as i32).collect();
        for (i, (&got, &wanted)) in values.iter().zip(self.expected).enumerate() {
            if i64::from(got) != wanted {
                return Err(format!(
                    "{} C[{},{}]={got}, matmul_words={wanted}",
                    k.entry(),
                    i / self.n,
                    i % self.n
                ));
            }
        }
        Ok(values)
    }
    /// One actual dispatch and full signed elementwise check, returning row-major C.
    pub fn run_checked(&self, kind: Kernel) -> Result<Vec<i32>, String> {
        let p = self
            .launches
            .iter()
            .find(|p| p.kind == kind)
            .ok_or("kernel not prepared")?;
        self.poison();
        self.submit(p);
        self.checked_read(kind)
    }
    /// 20 warmups per variant, then five interleaved rounds of the original batch timer.
    /// Callback receives (round, position within round, variant, ns/logical MAC).
    pub fn benchmark(
        &self,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        self.benchmark_mirrored(false, sample)
    }

    /// The same schedule as `benchmark`, with every round and warmup reversed
    /// when `mirror` is true. A second process runs `mirror=true` so the
    /// unbalanced fifth round is also reversed.
    pub fn benchmark_mirrored(
        &self,
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        let count = self.launches.len();
        self.bench_ordered(
            mirror,
            |round, pos| {
                let base = (round + if round % 2 == 0 { pos } else { count - 1 - pos }) % count;
                if mirror { count - 1 - base } else { base }
            },
            sample,
        )
    }
    /// Five paired rounds in the fixed 2x2 design (KW x split). Use `mirror=true`
    /// in a fresh run for the exactly reversed schedule, including warmup order.
    pub fn benchmark_slabs(
        &self,
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        self.benchmark_quad(SLAB_KERNELS, mirror, sample)
    }
    /// Adjacent comparisons Raw4/Union2 and Hot2/Staged2; exactly the same
    /// crossover/host timing protocol as the slab experiment.
    pub fn benchmark_arithmetic(
        &self,
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        self.benchmark_quad(ARITH_KERNELS, mirror, sample)
    }
    fn benchmark_quad(
        &self,
        kernels: [Kernel; 4],
        mirror: bool,
        sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        if !self.launches.iter().map(|p| p.kind).eq(kernels) {
            return Err(
                "paired benchmark requires the four designated kernels in canonical order".into(),
            );
        }
        self.bench_ordered(
            mirror,
            |round, pos| SLAB_ORDER[round % 4][if mirror { 3 - pos } else { pos }],
            sample,
        )
    }
    fn bench_ordered(
        &self,
        reverse_warmups: bool,
        order: impl Fn(usize, usize) -> usize,
        mut sample: impl FnMut(usize, usize, Kernel, f64),
    ) -> Result<Vec<(Kernel, f64)>, String> {
        let count = self.launches.len();
        for pos in 0..count {
            let p = &self.launches[if reverse_warmups {
                count - 1 - pos
            } else {
                pos
            }];
            self.poison();
            for _ in 0..WARMUPS {
                self.submit(p);
            }
            self.checked_read(p.kind)?;
        }
        let mut times = vec![Vec::with_capacity(SAMPLES); count];
        for round in 0..SAMPLES {
            for pos in 0..count {
                let i = order(round, pos);
                let p = &self.launches[i];
                self.poison();
                let time = batch_ns_per(&self.gpu.device, self.macs, || self.submit(p));
                self.checked_read(p.kind)?;
                times[i].push(time);
                sample(round, pos, p.kind, time);
            }
        }
        Ok(self
            .launches
            .iter()
            .zip(times)
            .map(|(p, mut t)| {
                t.sort_by(f64::total_cmp);
                (p.kind, t[SAMPLES / 2])
            })
            .collect())
    }
}

#[cfg(test)]
mod tests;
