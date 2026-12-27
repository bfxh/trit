use ash::vk;
use std::ffi::CString;
use std::ptr;

pub(crate) const UNIFORM_STRIDE: u64 = 256;

pub(crate) struct Buf {
    pub(crate) dev: ash::Device,
    pub(crate) buf: vk::Buffer,
    pub(crate) mem: vk::DeviceMemory,
    pub(crate) mapped: usize,
    pub(crate) size: u64,
}

impl Buf {
    pub(crate) fn new(
        dev: &ash::Device,
        props: &vk::PhysicalDeviceMemoryProperties,
        size: u64,
        usage: vk::BufferUsageFlags,
        host: bool,
    ) -> Option<Self> {
        let info = vk::BufferCreateInfo::default()
            .size(size)
            .usage(usage)
            .sharing_mode(vk::SharingMode::EXCLUSIVE);
        // SAFETY: dev 来自存活的 wgpu 设备；创建失败返回 None，不保留半成品。
        let buf = unsafe { dev.create_buffer(&info, None) }.ok()?;
        let req = unsafe { dev.get_buffer_memory_requirements(buf) };
        let need = if host {
            vk::MemoryPropertyFlags::HOST_VISIBLE | vk::MemoryPropertyFlags::HOST_COHERENT
        } else {
            vk::MemoryPropertyFlags::DEVICE_LOCAL
        };
        let prefer = if host {
            vk::MemoryPropertyFlags::HOST_CACHED
        } else {
            vk::MemoryPropertyFlags::DEVICE_LOCAL
        };
        let Some(idx) = find_mem(props, req.memory_type_bits, need, prefer) else {
            unsafe { dev.destroy_buffer(buf, None) };
            return None;
        };
        let alloc = vk::MemoryAllocateInfo::default()
            .allocation_size(req.size)
            .memory_type_index(idx);
        let mem = match unsafe { dev.allocate_memory(&alloc, None) } {
            Ok(m) => m,
            Err(_) => {
                unsafe { dev.destroy_buffer(buf, None) };
                return None;
            }
        };
        if unsafe { dev.bind_buffer_memory(buf, mem, 0) }.is_err() {
            unsafe {
                dev.free_memory(mem, None);
                dev.destroy_buffer(buf, None);
            }
            return None;
        }
        let mut mapped = 0usize;
        if host {
            mapped = match unsafe { dev.map_memory(mem, 0, size, vk::MemoryMapFlags::empty()) } {
                Ok(p) => p as usize,
                Err(_) => {
                    unsafe {
                        dev.free_memory(mem, None);
                        dev.destroy_buffer(buf, None);
                    }
                    return None;
                }
            };
        }
        Some(Self {
            dev: dev.clone(),
            buf,
            mem,
            mapped,
            size,
        })
    }

    pub(crate) fn handle(&self) -> vk::Buffer {
        self.buf
    }

    pub(crate) fn zero(&self) {
        // SAFETY: host 映射覆盖 size 字节；仅由本结构写入。
        unsafe { ptr::write_bytes(self.mapped as *mut u8, 0, self.size as usize) };
    }

    pub(crate) fn write_bytes(&self, data: &[u8]) {
        // SAFETY: data 长度不超过缓冲大小（调用方保证 staging/参数尺寸）。
        unsafe { ptr::copy_nonoverlapping(data.as_ptr(), self.mapped as *mut u8, data.len()) };
    }
}

impl Drop for Buf {
    fn drop(&mut self) {
        // SAFETY: 结构独占这些句柄；wgpu 设备在本结构释放期间仍存活。
        unsafe {
            if self.mapped != 0 {
                self.dev.unmap_memory(self.mem);
            }
            self.dev.destroy_buffer(self.buf, None);
            self.dev.free_memory(self.mem, None);
        }
    }
}

pub(crate) struct DescPool {
    pub(crate) dev: ash::Device,
    pub(crate) pool: vk::DescriptorPool,
}

impl Drop for DescPool {
    fn drop(&mut self) {
        // SAFETY: 描述符池由本结构独占，不使用自定义分配器。
        unsafe { self.dev.destroy_descriptor_pool(self.pool, None) };
    }
}
pub(crate) struct CmdPool {
    pub(crate) dev: ash::Device,
    pub(crate) pool: vk::CommandPool,
}

impl Drop for CmdPool {
    fn drop(&mut self) {
        // SAFETY: 命令缓冲已由 fence 等待完成；销毁池会释放命令缓冲。
        unsafe { self.dev.destroy_command_pool(self.pool, None) };
    }
}
pub(crate) struct Fence {
    pub(crate) dev: ash::Device,
    pub(crate) f: vk::Fence,
}

