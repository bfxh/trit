//! GPU 三值穷举原型：一个 GPU 线程对应一个三进制赋值。
//!
//! 这不是替代全部测试，而是验证“纯测试向量可以精确地按线程铺到 GPU 上”：
//! - 12 个三值变量，`3^12 = 531_441` 个赋值，一个线程一个赋值；
//! - 表达式编译为 postfix bytecode，WGSL 用固定栈解释；
//! - CPU 端用 `trit_eval::truth_table` 全量求值，逐例 bit-exact 对拍；
//! - 同时用 `trit_count::oracle::count_exhaustive` 校验计数。
//!
//! 运行：
//! `cargo run -p trit-count --features gpu --example gpu_exhaustive --release`

use std::collections::{HashMap, HashSet};
use std::time::Instant;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::bits::TruthTable;
use trit_core::parser::Parser;
use trit_core::value::Ternary;
use trit_count::oracle::count_exhaustive;
use trit_eval::truth_table;
use trit_fuzz::SeedRng;
use trit_fuzz::corpus::random_expr;

const WORKGROUP: u32 = 64;
const MAX_VARS: usize = 12;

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

fn compile(expr: &Expr, vars: &HashMap<String, u32>, out: &mut Vec<u32>) {
    match expr {
        Expr::Const(v) => out.push(encode(Op::Const(*v))),
        Expr::Var(name) => out.push(encode(Op::Var(vars[name]))),
        Expr::Not(a) => {
            compile(a, vars, out);
            out.push(encode(Op::Not));
        }
        Expr::And(a, b) => {
            compile(a, vars, out);
            compile(b, vars, out);
            out.push(encode(Op::And));
        }
        Expr::Or(a, b) => {
            compile(a, vars, out);
            compile(b, vars, out);
            out.push(encode(Op::Or));
        }
        Expr::Xor(a, b) => {
            compile(a, vars, out);
            compile(b, vars, out);
            out.push(encode(Op::Add));
        }
        Expr::Implies(a, b) => {
            compile(a, vars, out);
            compile(b, vars, out);
            out.push(encode(Op::Implies));
        }
        Expr::Equiv(a, b) => {
            compile(a, vars, out);
            compile(b, vars, out);
            out.push(encode(Op::Equiv));
        }
    }
}

fn ternary_code(v: Ternary) -> i32 {
    match v {
        Ternary::False => -1,
        Ternary::Unknown => 0,
        Ternary::True => 1,
    }
}

fn alg_code(alg: Algebra) -> u32 {
    match alg {
        Algebra::Kleene => 0,
        Algebra::Lukasiewicz => 1,
        Algebra::Bochvar => 2,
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
    eprintln!("GPU adapter: {}", adapter.get_info().name);
    let limits = adapter.limits();
    let (device, queue) = adapter
        .request_device(&wgpu::DeviceDescriptor {
            required_limits: limits,
            ..Default::default()
        })
        .await
        .ok()?;

    let shader = device.create_shader_module(wgpu::ShaderModuleDescriptor {
        label: Some("gpu-exhaustive-wgsl"),
        source: wgpu::ShaderSource::Wgsl(KERNEL.into()),
    });
    let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
        label: Some("gpu-exhaustive-layout"),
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
        label: Some("gpu-exhaustive-pipeline-layout"),
        bind_group_layouts: &[Some(&layout)],
        immediate_size: 0,
    });
    let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
        label: Some("gpu-exhaustive-pipeline"),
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

