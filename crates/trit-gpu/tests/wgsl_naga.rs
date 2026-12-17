//! 无 GPU 的 WGSL 解析/校验：只跑 Naga，不创建 adapter/device。
//!
//! `scripts/wgsl_lean_align.py` 只保证冻结源文本不漂移；这条测试让 Naga 30
//! 真正解析并验证完整 `matmul.wgsl`，同时钉住所有 compute 入口的
//! workgroup 尺寸和 builtin 参数签名。默认（不带 `gpu` feature）的测试就会跑。

use naga::ir::{AddressSpace, Binding, BuiltIn, ShaderStage};
use naga::valid::Capabilities;
use trit_gpu::wgsl_sources::{arith::Formula, colmap::Panel, reuse::Micro, stripe::Stripe};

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

type EntryExpect = (&'static str, [u32; 3]);
type ShaderCase = (
    &'static str,
    &'static str,
    Capabilities,
    &'static [EntryExpect],
);

/// 钉住一个完整 compute 模块的入口集合、阶段和 workgroup 尺寸。
fn assert_compute_entries(
    label: &str,
    source: &str,
    caps: Capabilities,
    expected: &[(&str, [u32; 3])],
) {
    let module = naga::front::wgsl::parse_str(source)
        .unwrap_or_else(|e| panic!("{label} 必须能被 Naga 解析：{e:?}"));
    naga::valid::Validator::new(naga::valid::ValidationFlags::all(), caps)
        .validate(&module)
        .unwrap_or_else(|e| panic!("{label} 必须通过 Naga 校验：{e:?}"));
    assert_eq!(
        module.entry_points.len(),
        expected.len(),
        "{label} 的入口集合变了：期望 {} 个，实际 {:?}",
        expected.len(),
        module
            .entry_points
            .iter()
            .map(|ep| &ep.name)
            .collect::<Vec<_>>()
    );
    for &(name, workgroup) in expected {
        let ep = module
            .entry_points
            .iter()
            .find(|ep| ep.name == name)
            .unwrap_or_else(|| panic!("{label} 找不到入口 {name}"));
        assert_eq!(
            ep.stage,
            ShaderStage::Compute,
            "{label}:{name} 不是 compute 入口"
        );
        assert_eq!(
            ep.workgroup_size, workgroup,
            "{label}:{name} workgroup 尺寸不符"
        );
        assert!(
            ep.function.result.is_none(),
            "{label}:{name} 是 compute 入口，不应有返回值"
        );
    }
}

#[test]
fn all_standalone_wgsl_modules_validate_without_gpu() {
    let empty = Capabilities::empty();
    let cases: &[ShaderCase] = &[
        (
            "matmul_f32.wgsl",
            include_str!("../src/matmul_f32.wgsl"),
            empty,
            &[
                ("main_tiled", [16, 16, 1]),
                ("main_tiled4", [8, 8, 1]),
                ("main2d", [16, 16, 1]),
                ("main_tiled2k8", [8, 8, 1]),
                ("main_tiled4k32", [8, 8, 1]),
            ],
        ),
        (
            "matmul_f16.wgsl",
            include_str!("../src/matmul_f16.wgsl"),
            Capabilities::SHADER_FLOAT16,
            &[("main_tiled2k8_f16", [8, 8, 1])],
        ),
        (
            "matmul_wf32.wgsl",
            include_str!("../src/matmul_wf32.wgsl"),
            empty,
            &[("main", [64, 1, 1])],
        ),
        (
            "matmul_wf32_transpose.wgsl",
            include_str!("../src/matmul_wf32_transpose.wgsl"),
            empty,
            &[("main", [64, 1, 1])],
        ),
        (
            "matmul_wf32_tiled.wgsl",
            include_str!("../src/matmul_wf32_tiled.wgsl"),
            empty,
            &[("main", [256, 1, 1])],
        ),
        (
            "matmul_wf32_reg4.wgsl",
            include_str!("../src/matmul_wf32_reg4.wgsl"),
            empty,
            &[("main", [64, 1, 1])],
        ),
        (
            "dp4a.wgsl",
            include_str!("../src/dp4a.wgsl"),
            empty,
            &[("main", [16, 16, 1])],
        ),
        (
            "float.wgsl",
            include_str!("../src/float.wgsl"),
            empty,
            &[("main", [256, 1, 1])],
        ),
        (
            "ternary.wgsl",
            include_str!("../src/ternary.wgsl"),
            empty,
            &[
                ("main", [256, 1, 1]),
                ("main_naive", [256, 1, 1]),
                ("main_popc2", [256, 1, 1]),
            ],
        ),
        (
            "texture.wgsl",
            include_str!("../src/texture.wgsl"),
            empty,
            &[("main", [64, 1, 1])],
        ),
        (
            "mask2.wgsl",
            include_str!("../src/matmul/mask2.wgsl"),
            empty,
            &[("main_mask2", [8, 8, 1]), ("main_mask2_s2", [8, 8, 1])],
        ),
        (
            "mask2.wgsl + mask2_k16.wgsl",
            concat!(
                include_str!("../src/matmul/mask2.wgsl"),
                "\n",
                include_str!("../src/matmul/mask2_k16.wgsl")
            ),
            empty,
            &[
                ("main_mask2", [8, 8, 1]),
                ("main_mask2_s2", [8, 8, 1]),
                ("main_mask2_k16", [8, 8, 1]),
                ("main_mask2_k16_s2", [8, 8, 1]),
            ],
        ),
        (
            "sampler_common.wgsl + sampler_entry.wgsl",
            concat!(
                include_str!("../src/sampler_common.wgsl"),
                "\n",
                include_str!("../src/sampler_entry.wgsl")
            ),
            empty,
            &[("main", [64, 1, 1])],
        ),
    ];
    for (label, source, caps, expected) in cases {
        assert_compute_entries(label, source, *caps, expected);
    }
}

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

#[test]
fn mask2_rendered_wgsl_validates_without_gpu() {
    let empty = Capabilities::empty();
    let mut arith: Vec<(&str, &str)> = Vec::new();
    for f in Formula::ALL {
        arith.push((f.entry(), f.wgsl()));
    }
    for (name, src) in &arith {
        let expected = [
            ("main_mask2", [8, 8, 1]),
            ("main_mask2_s2", [8, 8, 1]),
            (*name, [8, 8, 1]),
        ];
        assert_compute_entries("arith", src, empty, &expected);
    }
    for p in Panel::ALL {
        let expected = [(p.entry(), [64, 1, 1])];
        assert_compute_entries("colmap", p.wgsl(), empty, &expected);
    }
    for m in Micro::ALL.iter().copied().chain(Micro::SPLITS) {
        let expected = [(m.entry(), [64, 1, 1])];
        assert_compute_entries("reuse", m.wgsl(), empty, &expected);
    }

    let solo_expected: &[(&str, [u32; 3])] = &[
        ("main_stripe_solo", [64, 1, 1]),
        ("main_stripe_lds8", [64, 1, 1]),
    ];
    assert_compute_entries("stripe/core", Stripe::Solo.wgsl(), empty, solo_expected);
    let subgroup_expected: &[(&str, [u32; 3])] = &[
        ("main_stripe_solo", [64, 1, 1]),
        ("main_stripe_lds8", [64, 1, 1]),
        ("main_stripe_wave", [64, 1, 1]),
        ("main_stripe_shuffle8", [64, 1, 1]),
    ];
    for s in [Stripe::Wave, Stripe::Shuffle8] {
        assert_compute_entries(
            "stripe/subgroup",
            s.wgsl(),
            Capabilities::SUBGROUP,
            subgroup_expected,
        );
        // 显式校验：缺少 SUBGROUP 能力时 Naga 必须拒绝（不是空转）。
        let module = naga::front::wgsl::parse_str(s.wgsl()).expect("子组内核应可解析");
        assert!(
            naga::valid::Validator::new(naga::valid::ValidationFlags::all(), Capabilities::empty())
                .validate(&module)
                .is_err(),
            "缺少 SUBGROUP 能力时子组内核必须校验失败"
        );
    }
    let burst_expected: &[(&str, [u32; 3])] = &[
        ("main_burst_fold", [64, 1, 1]),
        ("main_burst_late", [64, 1, 1]),
    ];
    for s in Stripe::BURSTS {
        for words in [128usize, 127usize] {
            assert_compute_entries("stripe/burst", s.wgsl_for(words), empty, burst_expected);
        }
    }
}

#[test]
fn naga_rejects_broken_wgsl_not_vacuous() {
    assert!(naga::front::wgsl::parse_str("@compute @workgroup_size(1) fn main( {").is_err());
    let broken_type = "@compute @workgroup_size(1) fn main() { let x: u32 = true; }";
    let rejected = match naga::front::wgsl::parse_str(broken_type) {
        Ok(module) => {
            naga::valid::Validator::new(naga::valid::ValidationFlags::all(), Capabilities::empty())
                .validate(&module)
                .is_err()
        }
        Err(_) => true,
    };
    assert!(rejected, "类型错误的 WGSL 必须被 Naga 拒绝");
}

fn collect_wgsl(dir: &std::path::Path, root: &std::path::Path, out: &mut Vec<String>) {
    for entry in std::fs::read_dir(dir).expect("读取 WGSL 目录") {
        let entry = entry.expect("读取 WGSL 目录项");
        let path = entry.path();
        if path.is_dir() {
            collect_wgsl(&path, root, out);
        } else if path.extension().and_then(|e| e.to_str()) == Some("wgsl") {
            out.push(
                path.strip_prefix(root)
                    .expect("相对路径")
                    .to_string_lossy()
                    .replace('\\', "/"),
            );
        }
    }
}

#[test]
fn every_wgsl_file_is_validated_or_a_known_fragment() {
    // 新增任何 .wgsl 文件都必须在这里归类：要么作为完整模块进上面的校验，
    // 要么作为被显式拼接的片段登记，避免新文件绕过 Naga 前端检查。
    let validated: std::collections::BTreeSet<&str> = [
        "dp4a.wgsl",
        "float.wgsl",
        "matmul.wgsl",
        "matmul_f16.wgsl",
        "matmul_f32.wgsl",
        "matmul_wf32.wgsl",
        "matmul_wf32_transpose.wgsl",
        "matmul_wf32_tiled.wgsl",
        "matmul_wf32_reg4.wgsl",
        "matmul/mask2.wgsl",
        "matmul/mask2_k16.wgsl",
        "ternary.wgsl",
        "texture.wgsl",
        "sampler_common.wgsl",
        "sampler_entry.wgsl",
        "raster_entry.wgsl",
    ]
    .into_iter()
    .collect();
    let fragments: std::collections::BTreeSet<&str> = [
        "matmul/mask2/arith_core.wgsl",
        "matmul/mask2/burst_core.wgsl",
        "matmul/mask2/burst_scalar.wgsl",
        "matmul/mask2/burst_vec.wgsl",
        "matmul/mask2/colmap.wgsl",
        "matmul/mask2/reuse_head.wgsl",
        "matmul/mask2/stripe_core.wgsl",
        "matmul/mask2/stripe_wave.wgsl",
    ]
    .into_iter()
    .collect();
    let src = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("src");
    let mut found = Vec::new();
    collect_wgsl(&src, &src, &mut found);
    let found: std::collections::BTreeSet<String> = found.into_iter().collect();
    let mut covered: std::collections::BTreeSet<String> = validated
        .iter()
        .chain(fragments.iter())
        .map(|s| s.to_string())
        .collect();
    covered.retain(|x| found.contains(x));
    let missing: Vec<_> = found.difference(&covered).cloned().collect();
    assert!(
        missing.is_empty(),
        "这些 WGSL 文件既未校验也未登记为片段：{missing:?}"
    );
    assert_eq!(covered.len(), found.len());
}
