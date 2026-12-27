//! 生命周期图驱动的 GPU 显存别名（arena）。
//!
//! 训练块里的中间量（attention 的 s/p/dp/ds/dv、LN 的 xh/y、FFN 的 relu、dW 暂存…）
//! 生命周期互不重叠：只要按「出生步 → 最后使用步」排序，就可以把后出生的张量放到
//! 已经死掉的张量槽位上。这里给出：
//!
//! - [`TensorSpan`] / [`ArenaPlan`]：输入每个张量的 `(bytes, born, last)`，贪心最佳适配
//!   复用已释放块，得到 `placements`、`peak_bytes` 与相对简单累加 `naive_bytes` 的节省；
//! - [`ArenaPlan::aliasing_sound`]：校验「生命周期重叠的两段绝不在字节区间上相交」；
//! - [`AliasArena`]：真正的 `wgpu::Buffer` 超集缓冲，按 `plan` 里的 offset 切 `BufferSlice`
//!   给 bind group / copy 用（offset 默认 256 字节对齐，满足 wgpu storage 绑定对齐）。
//!
//! 纯逻辑部分不依赖 GPU；真机别名读写验证在 `tests/gpu_arena.rs`。

/// wgpu 默认 `min_storage_buffer_offset_alignment` 是 256。
pub const ARENA_ALIGN: u64 = 256;

/// 把 `v` 向上对齐到 `align`（`align > 0`）。
pub fn align_up(v: u64, align: u64) -> u64 {
    debug_assert!(align > 0);
    v.div_ceil(align) * align
}

/// 一个中间张量的生命周期：`born` 首次写入步，`last` 最后一次读/写步（都含）。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct TensorSpan {
    pub name: String,
    pub bytes: u64,
    pub born: u32,
    pub last: u32,
    pub align: u64,
}

impl TensorSpan {
    pub fn new(name: &str, bytes: u64, born: u32, last: u32) -> Self {
        Self {
            name: name.to_owned(),
            bytes,
            born,
            last,
            align: ARENA_ALIGN,
        }
    }

    pub fn with_align(mut self, align: u64) -> Self {
        self.align = align.max(1);
        self
    }

    /// 两个生命周期是否有交集（含端点）。
    pub fn overlaps(&self, other: &Self) -> bool {
        self.born <= other.last && other.born <= self.last
    }
}

/// 一个张量在 arena 里的落位。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Placement {
    pub name: String,
    pub offset: u64,
    pub bytes: u64,
    pub born: u32,
    pub last: u32,
}

impl Placement {
    pub fn end(&self) -> u64 {
        self.offset + self.bytes
    }

    pub fn overlaps_lifetime(&self, other: &Self) -> bool {
        self.born <= other.last && other.born <= self.last
    }

    pub fn overlaps_bytes(&self, other: &Self) -> bool {
        self.offset < other.end() && other.offset < self.end()
    }
}

/// 别名规划结果。
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct ArenaPlan {
    pub placements: Vec<Placement>,
    /// 复用后的峰值显存（字节）。
    pub peak_bytes: u64,
    /// 不复用（每个张量单独对齐分配）时的总字节。
    pub naive_bytes: u64,
    /// 至少共享过一次 offset 范围的张量字节数（被复用的部分）。
    pub reused_bytes: u64,
}

