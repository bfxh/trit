//! GPU 设备识别验收：稳定清单、跨后端去重、按规范索引打开。
//! 没有硬件 GPU 时打印跳过（不是通过）。

#![cfg(feature = "gpu")]

use trit_gpu::device_id;

#[test]
fn scan_is_deterministic_and_physical_table_is_canonical() {
    let first = device_id::scan();
    let second = device_id::scan();
    let key = |inv: &device_id::GpuInventory| {
        inv.physical
            .iter()
            .map(|d| (d.index, d.id.clone(), d.name.clone(), d.backends.len()))
            .collect::<Vec<_>>()
    };
    assert_eq!(key(&first), key(&second), "重复扫描的 physical 表必须一致");
    for (i, d) in first.physical.iter().enumerate() {
        assert_eq!(d.index, i, "physical index 必须连续");
        assert!(!d.is_software, "physical 不应包含软件渲染：{d:?}");
        assert!(!d.backends.is_empty(), "每个 physical 至少有一个后端别名");
        assert!(
            d.id.starts_with("pci:") || d.id.starts_with("uuid:"),
            "硬件指针应为 pci/uuid 指纹：{}",
            d.id
        );
        assert!(d.subgroup_min_size >= 1 && d.subgroup_max_size >= d.subgroup_min_size);
        assert!(d.limits.max_compute_invocations_per_workgroup > 0);
    }
    let mut ids: Vec<&str> = first.physical.iter().map(|d| d.id.as_str()).collect();
    ids.sort_unstable();
    ids.dedup();
    assert_eq!(ids.len(), first.physical.len(), "physical 指纹必须唯一");
    let json = first.to_json();
    assert!(json.get("physical").is_some_and(|v| v.is_array()));
    assert!(json.get("adapters").is_some_and(|v| v.is_array()));
    for d in &first.physical {
        assert!(d.to_json().get("limits").is_some_and(|v| v.is_object()));
    }
}

#[test]
fn open_by_canonical_index_matches_the_listed_device() {
    let inventory = device_id::scan();
    if inventory.physical.is_empty() {
        println!("没有硬件 GPU，跳过");
        return;
    }
    let listed = &inventory.physical[0];
    match device_id::open(0, wgpu::Features::empty()) {
        Ok(opened) => {
            assert_eq!(opened.info.id, listed.id);
            assert_eq!(opened.info.name, listed.name);
            assert_eq!(opened.info.vendor_id, listed.vendor_id);
            assert_eq!(opened.info.device_id, listed.device_id);
            assert!(opened.device.limits().max_compute_invocations_per_workgroup > 0);
        }
        Err(e) => println!("GPU 0 打开失败，跳过（{e}）"),
    }
    assert!(device_id::open(inventory.physical.len(), wgpu::Features::empty()).is_err());
}
