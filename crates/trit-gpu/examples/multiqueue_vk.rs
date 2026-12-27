//! 原生 Vulkan 多队列 + timeline semaphore 真机探针/示例（ash 动态加载 vulkan-1.dll）。
//!
//! 绕开 wgpu（只有单 Queue）：直接枚举物理设备与队列族，挑 compute 队列与 transfer
//! 队列，用 naga 把一段 WGSL 编成 SPIR-V，在 compute 队列算 `b = 2a + 1` 后 signal
//! timeline 值 1，transfer 队列 wait 值 1 后把 b 拷到 c 并 signal 值 2，主机 wait 值 2
//! 回读校验。设备缺第二个可用队列/队列族或 timelineSemaphore 特性时打印 skip 正常退出。
#![allow(unsafe_op_in_unsafe_fn)]
use ash::{Device, Entry, Instance, vk};
use std::ffi::{CStr, c_char};

const N: usize = 512;
const WGSL: &str = r#"
@group(0) @binding(0) var<storage, read> a: array<f32>;
@group(0) @binding(1) var<storage, read_write> b: array<f32>;

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
    let i = id.x;
    if (i >= arrayLength(&a)) {
        return;
    }
    b[i] = a[i] * 2.0 + 1.0;
}
"#;

fn compile_wgsl(src: &str) -> Result<Vec<u32>, String> {
    let module = naga::front::wgsl::parse_str(src).map_err(|e| format!("wgsl parse: {e:?}"))?;
    let mut validator = naga::valid::Validator::new(
        naga::valid::ValidationFlags::all(),
        naga::valid::Capabilities::empty(),
    );
    let info = validator
        .validate(&module)
        .map_err(|e| format!("wgsl validate: {e:?}"))?;
    let options = naga::back::spv::Options::default();
    naga::back::spv::write_vec(&module, &info, &options, None)
        .map_err(|e| format!("spv write: {e:?}"))
}

fn dev_name(props: &vk::PhysicalDeviceProperties) -> String {
    let raw = props.device_name.as_ptr() as *const c_char;
    unsafe { CStr::from_ptr(raw) }
        .to_string_lossy()
        .into_owned()
}

struct Buf {
    buf: vk::Buffer,
    mem: vk::DeviceMemory,
    size: vk::DeviceSize,
}

unsafe fn make_buf(
    instance: &Instance,
    device: &Device,
    pd: vk::PhysicalDevice,
    label: &str,
    size: u64,
    usage: vk::BufferUsageFlags,
) -> Result<Buf, String> {
    let info = vk::BufferCreateInfo::default()
        .size(size)
        .usage(usage)
        .sharing_mode(vk::SharingMode::EXCLUSIVE);
    let buf = device
        .create_buffer(&info, None)
        .map_err(|e| format!("{label} buffer: {e:?}"))?;
    let req = device.get_buffer_memory_requirements(buf);
    let mem_props = instance.get_physical_device_memory_properties(pd);
    let want = vk::MemoryPropertyFlags::HOST_VISIBLE | vk::MemoryPropertyFlags::HOST_COHERENT;
    let idx = (0..mem_props.memory_type_count as usize).find(|&i| {
        req.memory_type_bits & (1 << i) != 0
            && mem_props.memory_types[i].property_flags.contains(want)
    });
    let Some(idx) = idx else {
        device.destroy_buffer(buf, None);
        return Err(format!("{label}: 没有 HOST_VISIBLE|HOST_COHERENT 内存类型"));
    };
    let alloc = vk::MemoryAllocateInfo::default()
        .allocation_size(req.size)
        .memory_type_index(idx as u32);
    let mem = device
        .allocate_memory(&alloc, None)
        .map_err(|e| format!("{label} alloc: {e:?}"))?;
    device
        .bind_buffer_memory(buf, mem, 0)
        .map_err(|e| format!("{label} bind: {e:?}"))?;
    Ok(Buf {
        buf,
        mem,
        size: req.size,
    })
}

