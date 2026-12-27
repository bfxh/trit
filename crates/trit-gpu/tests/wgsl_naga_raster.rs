//! 光栅化 sampler/raster WGSL 的 Naga 校验（从 wgsl_naga_all.rs 拆出，控制在模块行数上限内）。

use naga::ir::ShaderStage;
use naga::valid::Capabilities;

#[test]
fn sampler_raster_wgsl_validates_without_gpu() {
    let source = concat!(
        include_str!("../src/sampler_common.wgsl"),
        "\n",
        include_str!("../src/raster_entry.wgsl")
    );
    let module = naga::front::wgsl::parse_str(source).expect("raster 入口必须能被 Naga 解析");
    naga::valid::Validator::new(naga::valid::ValidationFlags::all(), Capabilities::empty())
        .validate(&module)
        .expect("raster 入口必须通过 Naga 校验");
    assert_eq!(
        module.entry_points.len(),
        2,
        "raster 模块应只有 vs_main / fs_main 两个入口"
    );
    for (name, stage) in [
        ("vs_main", ShaderStage::Vertex),
        ("fs_main", ShaderStage::Fragment),
    ] {
        let ep = module
            .entry_points
            .iter()
            .find(|ep| ep.name == name)
            .unwrap_or_else(|| panic!("找不到光栅化入口 {name}"));
        assert_eq!(ep.stage, stage, "光栅化入口 {name} 的阶段不符");
    }
}
