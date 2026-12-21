//! 第四十七轮红队：差分统计溢出、WSP4 格式/原样长度校验、补丁应用与脚本执行工作量上限。

use trit_wspace::delta::DiffStats;
use trit_wspace::wsp4::{encode, from_wsp4};
use trit_wspace::{Edit, Net, Oracle, Patch, Program, Script, Trit};

fn fnv(bytes: &[u8]) -> u64 {
    bytes.iter().fold(0xcbf2_9ce4_8422_2325_u64, |hash, &byte| {
        (hash ^ u64::from(byte)).wrapping_mul(0x0000_0100_0000_01b3)
    })
}

#[test]
fn r189_diff_stats_sums_saturate_on_public_fields() {
    let stats = DiffStats {
        changed_trits: usize::MAX,
        changed_bias: 1,
        kept_trits: usize::MAX,
        kept_bias: 1,
        trim: 1.0,
    };
    assert_eq!(stats.changed(), usize::MAX);
    assert_eq!(stats.kept(), usize::MAX);
}

#[test]
fn r190_wsp4_encode_rejects_unknown_format() {
    let net = Net::zeros(&[1, 1]).expect("net");
    let error = encode(&net, "wsp5").expect_err("未知格式不得静默回退到 WSP2");
    assert!(error.to_string().contains("未知打包格式"), "{error}");
    for format in ["wsp2", "wsp3", "wsp4"] {
        assert!(encode(&net, format).is_ok(), "{format}");
    }
}

#[test]
fn r191_wsp4_raw_method_honors_absolute_length_cap() {
    let huge = 256_u64 * 1024 * 1024 + 1;
    let mut bytes = Vec::new();
    bytes.extend_from_slice(b"WSP4");
    bytes.push(1);
    bytes.push(0);
    bytes.extend_from_slice(&huge.to_le_bytes());
    let sum = fnv(&bytes);
    bytes.extend_from_slice(&sum.to_le_bytes());
    let error = from_wsp4(&bytes).expect_err("method=0 也必须命中原样长度绝对上限");
    let message = error.to_string();
    assert!(message.contains("原始长度"), "{message}");
    assert!(message.contains("超过上限"), "{message}");
}

#[test]
fn r192_patch_apply_guards_repeated_legal_tiles() {
    let net = Net::zeros(&[1024, 1024]).expect("net");
    let edits = (0..101)
        .map(|_| Edit::FillTile {
            layer: 0,
            row_start: 0,
            rows: 1024,
            cols: 1024,
            col_start: 0,
            to: Trit::Pos,
        })
        .collect();
    let patch = Patch::new(edits);
    let mut small_target = net.clone();
    let single = Patch::new(vec![Edit::FillTile {
        layer: 0,
        row_start: 0,
        rows: 1024,
        cols: 1024,
        col_start: 0,
        to: Trit::Pos,
    }]);
    single
        .apply(&mut small_target)
        .expect("单次合法大 tile 仍在工作量上限内");
    let mut target = net.clone();
    let error = patch.apply(&mut target).expect_err("重复合法大 tile 必须被应用工作量上限拒绝");
    let message = error.to_string();
    assert!(message.contains("补丁应用"), "{message}");
    assert!(message.contains("超过上限"), "{message}");
    assert_eq!(target, net, "校验阶段拒绝不得改动网络");
}

#[test]
fn r193_script_run_guards_flat_sequence_work() {
    let net = Net::zeros(&[1, 1000, 1]).expect("net");
    let oracle = Oracle::new(
        vec![vec![Trit::Zero]; 1000],
        vec![vec![Trit::Zero]; 1000],
    )
    .expect("oracle");
    let step = Program::new("noop", Patch::new(Vec::new()));
    let small = Script::sequence("small", vec![Script::step(step.clone())]);
    let mut small_target = net.clone();
    small.run(&mut small_target, &oracle).expect("短脚本仍在预算内");
    let script = Script::sequence("flat", vec![Script::step(step); 200]);
    let mut target = net.clone();
    let error = script
        .run(&mut target, &oracle)
        .expect_err("平铺长脚本必须先拦累计行为评估工作量");
    let message = error.to_string();
    assert!(message.contains("脚本执行"), "{message}");
    assert!(message.contains("超过上限"), "{message}");
    assert_eq!(target, net, "拒绝不得改动网络");
}
