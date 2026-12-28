//! 通用 GPU 设备识别：跨后端枚举、去重、稳定指纹、JSON 与按索引打开。
//!
//! 这是 `trit-parts --list-gpus` 的通用替代：不再只给名字和类型，而是给出
//! `vendor/device`、PCI 总线号、Vulkan `deviceUUID`/`driverUUID`/LUID、驱动信息、
//! 关键计算限额与所有后端别名，并用稳定指纹 `id` 选卡，避免「换了进程/后端索引漂移」。
//!
//! 口径：
//! - `physical` 只列硬件 GPU（排除 CPU/软件渲染），同一物理卡跨后端别名合并；
//! - `adapters` 保留每个 wgpu 后端适配器原样（调试与跨后端对账用）；
//! - `index` 是 `physical` 的规范顺序（独显优先，再按名字/厂商/设备/指纹）；
//! - `id` 优先 PCI 总线号，其次 Vulkan `deviceUUID`，再其次 `vendor:device:slug`，
//!   不依赖枚举顺序。

#![cfg(feature = "gpu")]

use serde_json::{Value, json};

/// 一个后端上的适配器别名。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GpuAdapterEntry {
    /// `vulkan` / `dx12` / `metal` / `gl` / `browser-webgpu` / `other`。
    pub backend: String,
    /// 后端报告的名称。
    pub name: String,
    /// 驱动名。
    pub driver: String,
    /// 驱动信息。
    pub driver_info: String,
}

impl GpuAdapterEntry {
    fn to_json(&self) -> Value {
        json!({
            "backend": self.backend,
            "name": self.name,
            "driver": self.driver,
            "driver_info": self.driver_info,
        })
    }
}

/// 设备级关键限额（给策略/调优器做准入，不重复整个 `wgpu::Limits`）。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct GpuLimits {
    /// 单个缓冲最大字节数。
    pub max_buffer_size: u64,
    /// 单个 storage buffer 绑定最大字节数。
    pub max_storage_buffer_binding_size: u64,
    /// 每个 compute workgroup 可用共享内存字节数。
    pub max_compute_workgroup_storage_size: u32,
    /// 每个 compute workgroup 最大调用数。
    pub max_compute_invocations_per_workgroup: u32,
    /// 每个维度最大 workgroup 数。
    pub max_compute_workgroups_per_dimension: u32,
    /// 最大 bind group 数。
    pub max_bind_groups: u32,
}

impl GpuLimits {
    fn from_wgpu(l: &wgpu::Limits) -> Self {
        Self {
            max_buffer_size: l.max_buffer_size,
            max_storage_buffer_binding_size: l.max_storage_buffer_binding_size,
            max_compute_workgroup_storage_size: l.max_compute_workgroup_storage_size,
            max_compute_invocations_per_workgroup: l.max_compute_invocations_per_workgroup,
            max_compute_workgroups_per_dimension: l.max_compute_workgroups_per_dimension,
            max_bind_groups: l.max_bind_groups,
        }
    }

    fn to_json(self) -> Value {
        json!({
            "max_buffer_size": self.max_buffer_size,
            "max_storage_buffer_binding_size": self.max_storage_buffer_binding_size,
            "max_compute_workgroup_storage_size": self.max_compute_workgroup_storage_size,
            "max_compute_invocations_per_workgroup": self.max_compute_invocations_per_workgroup,
            "max_compute_workgroups_per_dimension": self.max_compute_workgroups_per_dimension,
            "max_bind_groups": self.max_bind_groups,
        })
    }
}

