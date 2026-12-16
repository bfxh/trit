//! 桥接故障（wired-AND / wired-OR）可测性与测试向量。
//!
//! 桥接是两条网络之间的短路：当两条网络在某个向量下取值不同时，短路把它们都拉到
//! wired 值（AND 主导 0 / OR 主导 1），再重算下游并与正常主输出比较。取值相同的
//! 向量不会暴露桥接，因此不计为覆盖。
//!
//! 这是**逻辑级**模型：不建模模拟电阻、竞争、延迟或布局邻近性；桥接对由调用方给出
//! （CLI 在未给 `--pairs` 时会枚举主输入/门输出之间的全部配对，并有数量上限）。

use std::collections::{BTreeMap, BTreeSet};

use trit_core::algebra::Algebra;
use trit_core::value::Ternary;

use crate::circuit::{Circuit, CircuitError, Simulator, validate};
use crate::sat::pattern::TestPattern;
use crate::sat::sat_cnf::{Cnf, SatDefect};

/// 检查次数上限：`桥接对数 × 2^输入数`。
const MAX_CHECKS: usize = 1_000_000;
/// 超过该检查次数就退化为“每个桥接只找一个见证”，不再建全向量矩阵。
const EXHAUSTIVE_CHECKS: usize = 200_000;

/// 桥接的 wired 模式。
#[derive(Debug, Clone, Copy, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum BridgeMode {
    /// wired-AND：两条网络都被拉到 0。
    #[serde(alias = "wired-and")]
    And,
    /// wired-OR：两条网络都被拉到 1。
    #[serde(alias = "wired-or")]
    Or,
}

impl BridgeMode {
    /// 稳定短名。
    pub const fn as_str(self) -> &'static str {
        match self {
            Self::And => "and",
            Self::Or => "or",
        }
    }

    /// 短路时强制写入的值。
    pub const fn forced(self) -> Ternary {
        match self {
            Self::And => Ternary::False,
            Self::Or => Ternary::True,
        }
    }
}

/// 一条桥接：网络 `a` 与 `b` 短路。
#[derive(Debug, Clone, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
#[serde(deny_unknown_fields)]
pub struct BridgePair {
    /// 第一条网络（主输入或门输出）。
    pub a: String,
    /// 第二条网络。
    pub b: String,
    /// wired 模式。
    pub mode: BridgeMode,
}

/// 单个桥接的可测性。
#[derive(Debug, Clone, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub struct BridgeFault {
    /// 第一条网络。
    pub a: String,
    /// 第二条网络。
    pub b: String,
    /// wired 模式。
    pub mode: BridgeMode,
    /// 是否存在能暴露它的二进制向量。
    pub testable: bool,
    /// 首个见证向量（编号即主输入位图）。
    pub witness: Option<u64>,
}

/// 桥接 ATPG 结果。
#[derive(Debug, Clone, PartialEq)]
pub struct BridgeReport {
    /// 全部桥接（含不可测）。
    pub bridges: Vec<BridgeFault>,
    /// 覆盖各桥接的测试向量。
    pub patterns: Vec<TestPattern>,
    /// 可测桥接数。
    pub testable: usize,
    /// 覆盖率：`testable / bridges`。
    pub coverage: f64,
    /// 是否对全部 `2^n` 向量做了覆盖矩阵。
    pub exhaustive: bool,
    /// 测试集是否为精确最小覆盖（仅小规模实例尝试）。
    pub optimal: bool,
    /// 是否用 SAT 逐桥接求解（而非枚举向量）。
    pub sat: bool,
}

/// 桥接分析错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum BridgeError {
    /// 电路结构不合法。
    #[error(transparent)]
    Circuit(#[from] CircuitError),
    /// 没有给出任何桥接。
    #[error("桥接列表为空：拒绝在没有任何故障时返回通过")]
    NoPairs,
    /// 网络名不存在。
    #[error("桥接网络不存在：{0}")]
    UnknownNet(String),
    /// 两端是同一网络。
    #[error("桥接两端不能是同一网络：{0}")]
    SameNet(String),
    /// 规模超出穷举预算。
    #[error("桥接分析规模过大：{pairs} 对 × 2^{inputs} 向量，超过 {limit} 次检查")]
    TooLarge {
        /// 桥接对数。
        pairs: usize,
        /// 主输入数。
        inputs: usize,
        /// 检查次数上限。
        limit: usize,
    },
}