fn main() {
    if let Err(e) = unsafe { run() } {
        println!("FAIL: {e}");
        std::process::exit(1);
    }
}

unsafe fn run() -> Result<(), String> {
    let entry = match Entry::load() {
        Ok(e) => e,
        Err(e) => {
            println!("skip: 加载 Vulkan 加载器失败: {e:?}");
            return Ok(());
        }
    };
    let app = vk::ApplicationInfo::default()
        .application_name(c"trit-multiqueue")
        .application_version(1)
        .engine_name(c"trit")
        .engine_version(1)
        .api_version(vk::make_api_version(0, 1, 2, 0));
    let instance = entry
        .create_instance(
            &vk::InstanceCreateInfo::default().application_info(&app),
            None,
        )
        .map_err(|e| format!("create_instance: {e:?}"))?;
    let outcome = main_inner(&instance);
    instance.destroy_instance(None);
    outcome
}

unsafe fn main_inner(instance: &Instance) -> Result<(), String> {
    let pds = instance
        .enumerate_physical_devices()
        .map_err(|e| format!("enumerate_physical_devices: {e:?}"))?;
    if pds.is_empty() {
        println!("skip: 没有 Vulkan 物理设备");
        return Ok(());
    }
    let mut best: Option<(vk::PhysicalDevice, String, Vec<vk::QueueFamilyProperties>)> = None;
    for &pd in &pds {
        let props = instance.get_physical_device_properties(pd);
        let name = dev_name(&props);
        let families = instance.get_physical_device_queue_family_properties(pd);
        let mut feat = vk::PhysicalDeviceTimelineSemaphoreFeatures::default();
        let mut f2 = vk::PhysicalDeviceFeatures2::default().push_next(&mut feat);
        instance.get_physical_device_features2(pd, &mut f2);
        let ts = feat.timeline_semaphore != 0;
        let (maj, min, pat) = (
            vk::api_version_major(props.api_version),
            vk::api_version_minor(props.api_version),
            vk::api_version_patch(props.api_version),
        );
        println!(
            "device: {name} | type={:?} | api={maj}.{min}.{pat} | timelineSemaphore={ts} | families={}",
            props.device_type,
            families.len()
        );
        for (i, f) in families.iter().enumerate() {
            println!(
                "  family {i}: queues={} flags={:?}",
                f.queue_count, f.queue_flags
            );
        }
        if ts && best.is_none() {
            best = Some((pd, name, families));
        }
    }
    let Some((pd, name, families)) = best else {
        println!("skip: 没有支持 timelineSemaphore 的物理设备");
        return Ok(());
    };
    let gfx = families.iter().position(|f| {
        f.queue_flags
            .contains(vk::QueueFlags::GRAPHICS | vk::QueueFlags::COMPUTE)
    });
    let comp = families.iter().position(|f| {
        f.queue_flags.contains(vk::QueueFlags::COMPUTE)
            && !f.queue_flags.contains(vk::QueueFlags::GRAPHICS)
    });
    let xfer = families.iter().position(|f| {
        f.queue_flags.contains(vk::QueueFlags::TRANSFER)
            && !f
                .queue_flags
                .contains(vk::QueueFlags::COMPUTE | vk::QueueFlags::GRAPHICS)
    });
    let Some(comp_fam) = comp.or(gfx) else {
        println!("skip: 设备没有 COMPUTE 队列族");
        return Ok(());
    };
    let second = if let Some(t) = xfer {
        Some((t, 0u32))
    } else if let Some(g) = gfx.filter(|&g| g != comp_fam) {
        Some((g, 0u32))
    } else if families[comp_fam].queue_count >= 2 {
        Some((comp_fam, 1u32))
    } else {
        None
    };
    let Some((second_fam, second_idx)) = second else {
        println!(
            "skip: 设备只有一个可用队列 (family {comp_fam} count={})，无法演示多队列",
            families[comp_fam].queue_count
        );
        return Ok(());
    };
    let role_a = if comp.is_some() {
        "专用 COMPUTE"
    } else {
        "GRAPHICS+COMPUTE"
    };
    let role_b = if xfer == Some(second_fam) {
        "专用 TRANSFER"
    } else if comp.is_some() {
        "GRAPHICS+COMPUTE"
    } else {
        "同族第二队列"
    };
    println!(
        "多队列方案: {name} | 队列 A = family {comp_fam} ({role_a}, index 0) | 队列 B = family {second_fam} ({role_b}, index {second_idx})"
    );

    let mut counts: Vec<(u32, u32)> = Vec::new();
    for &(fam, idx) in &[(comp_fam as u32, 0u32), (second_fam as u32, second_idx)] {
        match counts.iter_mut().find(|(f, _)| *f == fam) {
            Some((_, c)) => *c = (*c).max(idx + 1),
            None => counts.push((fam, idx + 1)),
        }
    }
    let prios: Vec<Vec<f32>> = counts
        .iter()
        .map(|(_, c)| vec![1.0f32; *c as usize])
        .collect();
    let qcis: Vec<vk::DeviceQueueCreateInfo> = counts
        .iter()
        .zip(&prios)
        .map(|((fam, _), p)| {
            vk::DeviceQueueCreateInfo::default()
                .queue_family_index(*fam)
                .queue_priorities(p)
        })
        .collect();
    let mut feat = vk::PhysicalDeviceTimelineSemaphoreFeatures::default().timeline_semaphore(true);
    let dci = vk::DeviceCreateInfo {
        queue_create_info_count: qcis.len() as u32,
        p_queue_create_infos: qcis.as_ptr(),
        ..Default::default()
    }
    .push_next(&mut feat);
    let device = instance
        .create_device(pd, &dci, None)
        .map_err(|e| format!("create_device: {e:?}"))?;
    let cleanup = |d: &Device| d.destroy_device(None);
    let qa = device.get_device_queue(comp_fam as u32, 0);
    let qb = device.get_device_queue(second_fam as u32, second_idx);

    let spv = match compile_wgsl(WGSL) {
        Ok(v) => v,
        Err(e) => {
            cleanup(&device);
            return Err(e);
        }
    };
    let module = device
        .create_shader_module(&vk::ShaderModuleCreateInfo::default().code(&spv), None)
        .map_err(|e| format!("create_shader_module: {e:?}"))?;
    let bindings = [
        vk::DescriptorSetLayoutBinding::default()
            .binding(0)
            .descriptor_type(vk::DescriptorType::STORAGE_BUFFER)
            .descriptor_count(1)
            .stage_flags(vk::ShaderStageFlags::COMPUTE),
        vk::DescriptorSetLayoutBinding::default()
            .binding(1)
            .descriptor_type(vk::DescriptorType::STORAGE_BUFFER)
            .descriptor_count(1)
            .stage_flags(vk::ShaderStageFlags::COMPUTE),
    ];
    let dsl = device
        .create_descriptor_set_layout(
            &vk::DescriptorSetLayoutCreateInfo::default().bindings(&bindings),
            None,
        )
        .map_err(|e| format!("create_descriptor_set_layout: {e:?}"))?;
    let pl = device
        .create_pipeline_layout(
            &vk::PipelineLayoutCreateInfo::default().set_layouts(&[dsl]),
            None,
        )
        .map_err(|e| format!("create_pipeline_layout: {e:?}"))?;
    let stage = vk::PipelineShaderStageCreateInfo::default()
        .stage(vk::ShaderStageFlags::COMPUTE)
        .module(module)
        .name(c"main");
    let cpi = vk::ComputePipelineCreateInfo::default()
        .stage(stage)
        .layout(pl);
    let pipe = match device.create_compute_pipelines(vk::PipelineCache::null(), &[cpi], None) {
        Ok(p) => p[0],
        Err((_, r)) => {
            cleanup(&device);
            return Err(format!("create_compute_pipelines: {r:?}"));
        }
    };
    let pool_sizes = [vk::DescriptorPoolSize {
        ty: vk::DescriptorType::STORAGE_BUFFER,
        descriptor_count: 2,
    }];
    let dp = device
        .create_descriptor_pool(
            &vk::DescriptorPoolCreateInfo::default()
                .max_sets(1)
                .pool_sizes(&pool_sizes),
            None,
        )
        .map_err(|e| format!("create_descriptor_pool: {e:?}"))?;
    let dset = device
        .allocate_descriptor_sets(
            &vk::DescriptorSetAllocateInfo::default()
                .descriptor_pool(dp)
                .set_layouts(&[dsl]),
        )
        .map_err(|e| format!("allocate_descriptor_sets: {e:?}"))?[0];

    let usage = vk::BufferUsageFlags::STORAGE_BUFFER
        | vk::BufferUsageFlags::TRANSFER_SRC
        | vk::BufferUsageFlags::TRANSFER_DST;
    let bytes = (N * 4) as u64;
    let a = make_buf(instance, &device, pd, "a", bytes, usage)?;
    let b = make_buf(instance, &device, pd, "b", bytes, usage)?;
    let c = make_buf(instance, &device, pd, "c", bytes, usage)?;
    let ptr = device
        .map_memory(a.mem, 0, a.size, vk::MemoryMapFlags::default())
        .map_err(|e| format!("map a: {e:?}"))? as *mut f32;
    for i in 0..N {
        *ptr.add(i) = i as f32;
    }
    device.unmap_memory(a.mem);

    let infos = [
        vk::DescriptorBufferInfo::default()
            .buffer(a.buf)
            .offset(0)
            .range(vk::WHOLE_SIZE),
        vk::DescriptorBufferInfo::default()
            .buffer(b.buf)
            .offset(0)
            .range(vk::WHOLE_SIZE),
    ];
    let writes = [
        vk::WriteDescriptorSet::default()
            .dst_set(dset)
            .dst_binding(0)
            .descriptor_type(vk::DescriptorType::STORAGE_BUFFER)
            .buffer_info(&infos[0..1]),
        vk::WriteDescriptorSet::default()
            .dst_set(dset)
            .dst_binding(1)
            .descriptor_type(vk::DescriptorType::STORAGE_BUFFER)
            .buffer_info(&infos[1..2]),
    ];
    device.update_descriptor_sets(&writes, &[]);

    let mk_pool = |fam: u32| {
        device.create_command_pool(
            &vk::CommandPoolCreateInfo::default().queue_family_index(fam),
            None,
        )
    };
    let pool_a = mk_pool(comp_fam as u32).map_err(|e| format!("pool_a: {e:?}"))?;
    let pool_b = mk_pool(second_fam as u32).map_err(|e| format!("pool_b: {e:?}"))?;
    let alloc_info = |p| {
        vk::CommandBufferAllocateInfo::default()
            .command_pool(p)
            .level(vk::CommandBufferLevel::PRIMARY)
            .command_buffer_count(1)
    };
    let cb_a = device
        .allocate_command_buffers(&alloc_info(pool_a))
        .map_err(|e| format!("alloc cb_a: {e:?}"))?[0];
    let cb_b = device
        .allocate_command_buffers(&alloc_info(pool_b))
        .map_err(|e| format!("alloc cb_b: {e:?}"))?[0];

    let begin = vk::CommandBufferBeginInfo::default();
    device
        .begin_command_buffer(cb_a, &begin)
        .map_err(|e| format!("begin cb_a: {e:?}"))?;
    device.cmd_bind_pipeline(cb_a, vk::PipelineBindPoint::COMPUTE, pipe);
    device.cmd_bind_descriptor_sets(cb_a, vk::PipelineBindPoint::COMPUTE, pl, 0, &[dset], &[]);
    device.cmd_dispatch(cb_a, N.div_ceil(64) as u32, 1, 1);
    device
        .end_command_buffer(cb_a)
        .map_err(|e| format!("end cb_a: {e:?}"))?;
    device
        .begin_command_buffer(cb_b, &begin)
        .map_err(|e| format!("begin cb_b: {e:?}"))?;
    let copy = vk::BufferCopy::default()
        .src_offset(0)
        .dst_offset(0)
        .size(bytes);
    device.cmd_copy_buffer(cb_b, b.buf, c.buf, &[copy]);
    device
        .end_command_buffer(cb_b)
        .map_err(|e| format!("end cb_b: {e:?}"))?;

    let mut scy = vk::SemaphoreTypeCreateInfo::default()
        .semaphore_type(vk::SemaphoreType::TIMELINE)
        .initial_value(0);
    let sem = device
        .create_semaphore(
            &vk::SemaphoreCreateInfo::default().push_next(&mut scy),
            None,
        )
        .map_err(|e| format!("create_semaphore: {e:?}"))?;

    let one = [1u64];
    let two = [2u64];
    let mut t0 = vk::TimelineSemaphoreSubmitInfo::default().signal_semaphore_values(&one);
    let cbs_a = [cb_a];
    let sems = [sem];
    let s0 = vk::SubmitInfo::default()
        .command_buffers(&cbs_a)
        .signal_semaphores(&sems)
        .push_next(&mut t0);
    device
        .queue_submit(qa, &[s0], vk::Fence::null())
        .map_err(|e| format!("submit A: {e:?}"))?;
    let mut t1 = vk::TimelineSemaphoreSubmitInfo::default()
        .wait_semaphore_values(&one)
        .signal_semaphore_values(&two);
    let cbs_b = [cb_b];
    let stage = [vk::PipelineStageFlags::TRANSFER];
    let s1 = vk::SubmitInfo::default()
        .wait_semaphores(&sems)
        .wait_dst_stage_mask(&stage)
        .command_buffers(&cbs_b)
        .signal_semaphores(&sems)
        .push_next(&mut t1);
    device
        .queue_submit(qb, &[s1], vk::Fence::null())
        .map_err(|e| format!("submit B: {e:?}"))?;

    let wait = vk::SemaphoreWaitInfo::default()
        .semaphores(&sems)
        .values(&two);
    let waited = device.wait_semaphores(&wait, 2_000_000_000);
    let counter = device.get_semaphore_counter_value(sem).unwrap_or(u64::MAX);
    let mut ok = waited.is_ok() && counter == 2;
    let mut max_err = f32::NAN;
    let mut sample = Vec::new();
    if waited.is_ok() {
        let ptr = device
            .map_memory(c.mem, 0, c.size, vk::MemoryMapFlags::default())
            .map_err(|e| format!("map c: {e:?}"))? as *const f32;
        max_err = 0.0;
        for i in 0..N {
            let want = 2.0 * i as f32 + 1.0;
            let got = *ptr.add(i);
            if got != want {
                ok = false;
            }
            max_err = max_err.max((got - want).abs());
        }
        sample = (0..4).map(|i| *ptr.add(i)).collect();
        device.unmap_memory(c.mem);
    }
    let expected: Vec<f32> = (0..4).map(|i| 2.0 * i as f32 + 1.0).collect();
    println!(
        "timeline counter={counter} | wait={:?} | sample={sample:?} | expected={expected:?} | max_err={max_err}",
        waited.err()
    );
    println!(
        "{}",
        if ok {
            "PASS: compute 队列 → timeline 1 → transfer 队列 → timeline 2，回读一致"
        } else {
            "FAIL: 回读不一致或等待失败"
        }
    );

    device.destroy_semaphore(sem, None);
    device.destroy_command_pool(pool_a, None);
    device.destroy_command_pool(pool_b, None);
    device.destroy_pipeline(pipe, None);
    device.destroy_pipeline_layout(pl, None);
    device.destroy_shader_module(module, None);
    device.destroy_descriptor_pool(dp, None);
    device.destroy_descriptor_set_layout(dsl, None);
    for buf in [&a, &b, &c] {
        device.destroy_buffer(buf.buf, None);
        device.free_memory(buf.mem, None);
    }
    cleanup(&device);
    if ok {
        Ok(())
    } else {
        Err("多队列 timeline 校验失败".into())
    }
}
