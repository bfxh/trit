//! 第四十五轮红队：LowRankGate 外积写入工作量上限。

use trit_wspace::{
    AcceptancePolicy, Layer, LowRankGate, Net, ProgramStep, Trit, WeightProgram, apply_program,
};

fn net(rows: usize, cols: usize) -> Net {
    Net::new(vec![
        Layer::zeros(rows, cols).expect("hidden"),
        Layer::zeros(1, cols).expect("readout"),
    ])
    .expect("net")
}

fn gate_program(rows: Vec<usize>, cols: Vec<usize>) -> WeightProgram {
    WeightProgram::new(
        "gate",
        vec![ProgramStep::LowRankGate(LowRankGate {
            layer: 0,
            rows,
            cols,
            to: Trit::Pos,
        })],
    )
}

#[test]
fn r183_low_rank_gate_rejects_large_outer_product() {
    let mut small = net(1, 1);
    let tiny = gate_program(vec![0], vec![0]);
    let report = apply_program(&mut small, &tiny, &AcceptancePolicy::local())
        .expect("小门控应进入验收评估");
    assert!(!report.accepted && report.rolled_back);

    let before = net(1001, 1001);
    let mut large = before.clone();
    let program = gate_program((0..1001).collect(), (0..1001).collect());
    let error = apply_program(&mut large, &program, &AcceptancePolicy::local())
        .expect_err("大外积门控必须被拒绝");
    let message = error.to_string();
    assert!(message.contains("LowRankGate"), "{message}");
    assert!(message.contains("超过上限"), "{message}");
    assert_eq!(large, before, "拒绝后网络必须保持原样");
}
