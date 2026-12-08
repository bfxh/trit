//! Optional GPU exhaustive backend for pure ternary test vectors.
//!
//! Enabled only by the `gpu` feature. One GPU invocation evaluates `3^n`
//! assignments; one thread owns one assignment. The expression is compiled to
//! postfix bytecode and interpreted by a small WGSL stack machine, so the
//! kernel does not need a separate pipeline per operator.
//!
//! The backend is deliberately conservative: it refuses binary variables,
//! constraints and too many variables, and the caller falls back to the CPU
//! oracle. It never samples and never changes the assertion domain.

use std::collections::HashMap;
use std::sync::{Mutex, OnceLock};

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;

/// Smallest variable count worth a GPU round trip for `crosscheck`.
pub const MIN_VARS: usize = 10;
/// Largest variable count this prototype accepts (`3^12 = 531_441` assignments).
pub const MAX_VARS: usize = 12;

const WORKGROUP: u32 = 64;

const KERNEL: &str = r#"
struct Params {
    n_vars: u32,
    n_instr: u32,
    alg: u32,
    n_cases: u32,
    pad0: u32,
    pad1: u32,
    pad2: u32,
    pad3: u32,
};

@group(0) @binding(0) var<uniform> p: Params;
@group(0) @binding(1) var<storage, read> instr: array<u32>;
@group(0) @binding(2) var<storage, read_write> out: array<u32>;

fn not3(a: i32) -> i32 {
    return -a;
}

fn and3(a: i32, b: i32, alg: u32) -> i32 {
    if (alg == 2u) {
        // Bochvar：X 吸收一切
        if (a == 0 || b == 0) { return 0; }
        if (a == 1 && b == 1) { return 1; }
        return -1;
    }
    // Kleene / Łukasiewicz：格序 min，X 是中间元
    if (a == -1 || b == -1) { return -1; }
    if (a == 1 && b == 1) { return 1; }
    return 0;
}

fn or3(a: i32, b: i32, alg: u32) -> i32 {
    if (alg == 2u) {
        if (a == 0 || b == 0) { return 0; }
        if (a == 1 || b == 1) { return 1; }
        return -1;
    }
    if (a == 1 || b == 1) { return 1; }
    if (a == -1 && b == -1) { return -1; }
    return 0;
}

// Łukasiewicz 强加法 min(1, a+b)；Kleene/Bochvar 遇 X 传播 X。
fn add3(a: i32, b: i32, alg: u32) -> i32 {
    if (alg == 1u) {
        // 数值映射为 False=-1, Unknown=0, True=1，但 L3 的“真值”尺度是
        // 0/0.5/1：min(1, a+b) 在 -1/0/1 编码下的阈值是 s >= 0 / s <= -2。
        let s = a + b;
        if (s >= 0) { return 1; }
        if (s <= -2) { return -1; }
        return 0;
    }
    if (a == 0 || b == 0) { return 0; }
    if (a == 1 && b == 1) { return 1; }
    return -1;
}

fn implies3(a: i32, b: i32, alg: u32) -> i32 {
    if (alg == 0u) {
        // Kleene：¬a ∨ b
        return or3(not3(a), b, 0u);
    }
    if (alg == 2u) {
        if (a == 0 || b == 0) { return 0; }
        if (a == 1) { return b; }
        return 1;
    }
    // Łukasiewicz：min(1, 1-a+b)。在 -1/0/1 编码下就是 b-a 的符号：
    // >=0 → True，<=-2 → False，-1 → Unknown。
    let d = b - a;
    if (d >= 0) { return 1; }
    if (d <= -2) { return -1; }
    return 0;
}

fn equiv3(a: i32, b: i32, alg: u32) -> i32 {
    return and3(implies3(a, b, alg), implies3(b, a, alg), alg);
}

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    if (gid.x >= p.n_cases) { return; }

    var vals: array<i32, 32>;
    var x: u32 = gid.x;
    for (var i: u32 = 0u; i < p.n_vars; i = i + 1u) {
        let d = x % 3u;
        // 与 trit-core 的赋值编号一致：0=False, 1=True, 2=Unknown。
        if (d == 0u) { vals[i] = -1; }
        else if (d == 1u) { vals[i] = 1; }
        else { vals[i] = 0; }
        x = x / 3u;
    }

    var st: array<i32, 64>;
    var sp: u32 = 0u;
    for (var pc: u32 = 0u; pc < p.n_instr; pc = pc + 1u) {
        let ins = instr[pc];
        let op = ins & 0xffu;
        let arg = ins >> 8u;
        if (op == 0u) {
            st[sp] = -1;
            sp = sp + 1u;
        } else if (op == 1u) {
            st[sp] = 0;
            sp = sp + 1u;
        } else if (op == 2u) {
            st[sp] = 1;
            sp = sp + 1u;
        } else if (op == 3u) {
            st[sp] = vals[arg];
            sp = sp + 1u;
        } else if (op == 4u) {
            st[sp - 1u] = not3(st[sp - 1u]);
        } else {
            let b = st[sp - 1u];
            let a = st[sp - 2u];
            sp = sp - 1u;
            if (op == 5u) {
                st[sp - 1u] = and3(a, b, p.alg);
            } else if (op == 6u) {
                st[sp - 1u] = or3(a, b, p.alg);
            } else if (op == 7u) {
                st[sp - 1u] = add3(a, b, p.alg);
            } else if (op == 8u) {
                st[sp - 1u] = implies3(a, b, p.alg);
            } else {
                st[sp - 1u] = equiv3(a, b, p.alg);
            }
        }
    }
    out[gid.x] = u32(st[0] + 1);
}
"#;