/// 一个可识别的 GPU 设备（物理卡或单个后端适配器）。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GpuDevice {
    /// 规范索引：在 `physical` 表中即选卡索引；在 `adapters` 表中是原始适配器序号。
    pub index: usize,
    /// 稳定指纹：`pci:<bus>` / `uuid:<hex>` / `vg:<vendor>:<device>:<slug>` / `name:<slug>`。
    pub id: String,
    /// 适配器名称。
    pub name: String,
    /// 后端报告的 vendor ID（Vulkan 下通常含 PCI vendor ID 于低 16 位）。
    pub vendor_id: u32,
    /// 常见厂商名（NVIDIA / AMD / Intel / Apple / Qualcomm / ARM / Microsoft / Unknown）。
    pub vendor: String,
    /// 后端报告的 device ID。
    pub device_id: u32,
    /// `discrete` / `integrated` / `virtual` / `cpu` / `other`。
    pub device_type: String,
    /// 首选后端（跨后端去重后保留优先级最高者）。
    pub primary_backend: String,
    /// 驱动名。
    pub driver: String,
    /// 驱动信息。
    pub driver_info: String,
    /// PCI 总线号（如 `0000:01:00.0`），空字符串表示后端没给。
    pub pci_bus_id: String,
    /// Vulkan `deviceUUID`（小写十六进制，仅 Vulkan 后端可得）。
    pub device_uuid: Option<String>,
    /// Vulkan `driverUUID`。
    pub driver_uuid: Option<String>,
    /// Windows LUID（小写十六进制）。
    pub luid: Option<String>,
    /// LUID 是否有效。
    pub luid_valid: bool,
    /// 是否独显。
    pub is_discrete: bool,
    /// 是否软件渲染（CPU/Other 或 llvmpipe/WARP 等）。
    pub is_software: bool,
    /// 最小 subgroup 大小。
    pub subgroup_min_size: u32,
    /// 最大 subgroup 大小。
    pub subgroup_max_size: u32,
    /// 所有后端别名（至少一项）。
    pub backends: Vec<GpuAdapterEntry>,
    /// 设备级关键限额。
    pub limits: GpuLimits,
}

impl GpuDevice {
    /// 单设备 JSON。
    pub fn to_json(&self) -> Value {
        json!({
            "index": self.index,
            "id": self.id,
            "name": self.name,
            "vendor_id": self.vendor_id,
            "vendor_id_hex": format!("0x{:04x}", self.vendor_id),
            "vendor": self.vendor,
            "device_id": self.device_id,
            "device_id_hex": format!("0x{:04x}", self.device_id),
            "device_type": self.device_type,
            "primary_backend": self.primary_backend,
            "driver": self.driver,
            "driver_info": self.driver_info,
            "pci_bus_id": self.pci_bus_id,
            "device_uuid": self.device_uuid,
            "driver_uuid": self.driver_uuid,
            "luid": self.luid,
            "luid_valid": self.luid_valid,
            "is_discrete": self.is_discrete,
            "is_software": self.is_software,
            "subgroup_min_size": self.subgroup_min_size,
            "subgroup_max_size": self.subgroup_max_size,
            "backends": self.backends.iter().map(GpuAdapterEntry::to_json).collect::<Vec<_>>(),
            "limits": self.limits.to_json(),
        })
    }
}

/// 一次枚举的完整清单：硬件卡去重表 + 所有后端适配器原样表。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GpuInventory {
    /// 去重后的硬件 GPU，`index` 可直接传给 [`open`]。
    pub physical: Vec<GpuDevice>,
    /// 每个后端适配器（含软件渲染），`index` 是后端枚举序号。
    pub adapters: Vec<GpuDevice>,
}

impl GpuInventory {
    /// 整个清单的 JSON。
    pub fn to_json(&self) -> Value {
        json!({
            "physical": self.physical.iter().map(GpuDevice::to_json).collect::<Vec<_>>(),
            "adapters": self.adapters.iter().map(GpuDevice::to_json).collect::<Vec<_>>(),
        })
    }
}

/// 通过索引打开的 GPU（保留 instance 供 `trit-gpu-raw` 取原生句柄）。
pub struct OpenedGpu {
    /// 创建时使用的 wgpu 实例。
    pub instance: wgpu::Instance,
    /// 选中的适配器。
    pub adapter: wgpu::Adapter,
    /// 已创建的逻辑设备。
    pub device: wgpu::Device,
    /// 默认队列。
    pub queue: wgpu::Queue,
    /// 选中设备的识别信息。
    pub info: GpuDevice,
}

