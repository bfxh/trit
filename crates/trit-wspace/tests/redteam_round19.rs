//! 第十九轮红队回归 R75–R78：ScriptReport 深树 trait、显式 oracle 样本上限、
//! WSPM bias_ref 形状契约与 learned 分析候选校验。

use trit_wspace::analyze::{Analysis, EditImpact};
use trit_wspace::edit::Cost;
use trit_wspace::wspm::{self, ModelItem};
use trit_wspace::{Edit, Net, Oracle, Report, ScriptReport, Trit, learned};

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn resign(bytes: &mut [u8]) {
    let checksum = bytes.len() - 8;
    let sum = fnv(&bytes[..checksum]);
    bytes[checksum..].copy_from_slice(&sum.to_le_bytes());
}

fn deep_report(depth: usize) -> ScriptReport {
    let mut report = ScriptReport::Step(Report {
        name: "leaf".into(),
        applied: true,
        rolled_back: false,
        before_ok: true,
        after_ok: true,
        before_signature: 0,
        changed_signature: 0,
        final_signature: 0,
        cost: Cost::default(),
    });
    for _ in 0..depth {
        report = ScriptReport::When {
            name: "w".into(),
            matched: true,
            chosen: Some(Box::new(report)),
            final_signature: 0,
        };
    }
    report
}

#[test]
fn r75_manual_deep_script_report_traits_and_drop_do_not_overflow() {
    let report = deep_report(50_000);
    assert!(!report.failed(), "迭代 failed 不应递归");
    let copy = report.clone();
    assert_eq!(copy, report, "迭代 PartialEq 必须判定深报告树相等");
    let shown = format!("{report:?}");
    assert!(shown.contains("<嵌套超过上限>"), "深报告 Debug 必须截断");
    let mut changed = report.clone();
    if let ScriptReport::When { matched, .. } = &mut changed {
        *matched = false;
    }
    assert_ne!(changed, report, "同形状同深度字段不同必须判不等");
    drop(changed);
    drop(copy);
    drop(report);
}

#[test]
fn r76_oracle_new_rejects_sample_count_over_cap() {
    let rows = 65_537usize;
    let inputs = vec![vec![Trit::Zero]; rows];
    let outputs = vec![vec![Trit::Zero]; rows];
    let error = Oracle::new(inputs, outputs).expect_err("显式样本数超限应被拒绝");
    let message = error.to_string();
    assert!(
        message.contains("样本数") && message.contains("上限"),
        "{message}"
    );
    let limit = 65_536usize;
    let oracle = Oracle::new(
        vec![vec![Trit::Zero]; limit],
        vec![vec![Trit::Zero]; limit],
    )
    .expect("上限内样本应接受");
    assert_eq!(oracle.len(), limit);
}

#[test]
fn r77_wspm_bias_ref_requires_vector_target_of_matching_length() {
    let weight = Net::zeros(&[3, 2]).expect("2×3 权重");
    let bias = Net::zeros(&[2, 1]).expect("1×2 偏置");
    let wide = Net::zeros(&[3, 1]).expect("1×3 偏置");
    let non_vector = [
        ModelItem {
            name: "w",
            vector: false,
            bias: Some("b"),
            net: &weight,
        },
        ModelItem {
            name: "b",
            vector: false,
            bias: None,
            net: &bias,
        },
    ];
    let error = match wspm::pack(&non_vector, "wsp2") {
        Ok(_) => panic!("bias 目标未标记 vector 应被拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("bias"), "{error}");
    let wrong_len = [
        ModelItem {
            name: "w",
            vector: false,
            bias: Some("b"),
            net: &weight,
        },
        ModelItem {
            name: "b",
            vector: true,
            bias: None,
            net: &wide,
        },
    ];
    let error = match wspm::pack(&wrong_len, "wsp2") {
        Ok(_) => panic!("bias 目标长度不等于源 rows 应被拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("bias"), "{error}");
    let valid = [
        ModelItem {
            name: "w",
            vector: false,
            bias: Some("b"),
            net: &weight,
        },
        ModelItem {
            name: "b",
            vector: true,
            bias: None,
            net: &bias,
        },
    ];
    let packed = wspm::pack(&valid, "wsp2").expect("合法 bias 引用打包");
    assert!(wspm::unpack(&packed.bytes).is_ok());
    let mut forged = packed.bytes;
    // header(10) | entry0: name_len(2)+name(1)+method(1)+vector(1)+bias_ref(4)+rows(8)+cols(8)+offset(8)+len(8)
    // entry1 vector 字节位于 10 + 41 + 2 + 1 + 1 = 55。
    assert_eq!(forged[55], 1);
    forged[55] = 0;
    resign(&mut forged);
    let error = match wspm::unpack(&forged) {
        Ok(_) => panic!("伪造非 vector bias 目标应被拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("bias"), "{error}");
}

#[test]
fn r78_samples_from_analysis_validates_candidates_and_saturates_loss() {
    let net = Net::zeros(&[1, 1]).expect("1×1 网");
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Pos]]).expect("oracle");
    let invalid = Analysis {
        before_loss: 1,
        evaluated: 1,
        candidates: vec![EditImpact {
            edit: Edit::SetTrit {
                layer: 0,
                row: 99,
                col: 0,
                to: Trit::Pos,
            },
            before_loss: 1,
            after_loss: 0,
            gain: 1,
            fixed: 1,
            broken: 0,
            changed: 1,
        }],
    };
    let error = learned::samples_from_analysis(&net, &oracle, &invalid)
        .expect_err("越界候选编辑必须报错而不是 panic");
    assert!(!error.to_string().is_empty());
    let valid = EditImpact {
        edit: Edit::SetTrit {
            layer: 0,
            row: 0,
            col: 0,
            to: Trit::Neg,
        },
        before_loss: usize::MAX,
        after_loss: 1,
        gain: 1,
        fixed: 0,
        broken: 0,
        changed: 0,
    };
    let huge = Analysis {
        before_loss: usize::MAX,
        evaluated: 1,
        candidates: vec![valid],
    };
    let samples = learned::samples_from_analysis(&net, &oracle, &huge)
        .expect("before/after loss 相加应饱和而不溢出");
    assert_eq!(samples.len(), 1);
    assert!(samples[0].target.is_finite());
    assert!(samples[0].target < 0.001, "饱和后分母极大，target 应接近 0");
}