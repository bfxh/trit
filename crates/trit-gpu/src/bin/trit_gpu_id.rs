//! `trit-gpu-id`：GPU 设备识别 CLI（文本表 / JSON / 按规范索引打开验证）。
//!
//! 用法：
//! ```text
//! trit-gpu-id                  # 物理 GPU 表
//! trit-gpu-id --all            # 所有后端适配器（含软件渲染）
//! trit-gpu-id --json           # 完整清单 JSON（physical + adapters）
//! trit-gpu-id --open 0         # 按 physical 索引真正创建 device/queue 并打印选中信息
//! ```

#![cfg(feature = "gpu")]

use trit_gpu::device_id::{self, GpuDevice};

fn print_device(d: &GpuDevice) {
    let uuid = d.device_uuid.as_deref().unwrap_or("-");
    let pci = if d.pci_bus_id.is_empty() {
        "-"
    } else {
        &d.pci_bus_id
    };
    let flag = if d.is_software {
        "software"
    } else if d.is_discrete {
        "discrete"
    } else {
        d.device_type.as_str()
    };
    let backends: Vec<&str> = d.backends.iter().map(|b| b.backend.as_str()).collect();
    println!(
        "{}: {} | {} | {}:{:04x} | {} | {} | driver={} | pci={} | uuid={} | backends={}",
        d.index,
        d.name,
        d.vendor,
        d.vendor_id & 0xffff,
        d.device_id & 0xffff,
        flag,
        d.primary_backend,
        d.driver,
        pci,
        uuid,
        backends.join(",")
    );
}

fn usage() -> ! {
    eprintln!(
        "用法: trit-gpu-id [--json] [--all] [--open <index>]\n\
         \x20 默认列 physical GPU；--all 列所有后端适配器（含软件渲染）；\n\
         \x20 --json 输出完整清单 JSON；--open N 按 physical 索引创建 device/queue 验证选卡。"
    );
    std::process::exit(2);
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let json_out = args.iter().any(|a| a == "--json");
    let all = args.iter().any(|a| a == "--all");
    let open_index = match args.iter().position(|a| a == "--open") {
        Some(i) => {
            let Some(value) = args.get(i + 1).and_then(|s| s.parse::<usize>().ok()) else {
                usage();
            };
            Some(value)
        }
        None => None,
    };

    if let Some(index) = open_index {
        match device_id::open(index, wgpu::Features::empty()) {
            Ok(opened) => {
                if json_out {
                    let value = serde_json::json!({
                        "opened": true,
                        "device": opened.info.to_json(),
                        "limits": {
                            "max_buffer_size": opened.device.limits().max_buffer_size,
                            "max_compute_workgroup_storage_size": opened.device.limits().max_compute_workgroup_storage_size,
                        },
                    });
                    println!("{}", serde_json::to_string_pretty(&value).expect("json"));
                } else {
                    println!("opened OK:");
                    print_device(&opened.info);
                }
            }
            Err(e) => {
                eprintln!("打开 GPU {index} 失败：{e}");
                std::process::exit(1);
            }
        }
        return;
    }

    let inventory = device_id::scan();
    if json_out {
        let value = inventory.to_json();
        println!("{}", serde_json::to_string_pretty(&value).expect("json"));
        return;
    }
    let rows = if all {
        &inventory.adapters
    } else {
        &inventory.physical
    };
    if rows.is_empty() {
        println!("（没有可用 {}GPU）", if all { "" } else { "硬件 " });
        return;
    }
    for d in rows {
        print_device(d);
    }
}
