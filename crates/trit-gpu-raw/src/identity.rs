//! 原生 Vulkan 硬件身份：从 `VkPhysicalDeviceIDProperties` 取设备/驱动 UUID 与 LUID。
//!
//! 这些字段比 `AdapterInfo` 的 `name/vendor/device` 更细：同型号多卡靠 `deviceUUID`
//! 才能区分；跨进程选卡和租约都依赖它。拿不到时返回 `None`，由上层回退到 PCI 总线号
//! 或 `vendor:device` 指纹。

#[cfg(any(windows, target_os = "linux", target_os = "android"))]
use ash::vk;

/// 原生 Vulkan 暴露的硬件身份字段（全零字段在格式化时省略）。
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct RawDeviceIdentity {
    /// `deviceUUID`（16 字节，小写无连字符十六进制）。
    pub device_uuid: Option<String>,
    /// `driverUUID`（16 字节，小写无连字符十六进制）。
    pub driver_uuid: Option<String>,
    /// `deviceLUID`（8 字节，小写无连字符十六进制，仅 Windows 有效）。
    pub device_luid: Option<String>,
    /// `deviceLUIDValid` 原值。
    pub luid_valid: bool,
    /// `deviceNodeMask`。
    pub device_node_mask: u32,
}
#[cfg(any(windows, target_os = "linux", target_os = "android"))]
fn hex(bytes: &[u8]) -> Option<String> {
    if bytes.iter().all(|&b| b == 0) {
        return None;
    }
    let mut out = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        out.push_str(&format!("{b:02x}"));
    }
    Some(out)
}

/// 通过 wgpu 的 Vulkan HAL 句柄查询 `VkPhysicalDeviceIDProperties`。
///
/// 调用方必须保证 `instance`/`adapter` 来自同一个 wgpu 实例且仍存活。
/// 非 Vulkan adapter 或驱动不支持 `VkPhysicalDeviceProperties2` 时返回 `None`。
#[cfg(any(windows, target_os = "linux", target_os = "android"))]
pub fn query_device_identity(
    instance: &wgpu::Instance,
    adapter: &wgpu::Adapter,
) -> Option<RawDeviceIdentity> {
    // SAFETY: wgpu 实例与 adapter 由调用方持有；hal guard 不会越出其生命周期。
    // 只在本次查询中借用 raw physical device，不创建/销毁 Vulkan 对象。
    let dev_guard = unsafe { adapter.as_hal::<wgpu::hal::api::Vulkan>() }?;
    let inst_guard = unsafe { instance.as_hal::<wgpu::hal::api::Vulkan>() }?;
    let physical = dev_guard.raw_physical_device();
    let raw = inst_guard.shared_instance().raw_instance();
    let mut id = vk::PhysicalDeviceIDProperties::default();
    {
        let mut props = vk::PhysicalDeviceProperties2::default().push_next(&mut id);
        // SAFETY: physical 来自同一 raw instance；props 的 p_next 指向栈上 id。
        unsafe { raw.get_physical_device_properties2(physical, &mut props) };
    }
    Some(RawDeviceIdentity {
        device_uuid: hex(&id.device_uuid),
        driver_uuid: hex(&id.driver_uuid),
        device_luid: hex(&id.device_luid),
        luid_valid: id.device_luid_valid != 0,
        device_node_mask: id.device_node_mask,
    })
}

/// 非 Vulkan 平台没有原生设备 UUID。
#[cfg(not(any(windows, target_os = "linux", target_os = "android")))]
pub fn query_device_identity(
    _instance: &wgpu::Instance,
    _adapter: &wgpu::Adapter,
) -> Option<RawDeviceIdentity> {
    None
}

#[cfg(all(test, any(windows, target_os = "linux", target_os = "android")))]
mod tests {
    use super::hex;

    #[test]
    fn zero_uuid_is_omitted_and_bytes_are_lower_hex() {
        assert_eq!(hex(&[0u8; 16]), None);
        assert_eq!(hex(&[0xab, 0x01]), Some("ab01".into()));
    }
}
