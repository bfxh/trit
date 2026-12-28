//! 多值逻辑 GPU 内核：Belnap FOUR 双轨位切片 + 有限 MV 链整数内核。
//!
//! 两条路线共用一个入口 [`MultiValueGpu`]，彼此不替代：
//! - **B四/三/二值融合（`b4.wgsl`）**：32 个值打进 `(t_plane, f_plane)` 一对 `u32`，
//!   `N=(0,0)`、`F=(0,1)`、`T=(1,0)`、`B=(1,1)`。二进制只占 `{F,T}` 子集，三值只占
//!   `{F,T,N}` 子集，Belnap FOUR 放开 `B=(1,1)`；所有一元/二元运算都是位运算。
//! - **任意有限链（`mv_chain.wgsl`）**：`trit-mv::Chain` 的 GPU 镜像，取值 `0..=levels`，
//!   levels=1 覆盖二值、levels=2 覆盖三值、levels=3 覆盖四值链，一般到 `1_000_000`。
//!
//! CPU 对拍直接复用仓内正本 `trit_belnap::B4` 与 `trit_mv::Chain`，不另立一套真值表。

#![cfg(feature = "gpu")]

use trit_belnap::B4;
use trit_mv::{Chain, TNorm};
use wgpu::util::DeviceExt;

/// 三/四/二值共用的模式：先归一化输入，再套同一套 Belnap 运算。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ValueMode {
    /// 原始 Belnap FOUR：`T/F/B/N` 全部保留。
    Belnap4,
    /// Kleene 三值：冲突 `B` 归一为未知 `N`；合法三值输入结果不会出现 `B`。
    Kleene3,
    /// 经典二值：只保留确定真 `T`，其余（`F/B/N`）归一为 `F`。
    Classical2,
}

impl ValueMode {
    fn code(self) -> u32 {
        match self {
            Self::Belnap4 => 0,
            Self::Kleene3 => 1,
            Self::Classical2 => 2,
        }
    }

    /// 模式归一化（CPU 参考）。
    pub fn normalize(self, value: B4) -> B4 {
        match self {
            Self::Belnap4 => value,
            Self::Kleene3 => {
                if value == B4::B {
                    B4::N
                } else {
                    value
                }
            }
            Self::Classical2 => {
                if value == B4::T {
                    B4::T
                } else {
                    B4::F
                }
            }
        }
    }
}

/// Belnap 四值运算。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum B4Op {
    /// 否定：交换两轨。
    Not,
    /// 合取。
    And,
    /// 析取。
    Or,
    /// 蕴含。
    Implies,
    /// 等价。
    Equiv,
    /// 异或 = 非等价（FOUR 下 `B ⊕ B = B`）。
    Xor,
    /// 知识序合取（共识）。
    Consensus,
    /// 知识序析取（轻信）。
    Gullibility,
    /// 共轭 `¬ₖ`。
    Conflation,
}

impl B4Op {
    fn code(self) -> u32 {
        match self {
            Self::Not => 0,
            Self::And => 1,
            Self::Or => 2,
            Self::Implies => 3,
            Self::Equiv => 4,
            Self::Xor => 5,
            Self::Consensus => 6,
            Self::Gullibility => 7,
            Self::Conflation => 8,
        }
    }

    /// 是否一元运算（忽略第二个输入）。
    pub fn is_unary(self) -> bool {
        matches!(self, Self::Not | Self::Conflation)
    }
}

/// 有限 MV 链上的运算。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ChainOp {
    /// MV 否定 `n − x`。
    Neg,
    /// 格序 min。
    WeakAnd,
    /// 格序 max。
    WeakOr,
    /// t-norm（按 `kind` 选族）。
    TNorm,
    /// t-conorm（按 `kind` 选族）。
    TConorm,
    /// residuum / 蕴含（Drastic 无定义）。
    Residuum,
}

impl ChainOp {
    fn code(self) -> u32 {
        match self {
            Self::Neg => 0,
            Self::WeakAnd => 1,
            Self::WeakOr => 2,
            Self::TNorm => 3,
            Self::TConorm => 4,
            Self::Residuum => 5,
        }
    }
}

fn tnorm_code(kind: TNorm) -> u32 {
    match kind {
        TNorm::Minimum => 0,
        TNorm::Lukasiewicz => 1,
        TNorm::Drastic => 2,
        TNorm::NilpotentMinimum => 3,
    }
}

/// 四值统计计数（`n + f + t + b == len`）。
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct B4Counts {
    /// `N` 个数。
    pub n: u32,
    /// `F` 个数。
    pub f: u32,
    /// `T` 个数。
    pub t: u32,
    /// `B` 个数。
    pub b: u32,
}