fn backend_name(b: wgpu::Backend) -> &'static str {
    match b {
        wgpu::Backend::Vulkan => "vulkan",
        wgpu::Backend::Dx12 => "dx12",
        wgpu::Backend::Gl => "gl",
        wgpu::Backend::Metal => "metal",
        wgpu::Backend::BrowserWebGpu => "browser-webgpu",
        _ => "other",
    }
}

fn backend_rank(b: wgpu::Backend) -> u8 {
    match b {
        wgpu::Backend::Vulkan => 0,
        wgpu::Backend::Metal => 1,
        wgpu::Backend::Dx12 => 2,
        wgpu::Backend::Gl => 3,
        wgpu::Backend::BrowserWebGpu => 4,
        _ => 5,
    }
}

fn device_type_name(t: wgpu::DeviceType) -> &'static str {
    match t {
        wgpu::DeviceType::DiscreteGpu => "discrete",
        wgpu::DeviceType::IntegratedGpu => "integrated",
        wgpu::DeviceType::VirtualGpu => "virtual",
        wgpu::DeviceType::Cpu => "cpu",
        _ => "other",
    }
}

fn vendor_name(id: u32) -> String {
    match id & 0xffff {
        0x10de => "NVIDIA".into(),
        0x1002 | 0x1022 => "AMD".into(),
        0x8086 => "Intel".into(),
        0x106b => "Apple".into(),
        0x5143 => "Qualcomm".into(),
        0x13b5 => "ARM".into(),
        0x1010 => "Imagination".into(),
        0x1414 => "Microsoft".into(),
        _ => format!("Unknown (0x{id:04x})"),
    }
}

fn slug(name: &str) -> String {
    let mut out = String::new();
    let mut dash = false;
    for ch in name.chars() {
        if ch.is_ascii_alphanumeric() {
            out.push(ch.to_ascii_lowercase());
            dash = false;
        } else if !dash && !out.is_empty() {
            out.push('-');
            dash = true;
        }
    }
    while out.ends_with('-') {
        out.pop();
    }
    if out.is_empty() { "gpu".into() } else { out }
}

fn looks_like_software(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    [
        "llvmpipe",
        "lavapipe",
        "swiftshader",
        "warp",
        "microsoft basic render",
        "software",
    ]
    .iter()
    .any(|needle| lower.contains(needle))
}

fn inspect_adapter(instance: &wgpu::Instance, adapter: &wgpu::Adapter, index: usize) -> GpuDevice {
    let info = adapter.get_info();
    let limits = GpuLimits::from_wgpu(&adapter.limits());
    let raw = if info.backend == wgpu::Backend::Vulkan {
        trit_gpu_raw::query_device_identity(instance, adapter)
    } else {
        None
    };
    let backend = backend_name(info.backend).to_string();
    let name = info.name.clone();
    let driver = info.driver.clone();
    let driver_info = info.driver_info.clone();
    let pci_bus_id = info.device_pci_bus_id.trim().to_ascii_lowercase();
    let device_uuid = raw.as_ref().and_then(|r| r.device_uuid.clone());
    let driver_uuid = raw.as_ref().and_then(|r| r.driver_uuid.clone());
    let luid = raw.as_ref().and_then(|r| r.device_luid.clone());
    let luid_valid = raw.as_ref().is_some_and(|r| r.luid_valid);
    let is_software = matches!(
        info.device_type,
        wgpu::DeviceType::Cpu | wgpu::DeviceType::Other
    ) || looks_like_software(&name);
    let id = if !pci_bus_id.is_empty() {
        format!("pci:{pci_bus_id}")
    } else if let Some(uuid) = &device_uuid {
        format!("uuid:{uuid}")
    } else if info.vendor != 0 || info.device != 0 {
        format!(
            "vg:{:04x}:{:04x}:{}",
            info.vendor & 0xffff,
            info.device & 0xffff,
            slug(&name)
        )
    } else {
        format!("name:{}", slug(&name))
    };
    GpuDevice {
        index,
        id,
        name: name.clone(),
        vendor_id: info.vendor,
        vendor: vendor_name(info.vendor),
        device_id: info.device,
        device_type: device_type_name(info.device_type).to_string(),
        primary_backend: backend.clone(),
        driver: driver.clone(),
        driver_info: driver_info.clone(),
        pci_bus_id,
        device_uuid,
        driver_uuid,
        luid,
        luid_valid,
        is_discrete: info.device_type == wgpu::DeviceType::DiscreteGpu,
        is_software,
        subgroup_min_size: info.subgroup_min_size,
        subgroup_max_size: info.subgroup_max_size,
        backends: vec![GpuAdapterEntry {
            backend,
            name: name.clone(),
            driver,
            driver_info,
        }],
        limits,
    }
}