fn run_gpu(gpu: &Gpu, instr: &[u32], n_vars: u32, n_cases: u32, alg: Algebra) -> Vec<i32> {
    use wgpu::util::DeviceExt;

    let device = &gpu.device;
    let queue = &gpu.queue;
    let pipeline = &gpu.pipeline;
    let layout = &gpu.layout;

    let params = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
        label: Some("gpu-exhaustive-params"),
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
        label: Some("gpu-exhaustive-instr"),
        contents: bytemuck::cast_slice(instr),
        usage: wgpu::BufferUsages::STORAGE,
    });
    let out = device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("gpu-exhaustive-out"),
        size: (n_cases as usize * 4) as u64,
        usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC,
        mapped_at_creation: false,
    });
    let bind = device.create_bind_group(&wgpu::BindGroupDescriptor {
        label: Some("gpu-exhaustive-bind"),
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
        label: Some("gpu-exhaustive-staging"),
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

fn count_value(values: &[i32], target: i32) -> usize {
    values.iter().filter(|v| **v == target).count()
}

fn expand_values(table: &TruthTable, declared: &[String], n_cases: usize) -> Vec<i32> {
    let used = &table.variables;
    let mut pos_in_used = vec![None; declared.len()];
    for (i, name) in declared.iter().enumerate() {
        pos_in_used[i] = used.iter().position(|used_name| used_name == name);
    }
    let powers: Vec<usize> = (0..used.len()).map(|i| 3usize.pow(i as u32)).collect();
    (0..n_cases)
        .map(|gid| {
            let mut x = gid;
            let mut index = 0usize;
            for used_index in &pos_in_used {
                let digit = x % 3;
                x /= 3;
                if let Some(used_index) = used_index {
                    index += digit * powers[*used_index];
                }
            }
            ternary_code(table.values[index])
        })
        .collect()
}

fn verify_case(
    gpu: &Gpu,
    label: &str,
    expr: &Expr,
    declared: &[String],
    binary: &HashSet<String>,
    alg: Algebra,
    target: Ternary,
) {
    let used = expr.variables();
    let start_cpu = Instant::now();
    let table = truth_table(expr, alg).expect("truth table");
    assert_eq!(
        table.variables, used,
        "{label}: truth table variable order must match expression variables"
    );
    let n_cases = 3usize.pow(declared.len() as u32);
    assert_eq!(
        table.values.len(),
        3usize.pow(used.len() as u32),
        "{label}: truth table row count"
    );
    let cpu_values = expand_values(&table, declared, n_cases);
    let cpu_ms = start_cpu.elapsed().as_secs_f64() * 1000.0;

    let var_index: HashMap<String, u32> = declared
        .iter()
        .enumerate()
        .map(|(i, name)| (name.clone(), i as u32))
        .collect();
    let mut bytecode = Vec::new();
    compile(expr, &var_index, &mut bytecode);

    let start_gpu = Instant::now();
    let gpu_values = run_gpu(gpu, &bytecode, declared.len() as u32, n_cases as u32, alg);
    let gpu_ms = start_gpu.elapsed().as_secs_f64() * 1000.0;

    let mut mismatches = 0usize;
    for (i, (cpu, gpu)) in cpu_values.iter().zip(gpu_values.iter()).enumerate() {
        if cpu != gpu {
            if mismatches < 4 {
                eprintln!("{label}: MISMATCH row={i} cpu={cpu} gpu={gpu}");
            }
            mismatches += 1;
        }
    }

    let start_oracle = Instant::now();
    let cpu_count = count_exhaustive(expr, declared, binary, alg, target);
    let oracle_ms = start_oracle.elapsed().as_secs_f64() * 1000.0;
    let target_code = ternary_code(target);
    let gpu_count = count_value(&gpu_values, target_code) as u128;
    let table_count = count_value(&cpu_values, target_code) as u128;
    assert_eq!(
        cpu_count, table_count,
        "{label}: exhaustive oracle vs truth table count"
    );
    assert_eq!(
        cpu_count, gpu_count,
        "{label}: exhaustive oracle vs GPU count"
    );

    eprintln!(
        "{label}: used_vars={} cases={n_cases} cpu_truth_table={cpu_ms:.2}ms \
         gpu={gpu_ms:.2}ms oracle={oracle_ms:.2}ms value_mismatches={mismatches} \
         count={cpu_count}",
        used.len()
    );
    assert_eq!(
        mismatches, 0,
        "{label}: GPU values must match CPU truth table"
    );
}

fn main() {
    // 12 个变量必须全部出现在表达式里，保证真值表的行数正好是 3^12。
    let text = "((v0 & v1) | (v2 ^ v3)) => ((v4 <=> v5) & !(v6 | v7)) | \
                (v8 & (v9 | (v10 <=> v11)))";
    let expr = Parser::parse(text).expect("parse");
    let vars = expr.variables();
    assert_eq!(
        vars.len(),
        MAX_VARS,
        "expected exactly {MAX_VARS} vars, got {vars:?}"
    );
    let n_cases = 3usize.pow(MAX_VARS as u32) as u32;
    eprintln!("vars={vars:?} cases={n_cases}");

    let var_index: HashMap<String, u32> = vars
        .iter()
        .enumerate()
        .map(|(i, name)| (name.clone(), i as u32))
        .collect();
    let mut bytecode = Vec::new();
    compile(&expr, &var_index, &mut bytecode);
    eprintln!("bytecode_len={} (stack max 64)", bytecode.len());

    let gpu = pollster::block_on(init_gpu()).expect("GPU init");
    let binary = HashSet::new();

    for alg in Algebra::ALL {
        let start_cpu = Instant::now();
        let table = truth_table(&expr, alg).expect("truth table");
        assert_eq!(
            table.variables, vars,
            "truth table variable order must match GPU mapping"
        );
        assert_eq!(
            table.values.len(),
            n_cases as usize,
            "truth table row count"
        );
        let cpu_values: Vec<i32> = table.values.iter().copied().map(ternary_code).collect();
        let cpu_ms = start_cpu.elapsed().as_secs_f64() * 1000.0;

        let start_gpu = Instant::now();
        let gpu_values = run_gpu(&gpu, &bytecode, MAX_VARS as u32, n_cases, alg);
        let gpu_ms = start_gpu.elapsed().as_secs_f64() * 1000.0;

        let mut mismatches = 0usize;
        for (i, (cpu, gpu)) in cpu_values.iter().zip(gpu_values.iter()).enumerate() {
            if cpu != gpu {
                if mismatches < 8 {
                    let mut x = i as u32;
                    let mut digits = Vec::new();
                    for _ in 0..MAX_VARS {
                        digits.push((x % 3) as i8 - 1);
                        x /= 3;
                    }
                    eprintln!("MISMATCH alg={alg} row={i} digits={digits:?} cpu={cpu} gpu={gpu}");
                }
                mismatches += 1;
            }
        }

        let mut count_mismatches = 0usize;
        let start_oracle = Instant::now();
        for target in [Ternary::False, Ternary::Unknown, Ternary::True] {
            let target_code = ternary_code(target);
            let cpu_count = count_exhaustive(&expr, &vars, &binary, alg, target);
            let gpu_count = count_value(&gpu_values, target_code) as u128;
            let table_count = count_value(&cpu_values, target_code) as u128;
            if cpu_count != table_count || cpu_count != gpu_count {
                eprintln!(
                    "COUNT MISMATCH alg={alg} target={target:?} oracle={cpu_count} \
                     table={table_count} gpu={gpu_count}"
                );
                count_mismatches += 1;
            }
        }
        let oracle_ms = start_oracle.elapsed().as_secs_f64() * 1000.0;

        eprintln!(
            "alg={alg} cases={n_cases} cpu_truth_table={cpu_ms:.2}ms gpu={gpu_ms:.2}ms \
             oracle_3targets={oracle_ms:.2}ms value_mismatches={mismatches} \
             count_mismatches={count_mismatches} counts(false={}, unknown={}, true={})",
            count_value(&cpu_values, -1),
            count_value(&cpu_values, 0),
            count_value(&cpu_values, 1)
        );
        assert_eq!(mismatches, 0, "GPU values must match CPU truth table");
        assert_eq!(count_mismatches, 0, "GPU/oracle counts must match");
    }

    // 复刻 `random_n_twelve_match_exhaustive` 的 9 组随机表达式：
    // 声明 12 个变量，表达式可能只用到其中一部分；未用变量在 GPU/CPU
    // 两侧都按完整 3^12 域展开，计数与逐例值都必须精确相等。
    let declared: Vec<String> = (0..MAX_VARS).map(|i| format!("v{i}")).collect();
    let mut rng = SeedRng::new(0x1234_5678_9ABC_DEF0);
    for alg in Algebra::ALL {
        for target in [Ternary::False, Ternary::True, Ternary::Unknown] {
            let expr = random_expr(&mut rng, &declared, 4);
            let label = format!("random_n_twelve alg={alg} target={target:?}");
            verify_case(&gpu, &label, &expr, &declared, &binary, alg, target);
        }
    }

    eprintln!("GPU exhaustive prototype: all algebras + random_n_twelve bit-exact");
}