/// 双轨打包：32 个 `B4` 打进一对 `u32`（`t_plane`, `f_plane`）。
pub fn pack_b4(values: &[B4]) -> (Vec<u32>, Vec<u32>) {
    let words = values.len().div_ceil(32);
    let mut t = vec![0u32; words];
    let mut f = vec![0u32; words];
    for (index, value) in values.iter().enumerate() {
        let (tv, fv) = value.to_rails();
        let bit = 1u32 << (index % 32);
        if tv {
            t[index / 32] |= bit;
        }
        if fv {
            f[index / 32] |= bit;
        }
    }
    (t, f)
}

/// 三值整数打包：`+1→T`、`-1→F`、`0→N`，与 [`crate::pack_dual_rail`] 同一双轨布局。
pub fn pack_trits(values: &[i32]) -> (Vec<u32>, Vec<u32>) {
    let words = values.len().div_ceil(32);
    let mut t = vec![0u32; words];
    let mut f = vec![0u32; words];
    for (index, &value) in values.iter().enumerate() {
        let bit = 1u32 << (index % 32);
        match value {
            1 => t[index / 32] |= bit,
            -1 => f[index / 32] |= bit,
            0 => {}
            other => panic!("三值输入只能是 -1/0/+1，实际 {other}"),
        }
    }
    (t, f)
}

/// 解包前 `len` 个元素；尾字未用位被忽略。
pub fn unpack_b4(t: &[u32], f: &[u32], len: usize) -> Vec<B4> {
    assert_eq!(t.len(), f.len(), "双轨字数必须相同");
    assert!(len <= t.len() * 32, "len 超过双轨容量");
    (0..len)
        .map(|index| {
            let bit = 1u32 << (index % 32);
            let word = index / 32;
            B4::from_rails(t[word] & bit != 0, f[word] & bit != 0)
        })
        .collect()
}

/// CPU 统计四值分布。
pub fn count_b4(values: &[B4]) -> B4Counts {
    let mut counts = B4Counts::default();
    for value in values {
        match value {
            B4::N => counts.n += 1,
            B4::F => counts.f += 1,
            B4::T => counts.t += 1,
            B4::B => counts.b += 1,
        }
    }
    counts
}

/// CPU 参考：先按 `mode` 归一化，再执行 `op`。
pub fn reference_b4(op: B4Op, mode: ValueMode, a: B4, b: B4) -> B4 {
    let a = mode.normalize(a);
    let b = mode.normalize(b);
    match op {
        B4Op::Not => a.not(),
        B4Op::And => a.and(b),
        B4Op::Or => a.or(b),
        B4Op::Implies => a.implies(b),
        B4Op::Equiv => a.equiv(b),
        B4Op::Xor => a.xor(b),
        B4Op::Consensus => a.consensus(b),
        B4Op::Gullibility => a.gullibility(b),
        B4Op::Conflation => a.conflation(),
    }
}

/// CPU 参考：有限链运算（输入越界/无 residuum 返回错误）。
pub fn reference_chain(
    chain: Chain,
    op: ChainOp,
    kind: TNorm,
    a: u32,
    b: u32,
) -> Result<u32, String> {
    let result = match op {
        ChainOp::Neg => chain.neg(a),
        ChainOp::WeakAnd => chain.weak_and(a, b),
        ChainOp::WeakOr => chain.weak_or(a, b),
        ChainOp::TNorm => chain.t_norm(kind, a, b),
        ChainOp::TConorm => chain.t_conorm(kind, a, b),
        ChainOp::Residuum => chain.residuum(kind, a, b),
    };
    result.map_err(|e| e.to_string())
}

fn storage_entry(binding: u32, read_only: bool) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Storage { read_only },
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    }
}

fn uniform_entry(binding: u32) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Uniform,
            has_dynamic_offset: false,
            min_binding_size: None,
        },
        count: None,
    }
}

/// 持有 wgpu device/queue 与三条内核管线的多值执行器。
pub struct MultiValueGpu {
    device: wgpu::Device,
    queue: wgpu::Queue,
    b4_layout: wgpu::BindGroupLayout,
    b4_pipeline: wgpu::ComputePipeline,
    counts_layout: wgpu::BindGroupLayout,
    counts_pipeline: wgpu::ComputePipeline,
    chain_layout: wgpu::BindGroupLayout,
    chain_pipeline: wgpu::ComputePipeline,
}