impl ArenaPlan {
    /// 按出生步排序 + 最佳适配复用已死块。`spans` 里的顺序不影响结果。
    pub fn build(spans: &[TensorSpan]) -> Self {
        let mut order: Vec<&TensorSpan> = spans.iter().collect();
        order.sort_by_key(|s| (s.born, s.last, s.bytes));
        // (offset, size, last) 已分配块；size 是这块区域的总容量。
        let mut blocks: Vec<(u64, u64, u32)> = Vec::new();
        let mut placements = Vec::with_capacity(order.len());
        let mut peak = 0u64;
        let mut naive = 0u64;
        let mut reused = 0u64;
        for s in order {
            let aligned = align_up(s.bytes, s.align);
            naive = naive.saturating_add(aligned);
            // 已死（last < born）且容量够、偏移对齐（偏移本来就是 align 对齐）的最佳适配块。
            let mut best: Option<usize> = None;
            for (i, &(off, size, last)) in blocks.iter().enumerate() {
                let fits = best.is_none_or(|b| blocks[b].1 > size);
                if last < s.born && size >= aligned && off % s.align == 0 && fits {
                    best = Some(i);
                }
            }
            if let Some(i) = best {
                let (off, size, _) = blocks[i];
                blocks[i] = (off, size, s.last);
                reused = reused.saturating_add(s.bytes);
                placements.push(Placement {
                    name: s.name.clone(),
                    offset: off,
                    bytes: s.bytes,
                    born: s.born,
                    last: s.last,
                });
            } else {
                let off = align_up(peak, s.align);
                let end = off + s.bytes;
                peak = peak.max(end);
                blocks.push((off, aligned, s.last));
                placements.push(Placement {
                    name: s.name.clone(),
                    offset: off,
                    bytes: s.bytes,
                    born: s.born,
                    last: s.last,
                });
            }
        }
        placements.sort_by_key(|p| (p.born, p.offset));
        Self {
            placements,
            peak_bytes: peak,
            naive_bytes: naive,
            reused_bytes: reused,
        }
    }

    pub fn offset_of(&self, name: &str) -> Option<u64> {
        self.placements
            .iter()
            .find(|p| p.name == name)
            .map(|p| p.offset)
    }

    pub fn placement(&self, name: &str) -> Option<&Placement> {
        self.placements.iter().find(|p| p.name == name)
    }

    /// 节省比例（0..=1）。
    pub fn saved_ratio(&self) -> f64 {
        if self.naive_bytes == 0 {
            0.0
        } else {
            1.0 - self.peak_bytes as f64 / self.naive_bytes as f64
        }
    }

    /// 健全性校验：任意两个生命周期重叠的张量，字节区间不得相交。
    pub fn aliasing_sound(&self) -> bool {
        for (i, a) in self.placements.iter().enumerate() {
            for b in &self.placements[i + 1..] {
                if a.overlaps_lifetime(b) && a.overlaps_bytes(b) {
                    return false;
                }
            }
        }
        true
    }
}

/// 真正分配显存的 arena：一块大 `wgpu::Buffer`，按 `ArenaPlan` 的 offset 切视图。
pub struct AliasArena<'g> {
    gpu: &'g crate::matmul_wf32::Wf32Gpu,
    buffer: wgpu::Buffer,
    size: u64,
    plan: ArenaPlan,
}

impl<'g> AliasArena<'g> {
    /// 建一块能容纳 `plan.peak_bytes` 的缓冲并记住规划。
    pub fn new(gpu: &'g crate::matmul_wf32::Wf32Gpu, plan: ArenaPlan, label: &str) -> Self {
        let size = plan.peak_bytes.max(ARENA_ALIGN);
        let buffer = gpu.device().create_buffer(&wgpu::BufferDescriptor {
            label: Some(label),
            size,
            usage: wgpu::BufferUsages::STORAGE
                | wgpu::BufferUsages::COPY_DST
                | wgpu::BufferUsages::COPY_SRC,
            mapped_at_creation: false,
        });
        Self {
            gpu,
            buffer,
            size,
            plan,
        }
    }

    pub fn plan(&self) -> &ArenaPlan {
        &self.plan
    }

    pub fn buffer(&self) -> &wgpu::Buffer {
        &self.buffer
    }

    pub fn size(&self) -> u64 {
        self.size
    }

