//! 第二十七轮红队回归 R114–R118：低秩残差与 GPTQ 的立方计算量护栏、
//! 证书拓扑一致性与完整状态哈希、分析/解释全候选筛选工作护栏。

use trit_wspace::certify::CertifyOptions;
use trit_wspace::gptq::{quantize_grouped, quantize_grouped_bits};
use trit_wspace::residual::LowRankResidual;
use trit_wspace::{
    Edit, Error, Layer, Net, Oracle, Patch, Trit, analyze, certify, codec, explain_sample,
};

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
        Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
    ])
    .expect("xor net")
}

#[test]
fn r114_low_rank_residual_rejects_cubic_jacobi_work() {
    let (rows, cols) = (4, 4);
    let weight = vec![0.0f32; rows * cols];
    let trits = vec![0i8; rows * cols];
    let scales = vec![1.0f32; rows];
    let small = LowRankResidual::build(&weight, rows, cols, &trits, &scales, cols, 1)
        .expect("small build")
        .expect("rank 1 sidecar");
    assert_eq!((small.rows(), small.cols(), small.rank()), (4, 4, 1));

    let n = 512;
    let weight = vec![0.0f32; n * n];
    let trits = vec![0i8; n * n];
    let scales = vec![1.0f32; n];
    let error = LowRankResidual::build(&weight, n, n, &trits, &scales, n, 1)
        .expect_err("512 维 Jacobi 全分解必须被护栏拒绝");
    assert!(error.to_string().contains("低秩残差"), "{error}");
    assert!(error.to_string().contains("估计计算量"), "{error}");
}

#[test]
fn r115_gptq_rejects_cubic_inverse_and_compensation_work() {
    let (trits, scales) = quantize_grouped(&[1.0], 1, 1, &[1.0], 1).expect("small trit GPTQ");
    assert_eq!((trits.len(), scales.len()), (1, 1));
    let (codes, scales) =
        quantize_grouped_bits(&[1.0], 1, 1, &[1.0], 1, 4).expect("small bits GPTQ");
    assert_eq!((codes.len(), scales.len()), (1, 1));

    let n = 1024;
    let hessian = vec![1.0f32; n * n];
    let weight = vec![1.0f32; n];
    let error = quantize_grouped(&weight, 1, n, &hessian, n)
        .expect_err("1024 列 Gauss-Jordan 必须被护栏拒绝");
    assert!(error.to_string().contains("GPTQ 求逆"), "{error}");
    assert!(error.to_string().contains("估计计算量"), "{error}");
    let error = quantize_grouped_bits(&weight, 1, n, &hessian, n, 4)
        .expect_err("均匀位宽路径必须共享同一护栏");
    assert!(error.to_string().contains("GPTQ 求逆"), "{error}");
}

#[test]
fn r116_certify_rejects_residual_topology_mismatch() {
    let inputs = vec![vec![Trit::Neg], vec![Trit::Zero], vec![Trit::Pos]];
    let outputs = vec![vec![Trit::Neg], vec![Trit::Zero], vec![Trit::Pos]];
    let keep = Oracle::new(inputs, outputs).expect("keep oracle");
    let plain = Net::new(vec![Layer::new(1, 1, &[1], &[0]).expect("plain")]).expect("plain net");
    let residual =
        Net::new(vec![Layer::new(1, 1, &[1], &[0]).expect("layer").residual()]).expect("residual");
    let clean = certify::certify_nets(&plain, &plain, &keep, None, &CertifyOptions::default())
        .expect("same topology must certify");
    assert!(clean.passed());
    let error = certify::certify_nets(&plain, &residual, &keep, None, &CertifyOptions::default())
        .expect_err("residual 拓扑不一致必须拒绝");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("certify"), "{error}");
    assert!(error.to_string().contains("residual"), "{error}");
}

#[test]
fn r117_certify_state_hashes_cover_scale_and_bias_f32() {
    let net = xor_net();
    let keep = Oracle::boolean(2, |bits| bits[0] != bits[1]).expect("xor oracle");
    let patch = Patch::new(vec![Edit::SetScale {
        layer: 0,
        row: 0,
        to: 2.0,
    }]);
    let mut scale_edited = net.clone();
    patch.apply(&mut scale_edited).expect("apply scale");
    let certificate = certify::certify_nets(
        &net,
        &scale_edited,
        &keep,
        None,
        &CertifyOptions::default(),
    )
    .expect("certify scale");
    assert!(certificate.passed());
    assert_eq!(certificate.base_state, codec::checksum(&net));
    assert_eq!(
        certificate.edited_state,
        codec::checksum(&scale_edited)
    );
    assert_ne!(
        certificate.base_state, certificate.edited_state,
        "scale 改动必须反映在证书状态哈希里"
    );

    let biased = Net::new(vec![
        net.layers()[0]
            .clone()
            .with_bias_f32(vec![1.0, 2.0])
            .expect("bias f32"),
        net.layers()[1].clone(),
    ])
    .expect("biased net");
    let certificate =
        certify::certify_nets(&net, &biased, &keep, None, &CertifyOptions::default())
            .expect("certify bias f32");
    assert!(certificate.passed());
    assert_eq!(certificate.edited_state, codec::checksum(&biased));
    assert_ne!(
        certificate.base_state, certificate.edited_state,
        "bias_f32 改动必须反映在证书状态哈希里"
    );
}

#[test]
fn r118_analysis_and_explain_reject_oversized_candidate_screening() {
    let small = Net::zeros(&[4, 4]).expect("small net");
    let small_oracle = Oracle::new(vec![vec![Trit::Zero; 4]], vec![vec![Trit::Zero; 4]])
        .expect("small oracle");
    let explanation = explain_sample(&small, &small_oracle, 0, 1).expect("small explain");
    assert_eq!(explanation.evaluated, 2 * (16 + 4));
    let analysis = analyze::analyze(&small, &small_oracle, 0).expect("small analyze");
    assert_eq!(analysis.evaluated, 2 * (16 + 4));

    let big = Net::zeros(&[96, 96]).expect("big net");
    let big_oracle =
        Oracle::new(vec![vec![Trit::Zero; 96]], vec![vec![Trit::Zero; 96]]).expect("big oracle");
    let error = explain_sample(&big, &big_oracle, 0, 1).expect_err("大网解释必须被护栏拒绝");
    assert!(error.to_string().contains("全候选筛选计算量"), "{error}");
    assert!(error.to_string().contains("单样本解释"), "{error}");
    let error = analyze::analyze(&big, &big_oracle, 0).expect_err("大网单编辑分析必须被护栏拒绝");
    assert!(error.to_string().contains("全候选筛选计算量"), "{error}");
    let error = analyze::analyze_pairs(&big, &big_oracle, 0, usize::MAX)
        .expect_err("大网双编辑分析必须被护栏拒绝");
    assert!(error.to_string().contains("全候选筛选计算量"), "{error}");
    let error = analyze::analyze_triples(&big, &big_oracle, 0, usize::MAX)
        .expect_err("大网三编辑分析必须被护栏拒绝");
    assert!(error.to_string().contains("全候选筛选计算量"), "{error}");
}