impl MultiValueGpu {
    /// 用规范 GPU 索引 0（独显优先）建执行器；没有硬件 GPU 时返回 `None`。
    pub fn new() -> Option<Self> {
        let opened = crate::device_id::open(0, wgpu::Features::empty()).ok()?;
        Some(Self::from_device(opened.device, opened.queue))
    }

    /// 复用调用方已有的 device/queue。
    pub fn from_device(device: wgpu::Device, queue: wgpu::Queue) -> Self {
        let b4_module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("b4"),
            source: wgpu::ShaderSource::Wgsl(include_str!("b4.wgsl").into()),
        });
        let chain_module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("mv_chain"),
            source: wgpu::ShaderSource::Wgsl(include_str!("mv_chain.wgsl").into()),
        });

        let b4_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("b4-ops-layout"),
            entries: &[
                storage_entry(0, true),
                storage_entry(1, true),
                storage_entry(2, true),
                storage_entry(3, true),
                storage_entry(4, false),
                storage_entry(5, false),
                uniform_entry(6),
            ],
        });
        let counts_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("b4-counts-layout"),
            entries: &[
                storage_entry(0, true),
                storage_entry(1, true),
                storage_entry(2, false),
                uniform_entry(3),
            ],
        });
        let chain_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("mv-chain-layout"),
            entries: &[
                storage_entry(0, true),
                storage_entry(1, true),
                storage_entry(2, false),
                uniform_entry(3),
            ],
        });
        let make_pipeline = |label: &str,
                             layout: &wgpu::BindGroupLayout,
                             module: &wgpu::ShaderModule,
                             entry: &str| {
            let pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
                label: Some(label),
                bind_group_layouts: &[Some(layout)],
                immediate_size: 0,
            });
            device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                label: Some(label),
                layout: Some(&pl),
                module,
                entry_point: Some(entry),
                compilation_options: Default::default(),
                cache: None,
            })
        };
        let b4_pipeline = make_pipeline("b4-ops", &b4_layout, &b4_module, "b4_ops");
        let counts_pipeline = make_pipeline("b4-counts", &counts_layout, &b4_module, "b4_counts");
        let chain_pipeline = make_pipeline("mv-chain", &chain_layout, &chain_module, "chain_ops");
        Self {
            device,
            queue,
            b4_layout,
            b4_pipeline,
            counts_layout,
            counts_pipeline,
            chain_layout,
            chain_pipeline,
        }
    }

    fn upload(&self, words: &[u32]) -> wgpu::Buffer {
        let data = if words.is_empty() { &[0u32][..] } else { words };
        self.device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: None,
                contents: bytemuck::cast_slice(data),
                usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
            })
    }

    fn uniform(&self, words: &[u32]) -> wgpu::Buffer {
        self.device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: None,
                contents: bytemuck::cast_slice(words),
                usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            })
    }

    fn output(&self, len_words: usize) -> wgpu::Buffer {
        self.device.create_buffer(&wgpu::BufferDescriptor {
            label: None,
            size: (len_words.max(1) * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
            mapped_at_creation: false,
        })
    }

    fn readback(&self, src: &wgpu::Buffer, len_words: usize) -> Vec<u32> {
        let bytes = (len_words.max(1) * 4) as u64;
        let staging = self.device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("multivalue-readback"),
            size: bytes,
            usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
            mapped_at_creation: false,
        });
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        enc.copy_buffer_to_buffer(src, 0, &staging, 0, bytes);
        self.queue.submit(Some(enc.finish()));
        let slice = staging.slice(0..bytes);
        let (tx, rx) = std::sync::mpsc::channel();
        slice.map_async(wgpu::MapMode::Read, move |result| {
            let _ = tx.send(result);
        });
        let _ = self.device.poll(wgpu::PollType::wait_indefinitely());
        let _ = rx.recv();
        let words = {
            let data = slice.get_mapped_range().expect("multivalue readback");
            bytemuck::cast_slice::<u8, u32>(&data)[..len_words].to_vec()
        };
        staging.unmap();
        words
    }

    /// 执行 Belnap FOUR 位切片运算；一元运算忽略 `b`（可传空切片）。
    ///
    /// 输入长度必须相等（一元运算允许 `b` 为空）；结果逐元素与 [`reference_b4`] 一致。
    pub fn b4_apply(
        &self,
        op: B4Op,
        mode: ValueMode,
        a: &[B4],
        b: &[B4],
    ) -> Result<Vec<B4>, String> {
        if op.is_unary() {
            if !b.is_empty() && b.len() != a.len() {
                return Err(format!(
                    "一元运算的 b 必须为空或与 a 等长：a={}, b={}",
                    a.len(),
                    b.len()
                ));
            }
        } else if a.len() != b.len() {
            return Err(format!(
                "二元运算要求 a/b 等长：a={}, b={}",
                a.len(),
                b.len()
            ));
        }
        if a.is_empty() {
            return Ok(Vec::new());
        }
        let (a_t, a_f) = pack_b4(a);
        let words = a_t.len();
        let (b_t, b_f) = if b.is_empty() {
            (vec![0u32; words], vec![0u32; words])
        } else {
            pack_b4(b)
        };
        let out_t = self.output(words);
        let out_f = self.output(words);
        let params = self.uniform(&[words as u32, op.code(), mode.code(), 0]);
        let at_buf = self.upload(&a_t);
        let af_buf = self.upload(&a_f);
        let bt_buf = self.upload(&b_t);
        let bf_buf = self.upload(&b_f);
        let bg = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("b4-ops-bg"),
            layout: &self.b4_layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: at_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: af_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: bt_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: bf_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 4,
                    resource: out_t.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 5,
                    resource: out_f.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 6,
                    resource: params.as_entire_binding(),
                },
            ],
        });
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor {
                label: Some("b4-ops"),
                timestamp_writes: None,
            });
            pass.set_pipeline(&self.b4_pipeline);
            pass.set_bind_group(0, &bg, &[]);
            pass.dispatch_workgroups(words.div_ceil(64) as u32, 1, 1);
        }
        self.queue.submit(Some(enc.finish()));
        let t_words = self.readback(&out_t, words);
        let f_words = self.readback(&out_f, words);
        Ok(unpack_b4(&t_words, &f_words, a.len()))
    }

    /// 统计四值分布（`N/F/T/B`）。
    pub fn b4_counts(&self, values: &[B4]) -> B4Counts {
        if values.is_empty() {
            return B4Counts::default();
        }
        let (t, f) = pack_b4(values);
        let words = t.len();
        let rem = (values.len() % 32) as u32;
        let last_mask = if rem == 0 {
            u32::MAX
        } else {
            (1u32 << rem) - 1
        };
        let t_buf = self.upload(&t);
        let f_buf = self.upload(&f);
        let counts_buf = self
            .device
            .create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: Some("b4-counts-out"),
                contents: bytemuck::cast_slice(&[0u32; 4]),
                usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
            });
        let params = self.uniform(&[words as u32, last_mask]);
        let bg = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("b4-counts-bg"),
            layout: &self.counts_layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: t_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: f_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: counts_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: params.as_entire_binding(),
                },
            ],
        });
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor {
                label: Some("b4-counts"),
                timestamp_writes: None,
            });
            pass.set_pipeline(&self.counts_pipeline);
            pass.set_bind_group(0, &bg, &[]);
            pass.dispatch_workgroups(words.div_ceil(64) as u32, 1, 1);
        }
        self.queue.submit(Some(enc.finish()));
        let out = self.readback(&counts_buf, 4);
        B4Counts {
            n: out[0],
            f: out[1],
            t: out[2],
            b: out[3],
        }
    }

    /// 执行有限链运算；`a`/`b` 取值须在 `0..=chain.levels()` 内。
    pub fn chain_apply(
        &self,
        chain: Chain,
        op: ChainOp,
        kind: TNorm,
        a: &[u32],
        b: &[u32],
    ) -> Result<Vec<u32>, String> {
        if op == ChainOp::Neg {
            if !b.is_empty() && b.len() != a.len() {
                return Err(format!(
                    "Neg 的 b 必须为空或与 a 等长：a={}, b={}",
                    a.len(),
                    b.len()
                ));
            }
        } else if a.len() != b.len() {
            return Err(format!(
                "{op:?} 要求 a/b 等长：a={}, b={}",
                a.len(),
                b.len()
            ));
        }
        if op == ChainOp::Residuum && kind == TNorm::Drastic {
            return Err("Drastic t-norm 没有 residuum".into());
        }
        let levels = chain.levels();
        for (name, slice) in [("a", a), ("b", b)] {
            if let Some(value) = slice.iter().copied().find(|&v| v > levels) {
                return Err(format!("{name} 取值 {value} 超出链 0..={levels}"));
            }
        }
        if a.is_empty() {
            return Ok(Vec::new());
        }
        let count = a.len();
        let zeros;
        let b_data: &[u32] = if b.is_empty() {
            zeros = vec![0u32; count];
            &zeros
        } else {
            b
        };
        let a_buf = self.upload(a);
        let b_buf = self.upload(b_data);
        let out_buf = self.output(count);
        let params = self.uniform(&[levels, op.code(), tnorm_code(kind), count as u32]);
        let bg = self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("mv-chain-bg"),
            layout: &self.chain_layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: a_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 1,
                    resource: b_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 2,
                    resource: out_buf.as_entire_binding(),
                },
                wgpu::BindGroupEntry {
                    binding: 3,
                    resource: params.as_entire_binding(),
                },
            ],
        });
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor {
                label: Some("mv-chain"),
                timestamp_writes: None,
            });
            pass.set_pipeline(&self.chain_pipeline);
            pass.set_bind_group(0, &bg, &[]);
            pass.dispatch_workgroups(count.div_ceil(64) as u32, 1, 1);
        }
        self.queue.submit(Some(enc.finish()));
        Ok(self.readback(&out_buf, count))
    }
}