    /// 按张量名取 `BufferSlice`（用于 `as_entire_binding()` 进 bind group）。
    pub fn slice(&self, name: &str) -> Option<wgpu::BufferSlice<'_>> {
        let p = self.plan.placement(name)?;
        Some(self.buffer.slice(p.offset..p.end()))
    }

    /// 按张量名取对齐后的绑定资源；offset/大小必须满足 wgpu 的 storage 绑定对齐。
    pub fn binding<'a>(&'a self, name: &str) -> Option<wgpu::BindingResource<'a>> {
        let slice = self.slice(name)?;
        let binding = wgpu::BufferBinding::try_from(slice).ok()?;
        Some(wgpu::BindingResource::Buffer(binding))
    }

    /// 往某个张量的区域写 f32（写前不做生命周期检查 —— 调用方按 step 顺序用）。
    pub fn write_f32(&self, name: &str, data: &[f32]) {
        let p = self
            .plan
            .placement(name)
            .unwrap_or_else(|| panic!("arena 里没有张量 {name}"));
        assert_eq!(data.len() as u64 * 4, p.bytes, "写入长度与 span 不一致");
        self.gpu
            .queue()
            .write_buffer(&self.buffer, p.offset, bytemuck::cast_slice(data));
    }

    /// 把某个张量的区域拷进调用方给的 staging 缓冲（由测试读回）。
    pub fn copy_to(&self, encoder: &mut wgpu::CommandEncoder, name: &str, dst: &wgpu::Buffer) {
        let p = self.plan.placement(name).expect("arena 里没有该张量");
        encoder.copy_buffer_to_buffer(&self.buffer, p.offset, dst, 0, p.bytes);
    }
}

/// 构造一个真机训练块（`BlockCfg` 的稠密形状）估算用的生命周期表，供测试/基准直接调用。
///
/// 形状：`rows = b*t`，`d`，FFN 宽 `f`，头数 `h`（`dh = d/h`），`seq = t`。
/// 生命周期用简化的步号表示（每步 = 一次内核派发，故意给得保守：`born..=last`）。
pub fn block_liveness(b: usize, t: usize, d: usize, f: usize, h: usize) -> Vec<TensorSpan> {
    let rows = (b * t) as u64;
    let d64 = d as u64;
    let f64 = f as u64;
    let s2 = (b * h * t * t) as u64;
    let f32_bytes = 4u64;
    let mut spans = vec![
        TensorSpan::new("ln1_y", rows * d64 * f32_bytes, 0, 6),
        TensorSpan::new("q", rows * d64 * f32_bytes, 1, 7),
        TensorSpan::new("k", rows * d64 * f32_bytes, 2, 12),
        TensorSpan::new("v", rows * d64 * f32_bytes, 3, 11),
        TensorSpan::new("attn_s", s2 * f32_bytes, 4, 5),
        TensorSpan::new("attn_p", s2 * f32_bytes, 5, 10),
        TensorSpan::new("attn_o", rows * d64 * f32_bytes, 6, 8),
        TensorSpan::new("proj_o", rows * d64 * f32_bytes, 7, 9),
        TensorSpan::new("ln2_y", rows * d64 * f32_bytes, 8, 14),
        TensorSpan::new("ffn_h", rows * f64 * f32_bytes, 9, 11),
        TensorSpan::new("logits", rows * d64 * f32_bytes, 13, 15),
        TensorSpan::new("dy", rows * d64 * f32_bytes, 15, 16),
        TensorSpan::new("d_attn_s", s2 * f32_bytes, 16, 18),
        TensorSpan::new("d_attn_p", s2 * f32_bytes, 17, 19),
        TensorSpan::new("d_q", rows * d64 * f32_bytes, 19, 21),
        TensorSpan::new("d_k", rows * d64 * f32_bytes, 20, 22),
        TensorSpan::new("d_v", rows * d64 * f32_bytes, 20, 22),
        TensorSpan::new("d_ffn_h", rows * f64 * f32_bytes, 16, 17),
        TensorSpan::new("dw_tmp", rows * d64 * f32_bytes, 8, 9),
    ];
    // 排序稳定，便于比较。
    spans.sort_by_key(|s| (s.born, s.last));
    spans
}
