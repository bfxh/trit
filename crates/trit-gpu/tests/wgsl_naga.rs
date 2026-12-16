//! 无 GPU 的 WGSL 解析/校验：只跑 Naga，不创建 adapter/device。
//!
//! `scripts/wgsl_lean_align.py` 只保证冻结源文本不漂移；这条测试让 Naga 30
//! 真正解析并验证完整 `matmul.wgsl`，同时钉住所有 compute 入口的
//! workgroup 尺寸和 builtin 参数签名。默认（不带 `gpu` feature）的测试就会跑。

use naga::ir::{AddressSpace, Binding, BuiltIn, ShaderStage};

/// 预期入口：(名字, workgroup 尺寸, 参数 builtin 列表)。
/// `matmul.wgsl` 里所有 `@compute` 入口都列在这里，新增入口必须同步登记。
const EXPECTED: &[(&str, [u32; 3], &[BuiltIn])] = &[
    ("main", [64, 1, 1], &[BuiltIn::GlobalInvocationId]),
    (
        "main_tiled",
        [16, 16, 1],
        &[BuiltIn::GlobalInvocationId, BuiltIn::LocalInvocationId],
    ),
    (
        "main_tiled2",
        [8, 8, 1],
        &[BuiltIn::WorkGroupId, BuiltIn::LocalInvocationId],
    ),
    (
        "main_tiled4",
        [8, 8, 1],
        &[BuiltIn::WorkGroupId, BuiltIn::LocalInvocationId],
    ),
    (
        "main_tiled2v",
        [8, 8, 1],
        &[BuiltIn::WorkGroupId, BuiltIn::LocalInvocationId],
    ),
    ("bench_popc", [64, 1, 1], &[BuiltIn::GlobalInvocationId]),
    (
        "main_splitk",
        [8, 8, 1],
        &[BuiltIn::WorkGroupId, BuiltIn::LocalInvocationId],
    ),
    (
        "main_tiled2w16",
        [8, 8, 1],
        &[BuiltIn::WorkGroupId, BuiltIn::LocalInvocationId],
    ),
    (
        "main_tiled2o3",
        [8, 8, 1],
        &[BuiltIn::WorkGroupId, BuiltIn::LocalInvocationId],
    ),
    (
        "main_tiled2o2",
        [8, 8, 1],
        &[BuiltIn::WorkGroupId, BuiltIn::LocalInvocationId],
    ),
];

#[test]
fn matmul_wgsl_parses_and_validates_with_naga_without_gpu() {
    let module = naga::front::wgsl::parse_str(include_str!("../src/matmul.wgsl"))
        .expect("matmul.wgsl 必须能被 Naga 解析");
    naga::valid::Validator::new(
        naga::valid::ValidationFlags::all(),
        naga::valid::Capabilities::empty(),
    )
    .validate(&module)
    .expect("matmul.wgsl 必须通过 Naga 校验");

    // 入口表与签名全部钉住：名称、compute 阶段、workgroup 尺寸、builtin 参数。
    assert_eq!(
        module.entry_points.len(),
        EXPECTED.len(),
        "matmul.wgsl 的 @compute 入口集合变了，请同步更新 EXPECTED"
    );
    for &(name, workgroup, builtins) in EXPECTED {
        let ep = module
            .entry_points
            .iter()
            .find(|ep| ep.name == name)
            .unwrap_or_else(|| panic!("找不到入口 {name}"));
        assert_eq!(ep.stage, ShaderStage::Compute, "{name} 不是 compute 入口");
        assert_eq!(ep.workgroup_size, workgroup, "{name} workgroup 尺寸不符");
        assert!(
            ep.function.result.is_none(),
            "{name} 是 compute 入口，不应有返回值"
        );
        let actual: Vec<BuiltIn> = ep
            .function
            .arguments
            .iter()
            .map(|arg| match &arg.binding {
                Some(Binding::BuiltIn(builtin)) => *builtin,
                other => panic!("{name} 参数必须是 builtin，实际为 {other:?}"),
            })
            .collect();
        assert_eq!(actual, builtins, "{name} builtin 参数签名不符");
    }

    // 资源绑定布局保持现状：matmul 主绑定 0..=5，bench_popc 复用 0/1，
    // split-K 的 out_atomic 在 6。
    let mut bindings: Vec<(u32, u32)> = module
        .global_variables
        .iter()
        .filter_map(|(_, global)| {
            global
                .binding
                .as_ref()
                .filter(|_| {
                    matches!(
                        global.space,
                        AddressSpace::Uniform | AddressSpace::Storage { .. }
                    )
                })
                .map(|binding| (binding.group, binding.binding))
        })
        .collect();
    bindings.sort_unstable();
    assert_eq!(
        bindings,
        vec![
            (0, 0),
            (0, 0),
            (0, 1),
            (0, 1),
            (0, 2),
            (0, 3),
            (0, 4),
            (0, 5),
            (0, 6),
        ],
        "matmul.wgsl 的资源绑定布局变了"
    );
}
