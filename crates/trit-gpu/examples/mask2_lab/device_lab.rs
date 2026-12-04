//! Adapter selection, the target-adapter refusal and the device event line.

use serde_json::json;
use trit_gpu::matmul::mask2::TrialDevice;

pub(super) fn open(
    name: Option<&str>,
    subgroup: bool,
    strict: bool,
) -> Result<TrialDevice, String> {
    let g = if subgroup {
        TrialDevice::open_stripe(name)?
    } else {
        TrialDevice::open(name)?
    };
    let (i, l) = (g.info(), g.limits());
    if strict
        && (i.vendor != 0x10de
            || i.device_type != wgpu::DeviceType::DiscreteGpu
            || i.backend != wgpu::Backend::Vulkan)
    {
        return Err(format!("refusing non-target adapter: {i:?}"));
    }
    println!(
        "{}",
        json!({"event":"device","adapter":i.name,"backend":format!("{:?}",i.backend),"type":format!("{:?}",i.device_type),"vendor":i.vendor,"device":i.device,"pci_bus_id":i.device_pci_bus_id,"driver":i.driver,"driver_info":i.driver_info,"subgroup_range":[i.subgroup_min_size,i.subgroup_max_size],"max_shared_bytes_per_wg":l.max_compute_workgroup_storage_size,"max_invocations_per_wg":l.max_compute_invocations_per_workgroup})
    );
    Ok(g)
}