#[cfg(test)]
mod tests {
    use super::{
        B4Counts, B4Op, ChainOp, ValueMode, count_b4, pack_b4, pack_trits, reference_b4,
        reference_chain, unpack_b4,
    };
    use trit_belnap::B4;
    use trit_mv::{Chain, TNorm};

    #[test]
    fn packing_roundtrip_and_ternary_matches_dual_rail() {
        let values = [
            B4::N,
            B4::F,
            B4::T,
            B4::B,
            B4::T,
            B4::N,
            B4::B,
            B4::F,
            B4::T,
        ];
        let (t, f) = pack_b4(&values);
        assert_eq!(unpack_b4(&t, &f, values.len()), values);
        let trits = [0, -1, 1, 1, 0, -1, 1, 0, -1];
        let (tt, tf) = pack_trits(&trits);
        let (pt, pf) = crate::pack_dual_rail(&trits);
        assert_eq!((tt.clone(), tf.clone()), (pt, pf));
        assert_eq!(
            unpack_b4(&tt, &tf, trits.len()),
            [
                B4::N,
                B4::F,
                B4::T,
                B4::T,
                B4::N,
                B4::F,
                B4::T,
                B4::N,
                B4::F
            ]
        );
    }

    #[test]
    fn reference_tables_pin_belnap_kleene_and_classical_boundaries() {
        use B4::{B, F, N, T};
        assert_eq!(reference_b4(B4Op::And, ValueMode::Belnap4, N, B), F);
        assert_eq!(reference_b4(B4Op::Or, ValueMode::Belnap4, N, B), T);
        assert_eq!(reference_b4(B4Op::Xor, ValueMode::Belnap4, B, B), B);
        assert_eq!(reference_b4(B4Op::Equiv, ValueMode::Belnap4, N, B), T);
        assert_eq!(reference_b4(B4Op::Equiv, ValueMode::Belnap4, B, B), B);
        assert_eq!(reference_b4(B4Op::Conflation, ValueMode::Belnap4, N, N), B);
        // K3：B 冲突归一为 N，合法三值闭包不产生 B。
        let three = [N, F, T];
        for a in three {
            for b in three {
                for op in [
                    B4Op::Not,
                    B4Op::And,
                    B4Op::Or,
                    B4Op::Implies,
                    B4Op::Equiv,
                    B4Op::Xor,
                    B4Op::Consensus,
                    B4Op::Gullibility,
                    B4Op::Conflation,
                ] {
                    let out = reference_b4(op, ValueMode::Kleene3, a, b);
                    assert_ne!(out, B, "K3 关闭于 {op:?}({a:?},{b:?})");
                }
            }
        }
        // 经典二值：非 T 一律归 F。
        assert_eq!(reference_b4(B4Op::Not, ValueMode::Classical2, N, N), T);
        assert_eq!(reference_b4(B4Op::And, ValueMode::Classical2, B, T), F);
        let _ = count_b4(&[N, F, T, B]);
        let counts: B4Counts = count_b4(&[N, N, F, T, B]);
        assert_eq!(
            counts,
            B4Counts {
                n: 2,
                f: 1,
                t: 1,
                b: 1
            }
        );
    }

    #[test]
    fn reference_chain_matches_trit_mv_and_rejects_bad_inputs() {
        let c = Chain::new(2).unwrap();
        assert_eq!(
            reference_chain(c, ChainOp::Neg, TNorm::Minimum, 0, 0).unwrap(),
            2
        );
        assert!(reference_chain(c, ChainOp::Residuum, TNorm::Drastic, 1, 1).is_err());
        assert!(reference_chain(c, ChainOp::WeakAnd, TNorm::Minimum, 3, 0).is_err());
        let c4 = Chain::new(3).unwrap();
        assert_eq!(
            reference_chain(c4, ChainOp::TNorm, TNorm::Lukasiewicz, 2, 3).unwrap(),
            2
        );
    }
}
