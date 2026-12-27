//! 生命周期图驱动的显存别名 arena：纯逻辑规划 + 真机别名复用/绑定验证。
#![cfg(feature = "gpu")]

use trit_gpu::gpu_arena::{
    ARENA_ALIGN, AliasArena, ArenaPlan, TensorSpan, align_up, block_liveness,
};
use trit_gpu::matmul_wf32::Wf32Gpu;

fn read_f32(
    gpu: &Wf32Gpu,
    mut fill: impl FnMut(&mut wgpu::CommandEncoder, &wgpu::Buffer),
) -> Vec<f32> {
    let bytes = 64u64 * 4; // 调用方保证读 64 个 f32（256B 对齐块）
    let staging = gpu.device().create_buffer(&wgpu::BufferDescriptor {
        label: Some("arena-read"),
        size: bytes,
        usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let mut enc = gpu
        .device()
        .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
    fill(&mut enc, &staging);
    gpu.queue().submit([enc.finish()]);
    staging.slice(..).map_async(wgpu::MapMode::Read, |_| {});
    gpu.device()
        .poll(wgpu::PollType::wait_indefinitely())
        .expect("arena poll");
    let view = staging.slice(..).get_mapped_range().expect("arena map");
    let out: Vec<f32> = view
        .as_chunks::<4>()
        .0
        .iter()
        .map(|c| f32::from_le_bytes(*c))
        .collect();
    drop(view);
    staging.unmap();
    out
}

#[test]
fn align_and_span_basics() {
    assert_eq!(align_up(0, 256), 0);
    assert_eq!(align_up(1, 256), 256);
    assert_eq!(align_up(256, 256), 256);
    assert_eq!(align_up(257, 256), 512);
    assert_eq!(ARENA_ALIGN, 256);
    let a = TensorSpan::new("a", 100, 0, 2);
    let b = TensorSpan::new("b", 100, 2, 4);
    let c = TensorSpan::new("c", 100, 3, 5);
    assert_eq!(a.align, ARENA_ALIGN);
    assert!(a.overlaps(&b), "端点共享算重叠");
    assert!(!a.overlaps(&c));
    assert_eq!(TensorSpan::new("d", 8, 0, 0).with_align(0).align, 1);
}

#[test]
fn arena_plan_reuses_dead_slots() {
    let spans = [
        TensorSpan::new("a", 1000, 0, 0),
        TensorSpan::new("b", 1000, 1, 1),
        TensorSpan::new("c", 1000, 1, 1),
    ];
    let plan = ArenaPlan::build(&spans);
    assert!(plan.aliasing_sound());
    assert_eq!(plan.placements.len(), 3);
    assert_eq!(plan.offset_of("a"), Some(0));
    assert_eq!(plan.offset_of("b"), Some(0), "b 复用已死的 a 槽位");
    assert_eq!(
        plan.offset_of("c"),
        Some(1024),
        "b/c 生命周期重叠，必须错开"
    );
    assert_eq!(plan.peak_bytes, 2024);
    assert_eq!(plan.naive_bytes, 3 * 1024);
    assert_eq!(plan.reused_bytes, 1000);
    let saved = plan.saved_ratio();
    assert!(saved > 0.34 && saved < 0.35, "saved={saved}");
    assert_eq!(plan.placement("b").unwrap().bytes, 1000);
    assert!(plan.placement("nope").is_none());
    // 重叠生命周期如果硬塞到同一 offset，健全性检查必须报错。
    let mut bad = plan.clone();
    let idc = bad.placements.iter().position(|p| p.name == "c").unwrap();
    bad.placements[idc].offset = 0;
    assert!(!bad.aliasing_sound());
}

#[test]
fn block_liveness_plan_is_sound_and_saves_memory() {
    let spans = block_liveness(4, 8, 32, 64, 2);
    assert_eq!(spans.len(), 19);
    let names: Vec<&str> = spans.iter().map(|s| s.name.as_str()).collect();
    for want in [
        "ln1_y", "q", "k", "v", "attn_s", "attn_p", "d_attn_s", "dw_tmp",
    ] {
        assert!(names.contains(&want), "缺张量 {want}");
    }
    let plan = ArenaPlan::build(&spans);
    assert!(plan.aliasing_sound(), "规划不健全");
    assert_eq!(plan.placements.len(), spans.len());
    assert!(plan.peak_bytes <= plan.naive_bytes);
    assert!(plan.peak_bytes > 0);
    assert!(
        plan.saved_ratio() > 0.3,
        "block_liveness 应能复用大块中间量：peak={} naive={} saved={}",
        plan.peak_bytes,
        plan.naive_bytes,
        plan.saved_ratio()
    );
    // 每个落位都保留原生命周期。
    for s in &spans {
        let p = plan.placement(&s.name).unwrap();
        assert_eq!((p.born, p.last, p.bytes), (s.born, s.last, s.bytes));
        assert_eq!(p.offset % ARENA_ALIGN, 0);
        assert!(p.end() <= plan.peak_bytes);
    }
    // 空输入不炸。
    let empty = ArenaPlan::build(&[]);
    assert!(empty.aliasing_sound());
    assert_eq!(empty.saved_ratio(), 0.0);
}

#[test]
fn alias_arena_writes_reuses_and_binds_on_device() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("无 GPU adapter，跳过");
        return;
    };
    let f32s = 64usize; // 256B 一块
    let spans = [
        TensorSpan::new("x", (f32s * 4) as u64, 0, 0),
        TensorSpan::new("y", (f32s * 4) as u64, 1, 1),
        TensorSpan::new("z", (f32s * 4) as u64, 2, 3),
    ];
    let plan = ArenaPlan::build(&spans);
    assert!(plan.aliasing_sound());
    let arena = AliasArena::new(&gpu, plan, "test-arena");
    assert_eq!(arena.size(), arena.plan().peak_bytes.max(ARENA_ALIGN));
    let x: Vec<f32> = (0..f32s).map(|i| i as f32).collect();
    let y: Vec<f32> = (0..f32s).map(|i| 1000.0 + i as f32).collect();
    arena.write_f32("x", &x);
    let got_x = read_f32(&gpu, |enc, st| arena.copy_to(enc, "x", st));
    assert_eq!(&got_x[..], &x[..]);
    // y 与 x 生命周期不重叠 → 复用同一块显存；写 y 覆盖 x 的字节。
    assert_eq!(
        arena.plan().offset_of("x"),
        arena.plan().offset_of("y"),
        "x/y 应共享 offset"
    );
    arena.write_f32("y", &y);
    let got_y = read_f32(&gpu, |enc, st| arena.copy_to(enc, "y", st));
    assert_eq!(&got_y[..], &y[..]);
    assert!(arena.binding("z").is_some());
    assert!(arena.binding("missing").is_none());
    assert!(arena.slice("missing").is_none());
    assert!(arena.slice("z").is_some());

    // 用 arena.binding("z") 直接进 bind group 跑 compute，验证 offset 对齐的真机可用性。
    let z: Vec<f32> = (0..f32s).map(|i| i as f32 * 0.5).collect();
    arena.write_f32("z", &z);
    let module = gpu
        .device()
        .create_shader_module(wgpu::ShaderModuleDescriptor {
            label: Some("arena-scale"),
            source: wgpu::ShaderSource::Wgsl(
                "@group(0) @binding(0) var<storage, read_write> t: array<f32>;\n\
             @compute @workgroup_size(64)\n\
             fn main(@builtin(global_invocation_id) g: vec3<u32>) {\n\
                 if (g.x < 64u) { t[g.x] = t[g.x] * 2.0 + 5.0; }\n\
             }\n"
                .into(),
            ),
        });
    let pipe = gpu
        .device()
        .create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("arena-scale"),
            layout: None,
            module: &module,
            entry_point: Some("main"),
            compilation_options: Default::default(),
            cache: None,
        });
    let bind = gpu.device().create_bind_group(&wgpu::BindGroupDescriptor {
        label: Some("arena-scale"),
        layout: &pipe.get_bind_group_layout(0),
        entries: &[wgpu::BindGroupEntry {
            binding: 0,
            resource: arena.binding("z").expect("z 绑定"),
        }],
    });
    let mut enc = gpu
        .device()
        .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
    {
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(&pipe);
        pass.set_bind_group(0, &bind, &[]);
        pass.dispatch_workgroups(1, 1, 1);
    }
    gpu.queue().submit([enc.finish()]);
    let got_z = read_f32(&gpu, |enc, st| arena.copy_to(enc, "z", st));
    for (i, (g, w)) in got_z.iter().zip(&z).enumerate() {
        let want = w * 2.0 + 5.0;
        assert!((g - want).abs() <= 1e-4, "z[{i}] got={g} want={want}");
    }
}
