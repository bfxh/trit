//! GpuDevice 的原生身份与 subgroup 子结构：把职责面压在 16 个 pub 字段以内。

/// 原生 Vulkan / PCI / Windows LUID 身份字段。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GpuDeviceIds {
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
}

/// 最小/最大 subgroup 大小。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct GpuSubgroup {
    pub min_size: u32,
    pub max_size: u32,
}