impl Drop for Fence {
    fn drop(&mut self) {
        // SAFETY: fence 不再被队列使用。
        unsafe { self.dev.destroy_fence(self.f, None) };
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Bind {
    pub(crate) buf: vk::Buffer,
    pub(crate) range: u64,
}

pub(crate) struct Pipe {
    pub(crate) dev: ash::Device,
    pub(crate) pipe: vk::Pipeline,
    pub(crate) layout: vk::PipelineLayout,
    pub(crate) dsl: vk::DescriptorSetLayout,
    pub(crate) sets: Vec<vk::DescriptorSet>,
}

impl Drop for Pipe {
    fn drop(&mut self) {
        // SAFETY: 管道、布局与描述符布局均由本结构创建并独占。
        unsafe {
            self.dev.destroy_pipeline(self.pipe, None);
            self.dev.destroy_pipeline_layout(self.layout, None);
            self.dev.destroy_descriptor_set_layout(self.dsl, None);
        }
    }
}

fn find_mem(
    props: &vk::PhysicalDeviceMemoryProperties,
    bits: u32,
    need: vk::MemoryPropertyFlags,
    prefer: vk::MemoryPropertyFlags,
) -> Option<u32> {
    let mut fallback = None;
    for i in 0..props.memory_type_count {
        let mask = 1u32 << i;
        if bits & mask == 0 {
            continue;
        }
        let flags = props.memory_types[i as usize].property_flags;
        if flags.contains(need | prefer) {
            return Some(i);
        }
        if flags.contains(need) {
            fallback.get_or_insert(i);
        }
    }
    fallback
}

fn compile_spv(src: &str, entry: &str) -> Option<Vec<u32>> {
    let module = naga::front::wgsl::parse_str(src).ok()?;
    let info = naga::valid::Validator::new(
        naga::valid::ValidationFlags::all(),
        naga::valid::Capabilities::all(),
    )
    .validate(&module)
    .ok()?;
    let options = naga::back::spv::Options {
        bounds_check_policies: naga::proc::BoundsCheckPolicies {
            index: naga::proc::BoundsCheckPolicy::Restrict,
            buffer: naga::proc::BoundsCheckPolicy::Unchecked,
            image_load: naga::proc::BoundsCheckPolicy::Unchecked,
            binding_array: naga::proc::BoundsCheckPolicy::Unchecked,
        },
        emit_int_div_checks: false,
        zero_initialize_workgroup_memory:
            naga::back::spv::ZeroInitializeWorkgroupMemoryMode::Native,
        ..Default::default()
    };
    let po = naga::back::spv::PipelineOptions {
        shader_stage: naga::ShaderStage::Compute,
        entry_point: entry.to_string(),
    };
    naga::back::spv::write_vec(&module, &info, &options, Some(&po)).ok()
}

impl Pipe {
    pub(crate) fn new(
        dev: &ash::Device,
        pool: vk::DescriptorPool,
        src: &str,
        entry: &str,
        layout_spec: &[(u32, bool)],
        sets_binds: &[Vec<Bind>],
    ) -> Option<Self> {
        let words = compile_spv(src, entry)?;
        // SAFETY: SPIR-V 由 naga 校验并写出，设备存活；模块创建后即销毁不迟于管道。
        let module = unsafe {
            dev.create_shader_module(&vk::ShaderModuleCreateInfo::default().code(&words), None)
        }
        .ok()?;
        let binding_entries: Vec<vk::DescriptorSetLayoutBinding<'_>> = layout_spec
            .iter()
            .map(|(b, uniform)| {
                vk::DescriptorSetLayoutBinding::default()
                    .binding(*b)
                    .descriptor_type(if *uniform {
                        vk::DescriptorType::UNIFORM_BUFFER
                    } else {
                        vk::DescriptorType::STORAGE_BUFFER
                    })
                    .descriptor_count(1)
                    .stage_flags(vk::ShaderStageFlags::COMPUTE)
            })
            .collect();
        let dsl = match unsafe {
            dev.create_descriptor_set_layout(
                &vk::DescriptorSetLayoutCreateInfo::default().bindings(&binding_entries),
                None,
            )
        } {
            Ok(x) => x,
            Err(_) => {
                unsafe { dev.destroy_shader_module(module, None) };
                return None;
            }
        };
        let set_layouts = [dsl];
        let layout = match unsafe {
            dev.create_pipeline_layout(
                &vk::PipelineLayoutCreateInfo::default().set_layouts(&set_layouts),
                None,
            )
        } {
            Ok(x) => x,
            Err(_) => {
                unsafe {
                    dev.destroy_descriptor_set_layout(dsl, None);
                    dev.destroy_shader_module(module, None);
                }
                return None;
            }
        };
        let name = CString::new(entry).ok()?;
        let stage = vk::PipelineShaderStageCreateInfo::default()
            .stage(vk::ShaderStageFlags::COMPUTE)
            .module(module)
            .name(&name);
        let pipe = match unsafe {
            dev.create_compute_pipelines(
                vk::PipelineCache::null(),
                &[vk::ComputePipelineCreateInfo::default()
                    .stage(stage)
                    .layout(layout)],
                None,
            )
        } {
            Ok(mut v) if !v.is_empty() => v.remove(0),
            _ => {
                unsafe {
                    dev.destroy_pipeline_layout(layout, None);
                    dev.destroy_descriptor_set_layout(dsl, None);
                    dev.destroy_shader_module(module, None);
                }
                return None;
            }
        };
        // SAFETY: 管道已链接完成，shader module 可立即销毁。
        unsafe { dev.destroy_shader_module(module, None) };
        let n = sets_binds.len() as u32;
        let layouts = vec![dsl; n as usize];
        let alloc = vk::DescriptorSetAllocateInfo::default()
            .descriptor_pool(pool)
            .set_layouts(&layouts);
        let sets = match unsafe { dev.allocate_descriptor_sets(&alloc) } {
            Ok(s) => s,
            Err(_) => {
                unsafe {
                    dev.destroy_pipeline(pipe, None);
                    dev.destroy_pipeline_layout(layout, None);
                    dev.destroy_descriptor_set_layout(dsl, None);
                }
                return None;
            }
        };
        for (set, binds) in sets.iter().zip(sets_binds) {
            debug_assert_eq!(binds.len(), layout_spec.len());
            let infos: Vec<vk::DescriptorBufferInfo> = binds
                .iter()
                .map(|b| {
                    vk::DescriptorBufferInfo::default()
                        .buffer(b.buf)
                        .offset(0)
                        .range(b.range)
                })
                .collect();
            let writes: Vec<vk::WriteDescriptorSet<'_>> = layout_spec
                .iter()
                .zip(infos.iter())
                .map(|((binding, uniform), info)| {
                    vk::WriteDescriptorSet::default()
                        .dst_set(*set)
                        .dst_binding(*binding)
                        .descriptor_type(if *uniform {
                            vk::DescriptorType::UNIFORM_BUFFER
                        } else {
                            vk::DescriptorType::STORAGE_BUFFER
                        })
                        .buffer_info(std::slice::from_ref(info))
                })
                .collect();
            // SAFETY: set 由上述分配取得，infos 的生命周期覆盖本次调用。
            unsafe { dev.update_descriptor_sets(&writes, &[]) };
        }
        Some(Self {
            dev: dev.clone(),
            pipe,
            layout,
            dsl,
            sets,
        })
    }
}

pub(crate) fn raw_bind(buf: &wgpu::Buffer) -> Option<Bind> {
    // SAFETY: 缓冲由调用方持有至 RawInfer 释放之后；仅取 Vulkan 句柄。
    unsafe {
        let hal = buf.as_hal::<wgpu::hal::api::Vulkan>()?;
        Some(Bind {
            buf: hal.raw_handle(),
            range: buf.size(),
        })
    }
}

pub(crate) fn add_uniform(
    dev: &ash::Device,
    props: &vk::PhysicalDeviceMemoryProperties,
    keep: &mut Vec<Buf>,
    words: &[u32],
) -> Option<Bind> {
    let b = Buf::new(
        dev,
        props,
        UNIFORM_STRIDE,
        vk::BufferUsageFlags::UNIFORM_BUFFER,
        true,
    )?;
    b.zero();
    b.write_bytes(bytemuck::cast_slice(words));
    let bind = Bind {
        buf: b.handle(),
        range: UNIFORM_STRIDE,
    };
    keep.push(b);
    Some(bind)
}

pub(crate) fn barrier(
    dev: &ash::Device,
    cmd: vk::CommandBuffer,
    src_stage: vk::PipelineStageFlags,
    src: vk::AccessFlags,
    dst_stage: vk::PipelineStageFlags,
    dst: vk::AccessFlags,
) {
    let mb = [vk::MemoryBarrier::default()
        .src_access_mask(src)
        .dst_access_mask(dst)];
    // SAFETY: cmd 处于录制状态，且屏障属于当前命令缓冲。
    unsafe {
        dev.cmd_pipeline_barrier(
            cmd,
            src_stage,
            dst_stage,
            vk::DependencyFlags::empty(),
            &mb,
            &[],
            &[],
        );
    }
}

pub(crate) fn dispatch(
    dev: &ash::Device,
    cmd: vk::CommandBuffer,
    p: &Pipe,
    set: usize,
    grid: (u32, u32, u32),
) {
    let set = p.sets[set];
    // SAFETY: 管道、布局、集合均由 RawInfer 持有；cmd 正在录制。
    unsafe {
        dev.cmd_bind_pipeline(cmd, vk::PipelineBindPoint::COMPUTE, p.pipe);
        dev.cmd_bind_descriptor_sets(
            cmd,
            vk::PipelineBindPoint::COMPUTE,
            p.layout,
            0,
            &[set],
            &[],
        );
        dev.cmd_dispatch(cmd, grid.0, grid.1, grid.2);
    }
}

pub(crate) const LN1_L: &[(u32, bool)] = &[
    (0, true),
    (1, false),
    (2, false),
    (3, false),
    (4, false),
    (5, false),
    (6, false),
    (7, false),
];
pub(crate) const QKV_L: &[(u32, bool)] = &[
    (0, false),
    (1, false),
    (2, false),
    (3, false),
    (4, true),
    (5, false),
];
pub(crate) const EPI_L: &[(u32, bool)] = &[
    (0, false),
    (1, false),
    (2, false),
    (3, false),
    (4, true),
    (5, false),
    (6, false),
];
pub(crate) const SMALL_L: &[(u32, bool)] =
    &[(0, true), (1, false), (2, false), (3, false), (4, false)];