#[derive(Clone, Copy, PartialEq, Eq)]
enum Op {
    Const(Ternary),
    Var(u32),
    Not,
    And,
    Or,
    Add,
    Implies,
    Equiv,
}

fn encode(op: Op) -> u32 {
    match op {
        Op::Const(Ternary::False) => 0,
        Op::Const(Ternary::Unknown) => 1,
        Op::Const(Ternary::True) => 2,
        Op::Var(i) => 3 | (i << 8),
        Op::Not => 4,
        Op::And => 5,
        Op::Or => 6,
        Op::Add => 7,
        Op::Implies => 8,
        Op::Equiv => 9,
    }
}

fn compile(expr: &Expr, vars: &HashMap<String, u32>, out: &mut Vec<u32>) -> Option<()> {
    match expr {
        Expr::Const(v) => out.push(encode(Op::Const(*v))),
        Expr::Var(name) => {
            let index = *vars.get(name)?;
            out.push(encode(Op::Var(index)));
        }
        Expr::Not(a) => {
            compile(a, vars, out)?;
            out.push(encode(Op::Not));
        }
        Expr::And(a, b) => {
            compile(a, vars, out)?;
            compile(b, vars, out)?;
            out.push(encode(Op::And));
        }
        Expr::Or(a, b) => {
            compile(a, vars, out)?;
            compile(b, vars, out)?;
            out.push(encode(Op::Or));
        }
        Expr::Xor(a, b) => {
            compile(a, vars, out)?;
            compile(b, vars, out)?;
            out.push(encode(Op::Add));
        }
        Expr::Implies(a, b) => {
            compile(a, vars, out)?;
            compile(b, vars, out)?;
            out.push(encode(Op::Implies));
        }
        Expr::Equiv(a, b) => {
            compile(a, vars, out)?;
            compile(b, vars, out)?;
            out.push(encode(Op::Equiv));
        }
    }
    Some(())
}

fn alg_code(alg: Algebra) -> u32 {
    match alg {
        Algebra::Kleene => 0,
        Algebra::Lukasiewicz => 1,
        Algebra::Bochvar => 2,
    }
}

fn ternary_code(v: Ternary) -> i32 {
    match v {
        Ternary::False => -1,
        Ternary::Unknown => 0,
        Ternary::True => 1,
    }
}

struct Gpu {
    device: wgpu::Device,
    queue: wgpu::Queue,
    pipeline: wgpu::ComputePipeline,
    layout: wgpu::BindGroupLayout,
}

async fn init_gpu() -> Option<Gpu> {
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    let adapter = instance
        .request_adapter(&wgpu::RequestAdapterOptions::default())
        .await
        .ok()?;
    let limits = adapter.limits();
    let (device, queue) = adapter
        .request_device(&wgpu::DeviceDescriptor {
            required_limits: limits,
            ..Default::default()
        })
        .await
        .ok()?;

    let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: Some("trit-gpu-exhaustive-wgsl"),
        source: wgpu::ShaderSource::Wgsl(KERNEL.into()),
    });
    let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: Some("trit-gpu-exhaustive-layout"),
        entries: &[
            wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform,
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            },
            wgpu::BindGroupLayoutEntry {
                binding: 1,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Storage { read_only: true },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            },
            wgpu::BindGroupLayoutEntry {
                binding: 2,
                visibility: wgpu::ShaderStages::COMPUTE,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Storage { read_only: false },
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            },
        ],
    });
    let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: Some("trit-gpu-exhaustive-pipeline-layout"),
        bind_group_layouts: &[Some(&layout)],
        immediate_size: 0,
    });
    let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
        label: Some("trit-gpu-exhaustive-pipeline"),
        layout: Some(&pipeline_layout),
        module: &shader,
        entry_point: Some("main"),
        compilation_options: Default::default(),
        cache: None,
    });
    Some(Gpu {
        device,
        queue,
        pipeline,
        layout,
    })
}