struct BridgeResult {
    fault: BridgeFault,
    witness: Option<u64>,
}

fn solve_bridge(
    circuit: &Circuit,
    alg: Algebra,
    pair: &BridgePair,
    order: &[usize],
) -> Result<BridgeResult, BridgeError> {
    let value = matches!(pair.mode, BridgeMode::Or);
    let mut cnf = Cnf::new(
        circuit,
        alg,
        Some(SatDefect::Bridge {
            a: pair.a.clone(),
            b: pair.b.clone(),
            value,
        }),
        order,
    )?;
    cnf.require_good_difference(&pair.a, &pair.b)?;
    cnf.require_output_difference()?;
    let witness = cnf.solve()?;
    Ok(BridgeResult {
        fault: BridgeFault {
            a: pair.a.clone(),
            b: pair.b.clone(),
            mode: pair.mode,
            testable: witness.is_some(),
            witness,
        },
        witness,
    })
}

/// 生成桥接故障的可测性与测试向量。
///
/// 在二进制主输入空间上判定：存在一个向量，使短路后的某个主输出与正常值不同。
/// 规模超过 1,000,000 次检查时返回 [`BridgeError::TooLarge`]；请求的桥接对为空时
/// 返回 [`BridgeError::NoPairs`]，不会把“没检查”报成通过。
pub fn generate_bridge_tests(
    circuit: &Circuit,
    alg: Algebra,
    pairs: &[BridgePair],
) -> Result<BridgeReport, BridgeError> {
    validate(circuit)?;
    if pairs.is_empty() {
        return Err(BridgeError::NoPairs);
    }
    let inputs = circuit.input_count();
    if inputs > 16 {
        return Err(CircuitError::TooManyInputs(inputs).into());
    }
    let vectors = 1u64 << inputs;
    let checks = pairs.len().saturating_mul(vectors as usize);
    if checks > MAX_CHECKS {
        return Err(BridgeError::TooLarge {
            pairs: pairs.len(),
            inputs,
            limit: MAX_CHECKS,
        });
    }
    let mut simulator = Simulator::new(circuit, alg)?;
    let mut targets = Vec::with_capacity(pairs.len());
    for pair in pairs {
        let a = simulator
            .signal_index_checked(&pair.a)
            .ok_or_else(|| BridgeError::UnknownNet(pair.a.clone()))?;
        let b = simulator
            .signal_index_checked(&pair.b)
            .ok_or_else(|| BridgeError::UnknownNet(pair.b.clone()))?;
        if a == b {
            return Err(BridgeError::SameNet(pair.a.clone()));
        }
        targets.push((a, b, pair.mode));
    }
    let outputs = simulator.output_indices().to_vec();
    let exhaustive = checks <= EXHAUSTIVE_CHECKS;
    let mut bridges: Vec<BridgeFault> = pairs
        .iter()
        .map(|pair| BridgeFault {
            a: pair.a.clone(),
            b: pair.b.clone(),
            mode: pair.mode,
            testable: false,
            witness: None,
        })
        .collect();
    let mut by_mask: BTreeMap<u64, Vec<usize>> = BTreeMap::new();

    if exhaustive {
        for mask in 0..vectors {
            let good = simulator.eval_binary(mask, None);
            let good_out: Vec<Ternary> = outputs.iter().map(|&index| good[index]).collect();
            let values: Vec<(Ternary, Ternary)> = targets
                .iter()
                .map(|&(a, b, _)| (good[a], good[b]))
                .collect();
            let mut covers = Vec::new();
            for (index, &(a, b, mode)) in targets.iter().enumerate() {
                let (left, right) = values[index];
                if left == right {
                    continue;
                }
                let forced = mode.forced();
                let bad = simulator.eval_binary_with_overrides(mask, &[(a, forced), (b, forced)]);
                if outputs
                    .iter()
                    .enumerate()
                    .any(|(slot, &signal)| bad[signal] != good_out[slot])
                {
                    bridges[index].testable = true;
                    bridges[index].witness.get_or_insert(mask);
                    covers.push(index);
                }
            }
            if !covers.is_empty() {
                by_mask.insert(mask, covers);
            }
        }
    } else {
        for (index, &(a, b, mode)) in targets.iter().enumerate() {
            for mask in 0..vectors {
                let good = simulator.eval_binary(mask, None);
                if good[a] == good[b] {
                    continue;
                }
                let good_out: Vec<Ternary> = outputs.iter().map(|&signal| good[signal]).collect();
                let forced = mode.forced();
                let bad = simulator.eval_binary_with_overrides(mask, &[(a, forced), (b, forced)]);
                if outputs
                    .iter()
                    .enumerate()
                    .any(|(slot, &signal)| bad[signal] != good_out[slot])
                {
                    bridges[index].testable = true;
                    bridges[index].witness = Some(mask);
                    by_mask.entry(mask).or_default().push(index);
                    break;
                }
            }
        }
    }

    let testable = bridges.iter().filter(|bridge| bridge.testable).count();
    let coverage = testable as f64 / bridges.len() as f64;
    let mut optimal = false;
    let mut patterns: Vec<TestPattern> = Vec::new();
    if exhaustive
        && !by_mask.is_empty()
        && let Some((exact, proven)) =
            crate::sat::coverage::exact_cover(circuit, &by_mask, bridges.len(), 100_000)?
    {
        optimal = proven;
        patterns = exact;
    }
    if !optimal {
        let covered: Vec<bool> = bridges.iter().map(|bridge| bridge.testable).collect();
        patterns = crate::sat::coverage::greedy_cover(circuit, &by_mask, &covered)?;
    }

    Ok(BridgeReport {
        bridges,
        patterns,
        testable,
        coverage,
        exhaustive,
        optimal,
        sat: false,
    })
}