fn normalize_name(name: &str) -> String {
    name.to_ascii_lowercase()
        .replace("(tm)", "")
        .replace("(r)", "")
        .replace("direct3d12", "")
        .replace("vulkan", "")
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

fn enumerate_bound(instance: &wgpu::Instance) -> Vec<(GpuDevice, wgpu::Adapter)> {
    let mut adapters = pollster::block_on(instance.enumerate_adapters(wgpu::Backends::all()));
    adapters.sort_by_key(|a| {
        let info = a.get_info();
        (
            backend_rank(info.backend),
            info.name.to_ascii_lowercase(),
            info.vendor,
            info.device,
        )
    });
    adapters
        .into_iter()
        .enumerate()
        .map(|(index, adapter)| {
            let device = inspect_adapter(instance, &adapter, index);
            (device, adapter)
        })
        .collect()
}

fn merge_into(entry: &mut GpuDevice, device: GpuDevice) {
    if !entry
        .backends
        .iter()
        .any(|b| b.backend == device.primary_backend)
    {
        entry.backends.extend(device.backends);
    }
    if entry.pci_bus_id.is_empty() && !device.pci_bus_id.is_empty() {
        entry.pci_bus_id = device.pci_bus_id;
    }
    if entry.device_uuid.is_none() {
        entry.device_uuid = device.device_uuid;
    }
    if entry.driver_uuid.is_none() {
        entry.driver_uuid = device.driver_uuid;
    }
    if entry.luid.is_none() {
        entry.luid = device.luid;
        entry.luid_valid = device.luid_valid;
    }
    // PCI 总线号比 UUID/vg 指纹更稳定、更可读；补齐后优先升级 `id`。
    if !entry.pci_bus_id.is_empty() {
        entry.id = format!("pci:{}", entry.pci_bus_id);
    }
}

fn build_physical(devices: &[GpuDevice]) -> (Vec<GpuDevice>, Vec<usize>) {
    let mut physical: Vec<GpuDevice> = Vec::new();
    let mut canonical: Vec<usize> = Vec::new();
    for (bound_index, device) in devices.iter().enumerate() {
        if device.is_software {
            continue;
        }
        let norm = normalize_name(&device.name);
        let exact = physical.iter().position(|entry| {
            entry.id == device.id && (entry.id.starts_with("pci:") || entry.id.starts_with("uuid:"))
        });
        let same_model: Vec<usize> = physical
            .iter()
            .enumerate()
            .filter(|(_, entry)| {
                entry.vendor_id == device.vendor_id
                    && entry.device_id == device.device_id
                    && normalize_name(&entry.name) == norm
            })
            .map(|(i, _)| i)
            .collect();
        let chosen = exact.or_else(|| {
            // 跨后端别名（如 Vulkan 只有 UUID、DX12 只有 PCI）只在「该型号仅一张卡」时自动合并，
            // 避免把同型号多卡按名字误合并。
            if same_model.len() == 1 {
                let pos = same_model[0];
                let disjoint = physical[pos]
                    .backends
                    .iter()
                    .all(|b| b.backend != device.primary_backend);
                disjoint.then_some(pos)
            } else {
                None
            }
        });
        if let Some(pos) = chosen {
            merge_into(&mut physical[pos], device.clone());
        } else {
            physical.push(device.clone());
            canonical.push(bound_index);
        }
    }
    let mut order: Vec<usize> = (0..physical.len()).collect();
    order.sort_by(|&a, &b| {
        let (pa, pb) = (&physical[a], &physical[b]);
        (
            !pa.is_discrete,
            &pa.name,
            pa.vendor_id,
            pa.device_id,
            &pa.id,
        )
            .cmp(&(
                !pb.is_discrete,
                &pb.name,
                pb.vendor_id,
                pb.device_id,
                &pb.id,
            ))
    });
    let mut sorted_physical = Vec::with_capacity(order.len());
    let mut sorted_canonical = Vec::with_capacity(order.len());
    for pos in order {
        let mut entry = physical[pos].clone();
        entry.index = sorted_physical.len();
        sorted_physical.push(entry);
        sorted_canonical.push(canonical[pos]);
    }
    (sorted_physical, sorted_canonical)
}

fn build_inventory(bound: &[(GpuDevice, wgpu::Adapter)]) -> (GpuInventory, Vec<usize>) {
    let devices: Vec<GpuDevice> = bound.iter().map(|(d, _)| d.clone()).collect();
    let (physical, canonical) = build_physical(&devices);
    let mut adapters = devices;
    for (index, entry) in adapters.iter_mut().enumerate() {
        entry.index = index;
    }
    (GpuInventory { physical, adapters }, canonical)
}

/// 枚举所有后端适配器并构造去重后的物理 GPU 清单。
pub fn scan_with_instance(instance: &wgpu::Instance) -> GpuInventory {
    let bound = enumerate_bound(instance);
    build_inventory(&bound).0
}

/// 枚举当前机器的 GPU 清单。
pub fn scan() -> GpuInventory {
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    scan_with_instance(&instance)
}

/// 只返回去重后的物理 GPU 清单。
pub fn physical_devices() -> Vec<GpuDevice> {
    scan().physical
}

/// 按 `physical` 的规范索引打开设备（默认启用适配器全部限额）。
pub fn open_async(index: usize, required_features: wgpu::Features) -> Result<OpenedGpu, String> {
    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    let bound = enumerate_bound(&instance);
    let (inventory, canonical) = build_inventory(&bound);
    let info = inventory.physical.get(index).cloned().ok_or_else(|| {
        let names: Vec<String> = inventory
            .physical
            .iter()
            .map(|d| format!("{}:{}", d.index, d.name))
            .collect();
        format!("GPU index {index} 不存在；可用 physical={names:?}")
    })?;
    let bound_index = *canonical
        .get(index)
        .ok_or_else(|| format!("GPU {index} 没有可用的原生适配器"))?;
    let (_, adapter) = bound
        .into_iter()
        .nth(bound_index)
        .ok_or_else(|| format!("重新枚举后找不到适配器槽位 {bound_index}"))?;
    let limits = adapter.limits();
    let (device, queue) = pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor {
        label: Some("trit-gpu-device-id"),
        required_features,
        required_limits: limits,
        ..Default::default()
    }))
    .map_err(|e| format!("请求设备失败：{e}"))?;
    Ok(OpenedGpu {
        instance,
        adapter,
        device,
        queue,
        info,
    })
}