fn with_gpu<R>(f: impl FnOnce(&Gpu) -> R) -> Option<R> {
    static GPU: OnceLock<Mutex<Option<Gpu>>> = OnceLock::new();
    let guard = GPU
        .get_or_init(|| Mutex::new(pollster::block_on(init_gpu())))
        .lock()
        .ok()?;
    let gpu = guard.as_ref()?;
    Some(f(gpu))
}

fn run_gpu(gpu: &Gpu, instr: &[u32], n_vars: u32, n_cases: u32, alg: Algebra) -> Vec<i32> {
    use wgpu::util::DeviceExt;

    let device = &gpu.device;
    let queue = &gpu.queue;
    let pipeline = &gpu.pipeline;
    let layout = &gpu.layout;

    let params = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
        label: Some("trit-gpu-exhaustive-params"),
        contents: bytemuck::cast_slice(&[
            n_vars,
            instr.len() as u32,
            alg_code(alg),
            n_cases,
            0,
            0,
            0,
            0,
        ]),
        usage: wgpu::BufferUsages::UNIFORM,
    });
    let instr_buf = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
        label: Some("trit-gpu-exhaustive-instr"),
        contents: bytemuck::cast_slice(instr),
        usage: wgpu::BufferUsages::STORAGE,
    });
    let out = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("trit-gpu-exhaustive-out"),
        size: (n_cases as usize * 4) as u64,
        usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
        mapped_at_creation: false,
    });
    let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
        label: Some("trit-gpu-exhaustive-bind"),
        layout,
        entries: &[
            wgpu::BindGroupEntry {
                binding: 0,
                resource: params.as_entire_binding(),
            },
            wgpu::BindGroupEntry {
                binding: 1,
                resource: instr_buf.as_entire_binding(),
            },
            wgpu::BindGroupEntry {
                binding: 2,
                resource: out.as_entire_binding(),
            },
        ],
    });
    let mut encoder =
        device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
    {
        let mut pass = encoder.begin_compute_pass(&wgpu::ComputePassDescriptor::default());
        pass.set_pipeline(pipeline);
        pass.set_bind_group(0, &bind, &[]);
        pass.dispatch_workgroups(n_cases.div_ceil(WORKGROUP), 1, 1);
    }
    queue.submit([encoder.finish()]);

    let staging = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("trit-gpu-exhaustive-staging"),
        size: (n_cases as usize * 4) as u64,
        usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    });
    let mut copy = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
    copy.copy_buffer_to_buffer(&out, 0, &staging, 0, (n_cases as usize * 4) as u64);
    queue.submit([copy.finish()]);

    let slice = staging.slice(..);
    slice.map_async(wgpu::MapMode::Read, |_| {});
    device
        .poll(wgpu::PollType::wait_indefinitely())
        .expect("poll");
    let mapped = slice.get_mapped_range().expect("map");
    let values = mapped
        .as_chunks::<4>()
        .0
        .iter()
        .map(|b| match u32::from_le_bytes(*b) {
            0 => -1,
            1 => 0,
            2 => 1,
            other => panic!("bad GPU value code {other}"),
        })
        .collect();
    drop(mapped);
    staging.unmap();
    values
}

/// Evaluates every ternary assignment in `vars`, in `trit-core` assignment
/// order. Returns `None` when the shape is unsupported or no GPU is available.
#[must_use]
pub fn evaluate_assignments(expr: &Expr, vars: &[String], alg: Algebra) -> Option<Vec<i32>> {
    if vars.len() > MAX_VARS {
        return None;
    }
    let n_cases = 3usize.pow(vars.len() as u32);
    let n_cases = u32::try_from(n_cases).ok()?;
    let var_index: HashMap<String, u32> = vars
        .iter()
        .enumerate()
        .map(|(i, name)| (name.clone(), i as u32))
        .collect();
    let mut bytecode = Vec::new();
    compile(expr, &var_index, &mut bytecode)?;
    with_gpu(|gpu| run_gpu(gpu, &bytecode, vars.len() as u32, n_cases, alg))
}

/// Counts assignments whose value equals `target` using the GPU backend.
/// Returns `None` when the shape is unsupported or no GPU is available.
#[must_use]
pub fn count_exhaustive(
    expr: &Expr,
    vars: &[String],
    alg: Algebra,
    target: Ternary,
) -> Option<u128> {
    let values = evaluate_assignments(expr, vars, alg)?;
    let code = ternary_code(target);
    Some(values.iter().filter(|value| **value == code).count() as u128)
}
