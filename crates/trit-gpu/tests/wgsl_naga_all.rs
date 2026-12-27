use naga::ir::ShaderStage;
use naga::valid::Capabilities;
use trit_gpu::wgsl_sources::{arith::Formula, colmap::Panel, reuse::Micro, stripe::Stripe};
type EntryExpect = (&'static str, [u32; 3]);
type ShaderCase = (
    &'static str,
    &'static str,
    Capabilities,
    &'static [EntryExpect],
);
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
        (
            "resident_qkv.wgsl",
            include_str!("../src/resident_qkv.wgsl"),
            empty,
            &[("qkv", [128, 1, 1])],
        ),
    ];
    for (label, source, caps, expected) in cases.iter().chain(TR).chain(EX).chain(TL).chain(DI) {
        assert_compute_entries(label, source, *caps, expected);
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
#[path = "wgsl_naga_all/extra.rs"]
mod extra;
#[path = "wgsl_naga_all/resident_cases.rs"]
mod resident;
#[path = "wgsl_naga_all/tiled.rs"]
mod tiled;
#[path = "wgsl_naga_all/training.rs"]
mod training;
use training::{TRAINING as TR, collect_wgsl};
use {extra::EXTRA as EX, resident::D as DI, tiled::TILED as TL};
#[test]
fn every_wgsl_file_is_validated_or_a_known_fragment() {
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
        "resident_qkv.wgsl",
    ]
    .into_iter()
    .chain(TR.iter().chain(EX).chain(TL).chain(DI).map(|case| case.0))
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