/// 按规范索引同步打开设备。
pub fn open(index: usize, required_features: wgpu::Features) -> Result<OpenedGpu, String> {
    open_async(index, required_features)
}

#[cfg(test)]
mod tests {
    use super::{
        GpuAdapterEntry, GpuDevice, GpuLimits, build_physical, normalize_name, slug, vendor_name,
    };

    #[test]
    fn vendor_and_slug_are_stable_for_fingerprints() {
        assert_eq!(vendor_name(0x10de), "NVIDIA");
        assert_eq!(vendor_name(0x1002), "AMD");
        assert_eq!(vendor_name(0x1234), "Unknown (0x1234)");
        assert_eq!(
            slug("NVIDIA GeForce RTX 4060 Ti"),
            "nvidia-geforce-rtx-4060-ti"
        );
        assert_eq!(slug("***"), "gpu");
        assert_eq!(
            normalize_name("NVIDIA GeForce (TM) RTX 4060 Ti"),
            "nvidia geforce rtx 4060 ti"
        );
    }

    fn fake(
        name: &str,
        vendor_id: u32,
        device_id: u32,
        backend: &str,
        pci: &str,
        uuid: Option<&str>,
        is_discrete: bool,
    ) -> GpuDevice {
        let id = if !pci.is_empty() {
            format!("pci:{pci}")
        } else if let Some(uuid) = uuid {
            format!("uuid:{uuid}")
        } else {
            format!("vg:{:04x}:{:04x}:{}", vendor_id, device_id, slug(name))
        };
        GpuDevice {
            index: 0,
            id,
            name: name.into(),
            vendor_id,
            vendor: vendor_name(vendor_id),
            device_id,
            device_type: if is_discrete {
                "discrete"
            } else {
                "integrated"
            }
            .into(),
            primary_backend: backend.into(),
            driver: "test".into(),
            driver_info: "1.0".into(),
            pci_bus_id: pci.into(),
            device_uuid: uuid.map(str::to_owned),
            driver_uuid: None,
            luid: None,
            luid_valid: false,
            is_discrete,
            is_software: false,
            subgroup_min_size: 32,
            subgroup_max_size: 32,
            backends: vec![GpuAdapterEntry {
                backend: backend.into(),
                name: name.into(),
                driver: "test".into(),
                driver_info: "1.0".into(),
            }],
            limits: GpuLimits {
                max_buffer_size: 1 << 30,
                max_storage_buffer_binding_size: 1 << 28,
                max_compute_workgroup_storage_size: 16384,
                max_compute_invocations_per_workgroup: 1024,
                max_compute_workgroups_per_dimension: 65535,
                max_bind_groups: 8,
            },
        }
    }