/// 用 SAT 逐桥接生成测试向量；支持最多 64 个主输入。
///
/// 每个桥接要求 good 副本中两端取值不同（短路只在两端不同时产生强制值），
/// 且 faulty 副本至少一个主输出不同。UNSAT 表示不可测（不细分原因）。
pub fn generate_bridge_tests_sat(
    circuit: &Circuit,
    alg: Algebra,
    pairs: &[BridgePair],
) -> Result<BridgeReport, BridgeError> {
    generate_bridge_tests_sat_with_jobs(circuit, alg, pairs, 1)
}

/// 同 [`generate_bridge_tests_sat`]，但按 `jobs` 并行求解（0 = 自动，1 = 串行）。
pub fn generate_bridge_tests_sat_with_jobs(
    circuit: &Circuit,
    alg: Algebra,
    pairs: &[BridgePair],
    jobs: usize,
) -> Result<BridgeReport, BridgeError> {
    validate(circuit)?;
    if pairs.is_empty() {
        return Err(BridgeError::NoPairs);
    }
    let inputs = circuit.input_count();
    if inputs > 64 {
        return Err(CircuitError::BinaryInputLimit {
            max: 64,
            actual: inputs,
        }
        .into());
    }
    if let Some(gate) = circuit.gates.iter().find(|gate| {
        gate.kind == crate::circuit::GateKind::Const && gate.const_value == Some(Ternary::Unknown)
    }) {
        return Err(CircuitError::NonBinaryConstant(gate.output.name().to_string()).into());
    }
    let mut names: BTreeSet<&str> = circuit.inputs.iter().map(|signal| signal.name()).collect();
    names.extend(circuit.gates.iter().map(|gate| gate.output.name()));
    for pair in pairs {
        if pair.a == pair.b {
            return Err(BridgeError::SameNet(pair.a.clone()));
        }
        if !names.contains(pair.a.as_str()) {
            return Err(BridgeError::UnknownNet(pair.a.clone()));
        }
        if !names.contains(pair.b.as_str()) {
            return Err(BridgeError::UnknownNet(pair.b.clone()));
        }
    }

    let order = crate::circuit::topological_order(circuit)?;
    let results =
        trit_core::parallel::map(pairs, jobs, |pair| solve_bridge(circuit, alg, pair, &order))?;
    let mut bridges = Vec::with_capacity(results.len());
    let mut by_mask: BTreeMap<u64, Vec<usize>> = BTreeMap::new();
    for (index, result) in results.into_iter().enumerate() {
        if let Some(mask) = result.witness {
            by_mask.entry(mask).or_default().push(index);
        }
        bridges.push(result.fault);
    }
    let testable = bridges.iter().filter(|bridge| bridge.testable).count();
    let coverage = testable as f64 / bridges.len() as f64;
    let patterns: Vec<TestPattern> = by_mask
        .into_iter()
        .map(|(mask, covers)| TestPattern {
            inputs: circuit
                .inputs
                .iter()
                .enumerate()
                .map(|(index, signal)| {
                    let value = if (mask >> index) & 1 == 1 {
                        Ternary::True
                    } else {
                        Ternary::False
                    };
                    (signal.name().to_string(), value)
                })
                .collect(),
            covers,
            dont_care: Vec::new(),
        })
        .collect();
    Ok(BridgeReport {
        bridges,
        patterns,
        testable,
        coverage,
        exhaustive: false,
        optimal: false,
        sat: true,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::circuit::{Gate, GateKind, Signal};

    fn sig(name: &str) -> Signal {
        Signal::new(name)
    }

    fn xor_circuit() -> Circuit {
        let mut circuit = Circuit::new("xor");
        circuit.add_input(sig("a"));
        circuit.add_input(sig("b"));
        circuit.add_gate(Gate::new(
            GateKind::XorClassic,
            vec![sig("a"), sig("b")],
            sig("y"),
        ));
        circuit.add_output(sig("y"));
        circuit
    }

    fn and_circuit() -> Circuit {
        let mut circuit = Circuit::new("and");
        circuit.add_input(sig("a"));
        circuit.add_input(sig("b"));
        circuit.add_gate(Gate::new(GateKind::And, vec![sig("a"), sig("b")], sig("y")));
        circuit.add_output(sig("y"));
        circuit
    }

    fn pair(a: &str, b: &str, mode: BridgeMode) -> BridgePair {
        BridgePair {
            a: a.to_string(),
            b: b.to_string(),
            mode,
        }
    }

    #[test]
    fn and_bridge_is_detected_only_for_wired_or() {
        let report = generate_bridge_tests(
            &and_circuit(),
            Algebra::Kleene,
            &[
                pair("a", "b", BridgeMode::And),
                pair("a", "b", BridgeMode::Or),
            ],
        )
        .unwrap();
        assert!(
            !report.bridges[0].testable,
            "AND 门里 wired-AND 拉不低已为 0 的输出"
        );
        assert!(report.bridges[1].testable, "wired-OR 应把 0 拉成 1");
        assert_eq!(report.testable, 1);
        assert!((report.coverage - 0.5).abs() < 1e-9);
        assert_eq!(report.patterns[0].covers, vec![1]);
    }

    #[test]
    fn xor_exposes_both_wired_modes() {
        let report = generate_bridge_tests(
            &xor_circuit(),
            Algebra::Kleene,
            &[
                pair("a", "b", BridgeMode::And),
                pair("a", "b", BridgeMode::Or),
            ],
        )
        .unwrap();
        assert!(report.bridges.iter().all(|bridge| bridge.testable));
        assert_eq!(report.testable, 2);
        assert!((report.coverage - 1.0).abs() < 1e-9);
        let covered: usize = report.patterns.iter().map(|p| p.covers.len()).sum();
        assert_eq!(covered, 2, "每个可测桥接应恰好被覆盖一次");
    }

    #[test]
    fn validation_rejects_empty_unknown_and_same_pairs() {
        let circuit = and_circuit();
        assert_eq!(
            generate_bridge_tests(&circuit, Algebra::Kleene, &[]).unwrap_err(),
            BridgeError::NoPairs
        );
        assert_eq!(
            generate_bridge_tests(
                &circuit,
                Algebra::Kleene,
                &[pair("a", "nope", BridgeMode::Or)]
            )
            .unwrap_err(),
            BridgeError::UnknownNet("nope".to_string())
        );
        assert_eq!(
            generate_bridge_tests(&circuit, Algebra::Kleene, &[pair("a", "a", BridgeMode::Or)])
                .unwrap_err(),
            BridgeError::SameNet("a".to_string())
        );

        // SAT 路径必须保持同样的 fail-closed 校验。
        assert_eq!(
            generate_bridge_tests_sat(&circuit, Algebra::Kleene, &[]).unwrap_err(),
            BridgeError::NoPairs
        );
        assert_eq!(
            generate_bridge_tests_sat(
                &circuit,
                Algebra::Kleene,
                &[pair("a", "nope", BridgeMode::Or)]
            )
            .unwrap_err(),
            BridgeError::UnknownNet("nope".to_string())
        );
        assert_eq!(
            generate_bridge_tests_sat(&circuit, Algebra::Kleene, &[pair("a", "a", BridgeMode::Or)])
                .unwrap_err(),
            BridgeError::SameNet("a".to_string())
        );
    }

    #[test]
    fn bridge_json_accepts_short_and_wired_modes() {
        let pairs: Vec<BridgePair> = serde_json::from_str(
            r#"[{"a":"a","b":"b","mode":"and"},{"a":"a","b":"b","mode":"wired-or"}]"#,
        )
        .unwrap();
        assert_eq!(pairs[0].mode, BridgeMode::And);
        assert_eq!(pairs[1].mode, BridgeMode::Or);
    }

    fn verify_sat_bridge(circuit: &Circuit, alg: Algebra, report: &BridgeReport) {
        let mut simulator = Simulator::new(circuit, alg).unwrap();
        let outputs = simulator.output_indices().to_vec();
        let mut seen = vec![0usize; report.bridges.len()];
        for pattern in &report.patterns {
            for &index in &pattern.covers {
                seen[index] += 1;
                let bridge = &report.bridges[index];
                let mask = bridge.witness.expect("covered bridge has witness");
                let a = simulator.signal_index_checked(&bridge.a).unwrap();
                let b = simulator.signal_index_checked(&bridge.b).unwrap();
                let good = simulator.eval_binary(mask, None).to_vec();
                assert_ne!(good[a], good[b], "桥接前提：两端必须不同");
                let forced = bridge.mode.forced();
                let bad = simulator
                    .eval_binary_with_overrides(mask, &[(a, forced), (b, forced)])
                    .to_vec();
                assert!(
                    outputs.iter().any(|&slot| good[slot] != bad[slot]),
                    "SAT witness 没有暴露桥接 {index}"
                );
            }
        }
        for (index, bridge) in report.bridges.iter().enumerate() {
            assert_eq!(
                seen[index],
                if bridge.testable { 1 } else { 0 },
                "桥接 {index} 覆盖次数"
            );
        }
    }

    #[test]
    fn sat_bridge_matches_exhaustive_for_small_circuits() {
        let cases: Vec<(Circuit, Vec<BridgePair>)> = vec![
            (
                and_circuit(),
                vec![
                    pair("a", "b", BridgeMode::And),
                    pair("a", "b", BridgeMode::Or),
                ],
            ),
            (
                xor_circuit(),
                vec![
                    pair("a", "b", BridgeMode::And),
                    pair("a", "b", BridgeMode::Or),
                ],
            ),
            (
                and_circuit(),
                vec![
                    pair("a", "y", BridgeMode::And),
                    pair("a", "y", BridgeMode::Or),
                ],
            ),
        ];
        for (circuit, pairs) in cases {
            let exhaustive = generate_bridge_tests(&circuit, Algebra::Kleene, &pairs).unwrap();
            let sat = generate_bridge_tests_sat(&circuit, Algebra::Kleene, &pairs).unwrap();
            assert!(sat.sat);
            assert_eq!(sat.bridges.len(), exhaustive.bridges.len());
            for (left, right) in sat.bridges.iter().zip(&exhaustive.bridges) {
                assert_eq!(
                    (&left.a, &left.b, left.mode),
                    (&right.a, &right.b, right.mode)
                );
                assert_eq!(left.testable, right.testable, "{}--{}", left.a, left.b);
            }
            verify_sat_bridge(&circuit, Algebra::Kleene, &sat);
        }
    }

    fn and_chain(circuit: &mut Circuit, start: usize, end: usize, prefix: &str) -> String {
        let mut previous = format!("i{start}");
        for index in start + 1..end {
            let output = format!("{prefix}{index}");
            circuit.add_gate(Gate::new(
                GateKind::And,
                vec![sig(&previous), sig(&format!("i{index}"))],
                sig(&output),
            ));
            previous = output;
        }
        previous
    }

    #[test]
    fn sat_bridge_handles_more_than_sixteen_inputs() {
        let mut circuit = Circuit::new("bridge20");
        for index in 0..20 {
            circuit.add_input(sig(&format!("i{index}")));
        }
        let left = and_chain(&mut circuit, 0, 10, "n");
        let right = and_chain(&mut circuit, 10, 20, "m");
        circuit.add_gate(Gate::new(
            GateKind::And,
            vec![sig(&left), sig(&right)],
            sig("y"),
        ));
        circuit.add_output(sig("y"));
        let pairs = [
            pair(&left, &right, BridgeMode::And),
            pair(&left, &right, BridgeMode::Or),
        ];
        let report = generate_bridge_tests_sat(&circuit, Algebra::Kleene, &pairs).unwrap();
        assert_eq!(report.testable, 1, "wired-AND 不可测，wired-OR 可测");
        verify_sat_bridge(&circuit, Algebra::Kleene, &report);
    }

    #[test]
    fn sat_bridge_rejects_x_constant_and_too_many_inputs() {
        let x =
            crate::netlist::parse_netlist("input a\nconst X x\nbuf a out\noutput out\n").unwrap();
        let error =
            generate_bridge_tests_sat(&x, Algebra::Kleene, &[pair("a", "x", BridgeMode::Or)])
                .unwrap_err();
        assert!(matches!(
            error,
            BridgeError::Circuit(CircuitError::NonBinaryConstant(_))
        ));

        let mut wide = Circuit::new("wide");
        for index in 0..65 {
            wide.add_input(sig(&format!("i{index}")));
        }
        wide.add_gate(Gate::new(GateKind::Buf, vec![sig("i0")], sig("out")));
        wide.add_output(sig("out"));
        let error =
            generate_bridge_tests_sat(&wide, Algebra::Kleene, &[pair("i0", "i1", BridgeMode::Or)])
                .unwrap_err();
        assert!(matches!(
            error,
            BridgeError::Circuit(CircuitError::BinaryInputLimit { max: 64, .. })
        ));
    }
}

#[cfg(test)]
mod parallel_tests {
    use super::*;
    use crate::circuit::{Gate, GateKind, Signal};

    fn sig(name: &str) -> Signal {
        Signal::new(name)
    }

    #[test]
    fn sat_jobs_match_serial() {
        let mut circuit = Circuit::new("parallel_bridge");
        for index in 0..8 {
            circuit.add_input(sig(&format!("i{index}")));
        }
        let mut previous = sig("i0");
        for index in 1..8 {
            let output = if index == 7 {
                sig("out")
            } else {
                sig(&format!("n{index}"))
            };
            circuit.add_gate(Gate::new(
                GateKind::And,
                vec![previous, sig(&format!("i{index}"))],
                output.clone(),
            ));
            previous = output;
        }
        circuit.add_output(sig("out"));
        let pairs: Vec<BridgePair> = (0..8)
            .map(|index| BridgePair {
                a: format!("i{index}"),
                b: "out".to_string(),
                mode: if index % 2 == 0 {
                    BridgeMode::Or
                } else {
                    BridgeMode::And
                },
            })
            .collect();
        let serial =
            generate_bridge_tests_sat_with_jobs(&circuit, Algebra::Kleene, &pairs, 1).unwrap();
        let parallel =
            generate_bridge_tests_sat_with_jobs(&circuit, Algebra::Kleene, &pairs, 4).unwrap();
        assert_eq!(serial, parallel);
    }
}
