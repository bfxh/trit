//! 多值逻辑两份 WGSL 的无 GPU 校验：只跑 Naga 30，不创建 adapter/device。

#[test]
fn multivalue_wgsl_parses_and_validates_with_naga_without_gpu() {
    for (name, source) in [
        ("b4.wgsl", include_str!("../src/b4.wgsl")),
        ("mv_chain.wgsl", include_str!("../src/mv_chain.wgsl")),
    ] {
        let module = naga::front::wgsl::parse_str(source)
            .unwrap_or_else(|e| panic!("{name} 必须能被 Naga 解析：{e}"));
        naga::valid::Validator::new(
            naga::valid::ValidationFlags::all(),
            naga::valid::Capabilities::empty(),
        )
        .validate(&module)
        .unwrap_or_else(|e| panic!("{name} 必须通过 Naga 校验：{e}"));
    }
}