    #[test]
    fn identical_cards_stay_separate_and_cross_backend_aliases_merge_by_pci() {
        let vulkan = |pci: &str, uuid: &str| {
            fake(
                "NVIDIA GeForce RTX 4060 Ti",
                0x10de,
                0x2803,
                "vulkan",
                pci,
                Some(uuid),
                true,
            )
        };
        let dx12 = |pci: &str| {
            fake(
                "NVIDIA GeForce RTX 4060 Ti",
                0x10de,
                0x2803,
                "dx12",
                pci,
                None,
                true,
            )
        };
        let devices = vec![
            vulkan("0000:01:00.0", "aaaa"),
            vulkan("0000:02:00.0", "bbbb"),
            dx12("0000:01:00.0"),
            dx12("0000:02:00.0"),
        ];
        let (physical, _) = build_physical(&devices);
        assert_eq!(physical.len(), 2);
        assert_eq!(physical[0].id, "pci:0000:01:00.0");
        assert_eq!(physical[1].id, "pci:0000:02:00.0");
        assert_eq!(physical[0].backends.len(), 2);
        assert_eq!(physical[1].backends.len(), 2);
        assert_eq!(physical[0].device_uuid.as_deref(), Some("aaaa"));
        assert_eq!(physical[1].device_uuid.as_deref(), Some("bbbb"));
    }

    #[test]
    fn single_intel_card_merges_vulkan_uuid_with_dx12_pci_and_prefers_pci_id() {
        let devices = vec![
            fake(
                "Intel(R) Graphics",
                0x8086,
                0x7d67,
                "vulkan",
                "",
                Some("8680677d"),
                false,
            ),
            fake(
                "Intel(R) Graphics",
                0x8086,
                0x7d67,
                "dx12",
                "0000:00:02.0",
                None,
                false,
            ),
        ];
        let (physical, canonical) = build_physical(&devices);
        assert_eq!(physical.len(), 1);
        assert_eq!(physical[0].id, "pci:0000:00:02.0");
        assert_eq!(physical[0].primary_backend, "vulkan");
        assert_eq!(physical[0].backends.len(), 2);
        assert_eq!(physical[0].device_uuid.as_deref(), Some("8680677d"));
        assert_eq!(canonical, vec![0]);
    }
}
