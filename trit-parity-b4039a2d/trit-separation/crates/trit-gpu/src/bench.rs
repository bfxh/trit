//! 计时与回读的共用小工具（仅 GPU feature）。

pub(crate) mod gpu_ops;
use self::gpu_ops::{compute_pipeline, submit_compute};
use std::time::Instant;
pub(crate) const WARMUPS: usize = 20;
pub(crate) const BATCH: usize = 20;
pub(crate) const SAMPLES: usize = 5;

/// One sample in the repository's units: wall ns / (20 submits * logical MACs).
pub(crate) fn batch_ns_per(device: &wgpu::Device, work: usize, mut submit: impl FnMut()) -> f64 {
    let start = Instant::now();
    for _ in 0..BATCH {
        submit();
    }
    device
        .poll(wgpu::PollType::wait_indefinitely())
        .expect("poll");
    start.elapsed().as_nanos() as f64 / (BATCH as f64 * work as f64)
}

pub(crate) fn median_ns_per(device: &wgpu::Device, work: usize, mut submit: impl FnMut()) -> f64 {
    let mut samples: Vec<_> = (0..SAMPLES)
        .map(|_| batch_ns_per(device, work, &mut submit))
        .collect();
    samples.sort_by(|a, b| a.partial_cmp(b).expect("有限值"));
    samples[samples.len() / 2]
}

pub(crate) fn read_u32s(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    buffer: &wgpu::Buffer,
    count: usize,
) -> Option<Vec<u32>> {
    let staging = device.create_buffer(&wgpu::BufferDescriptor {
        label: None,
        size: (count * 4) as u64,
        usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let mut encoder =
        device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
    encoder.copy_buffer_to_buffer(buffer, 0, &staging, 0, (count * 4) as u64);
    queue.submit([encoder.finish()]);
    let slice = staging.slice(..);
    slice.map_async(wgpu::MapMode::Read, |_| {});
    device
        .poll(wgpu::PollType::wait_indefinitely())
        .expect("poll");
    let mapped = slice.get_mapped_range().expect("map");
    let (chunks, _) = mapped.as_chunks::<4>();
    Some(
        chunks
            .iter()
            .map(|bytes| u32::from_le_bytes([bytes[0], bytes[1], bytes[2], bytes[3]]))
            .collect(),
    )
}

// 与 wgpu 绑定布局相关的共用 helper（从 matmul.rs 迁入，避免单文件超 800 行）。

pub(crate) fn storage(binding: u32) -> wgpu::BindGroupLayoutEntry {
    storage_with(binding, true)
}

pub(crate) fn storage_with(binding: u32, read_only: bool) -> wgpu::BindGroupLayoutEntry {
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

pub(crate) fn uniform(binding: u32) -> wgpu::BindGroupLayoutEntry {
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

/// 变体结果的比对口径。
pub(crate) enum Check<'a> {
    /// 三值整数输出：按补码与期望 i64 逐元素相等。
    Exact(&'a [i64]),
    /// f32 输出：`|got − want| ≤ |want|·1e-3 + 1e-3`。
    F32(&'a [i64]),
}

/// 跑一个内核变体：建 pipeline → 预热 20 次 → 计时 → 读回 → 按 `check` 比对。
///
/// 所有变体（三值 / f32、1D / 2D / split-K 的 3D grid、要不要先清输出）流程一致，
/// 只有 entry point、grid 与比对口径不同；抽到这里去掉十份重复。
///
/// 返回 `(ns/MAC, 是否通过比对)`。
#[allow(clippy::too_many_arguments)]
pub(crate) fn bench_variant(
    device: &wgpu::Device,
    queue: &wgpu::Queue,
    layout: &wgpu::PipelineLayout,
    shader: &wgpu::ShaderModule,
    bind: &wgpu::BindGroup,
    out: &wgpu::Buffer,
    label: &str,
    entry: &str,
    grid: (u32, u32, u32),
    macs: usize,
    elems: usize,
    check: Check<'_>,
    clear: bool,
) -> Option<(f64, bool)> {
    let pipeline = compute_pipeline(device, layout, shader, label, entry);
    let dispatch = || submit_compute(device, queue, &pipeline, bind, out, grid, clear);
    for _ in 0..WARMUPS {
        dispatch();
    }
    device
        .poll(wgpu::PollType::wait_indefinitely())
        .expect("poll");
    let ns_per_mac = median_ns_per(device, macs, dispatch);
    let got = read_u32s(device, queue, out, elems)?;
    let matches = match check {
        Check::Exact(expected) => got
            .iter()
            .zip(expected.iter())
            .all(|(g, e)| i64::from(*g as i32) == *e),
        Check::F32(expected) => got.iter().zip(expected.iter()).all(|(bits, want)| {
            (f32::from_bits(*bits) - *want as f32).abs() <= (*want as f32).abs() * 1e-3 + 1e-3
        }),
    };
    Some((ns_per_mac, matches))
}
