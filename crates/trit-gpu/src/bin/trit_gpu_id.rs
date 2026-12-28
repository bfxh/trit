//! `trit-gpu-id`：设备识别 CLI（表格 / JSON / --id 稳定指纹 / --open 验证）。
#![cfg(feature = "gpu")]
use trit_gpu::device_id::{self, GpuDevice};

#[rustfmt::skip]
fn print_device(d: &GpuDevice) {
    let uuid = d.ids.device_uuid.as_deref().unwrap_or("-");
    let pci = if d.ids.pci_bus_id.is_empty() { "-" } else { &d.ids.pci_bus_id };
    let flag = if d.is_software { "software" } else if d.is_discrete { "discrete" } else { d.device_type.as_str() };
    let backends: Vec<&str> = d.backends.iter().map(|b| b.backend.as_str()).collect();
    println!(
        "{}: {} | {} | {}:{:04x} | {} | {} | driver={} | pci={} | uuid={} | backends={}",
        d.index, d.name, d.vendor, d.vendor_id & 0xffff, d.device_id & 0xffff, flag,
        d.primary_backend, d.driver, pci, uuid, backends.join(",")
    );
}

#[rustfmt::skip]
fn usage() -> ! {
    eprintln!(
        "用法: trit-gpu-id [--json] [--all] [--quiet|-q] [--id <fingerprint>] [--open [index]]\n\
         \x20 默认列 physical GPU；--all 列所有适配器；--json 输出 JSON；\n\
         \x20 --id 按稳定指纹选卡，--quiet 只打印规范索引；--open 创建 device/queue 验证。"
    );
    std::process::exit(2);
}

#[rustfmt::skip]
fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let (mut json_out, mut all, mut quiet) = (false, false, false);
    let (mut id, mut open): (Option<String>, Option<Option<usize>>) = (None, None);
    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--json" => json_out = true,
            "--all" => all = true,
            "--quiet" | "-q" => quiet = true,
            "--id" => {
                i += 1;
                id = Some(args.get(i).cloned().unwrap_or_else(|| usage()));
            }
            "--open" => {
                let next = args.get(i + 1).and_then(|s| s.parse::<usize>().ok());
                if next.is_some() { i += 1; }
                open = Some(next);
            }
            other => {
                eprintln!("未知参数：{other}");
                usage();
            }
        }
        i += 1;
    }
    let inventory = (id.is_some() || open.is_none() || open == Some(None)).then(device_id::scan);
    let selected = id.as_ref().map(|fid| {
        let hit = inventory.as_ref().and_then(|inv| inv.physical.iter().find(|d| d.id == *fid).cloned());
        hit.unwrap_or_else(|| { eprintln!("找不到稳定指纹为 {fid} 的 physical GPU"); std::process::exit(1); })
    });
    let open_index = match open {
        Some(Some(index)) => Some(index),
        Some(None) => selected.as_ref().map(|d| d.index),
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
                } else if quiet {
                    println!("{}", opened.info.index);
                } else {
                    println!("opened OK:");
                    print_device(&opened.info);
                }
            }
            Err(e) => { eprintln!("打开 GPU {index} 失败：{e}"); std::process::exit(1); }
        }
        return;
    }
    if let Some(d) = selected {
        if json_out {
            println!("{}", serde_json::to_string_pretty(&d.to_json()).expect("json"));
        } else if quiet {
            println!("{}", d.index);
        } else {
            print_device(&d);
        }
        return;
    }
    let inv = inventory.unwrap_or_else(device_id::scan);
    if json_out {
        println!("{}", serde_json::to_string_pretty(&inv.to_json()).expect("json"));
        return;
    }
    let rows = if all { &inv.adapters } else { &inv.physical };
    if rows.is_empty() {
        println!("（没有可用 {}GPU）", if all { "" } else { "硬件 " });
    }
    for d in rows {
        if quiet { println!("{}", d.index); } else { print_device(d); }
    }
}
