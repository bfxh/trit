//! 64 行一块的位并行真值表仿真。
//!
//! 逐行 `propagate` 的代价是 `3^n × (validate + 拓扑排序 + 字符串 BTreeMap)`；
//! 这里把同一张网表的仿真做一次编译：名字只查一遍、拓扑序只排一遍，然后按
//! 64 行为一块，把每个信号压成 `pos` / `neg` 两根位平面。内存只跟信号数有关
//! （`16 B × 信号数`），不跟行数有关；12 输入 / 531,441 行也只占几十 KB。
//!
//! 行序与 `trit-build::bitplan` 一致：code 以 3 为基，第一个主输入是最低位，
//! 0 / 1 / 2 分别对应 `False` / `Unknown` / `True`。

use std::collections::HashMap;

use trit_core::value::Ternary;
use trit_core::{Algebra, limits::LimitError};

use super::super::graph::topological_order;
use super::super::types::{Circuit, CircuitError};
use super::super::validate::validate;

mod analysis;
mod eval;
mod fault;
mod ternary;
use self::{eval::eval_gates, ternary::fill_ternary_planes};
pub(crate) use {analysis::output_domains, fault::detect_faults_bitplan};

const ROWS: usize = 64;

/// 一个信号在 64 行窗口里的两根位平面。
#[derive(Clone, Copy, Default, PartialEq, Eq)]
struct Plane {
    /// 该位为 1 表示 `True`。
    pos: u64,
    /// 该位为 1 表示 `False`；`pos` 与 `neg` 都为 0 表示 `Unknown`。
    neg: u64,
}

impl Plane {
    fn constant(value: Ternary) -> Self {
        match value {
            Ternary::True => Self {
                pos: u64::MAX,
                neg: 0,
            },
            Ternary::False => Self {
                pos: 0,
                neg: u64::MAX,
            },
            Ternary::Unknown => Self::default(),
        }
    }

    /// 取某种三值状态的行掩码：0 = False，1 = Unknown，2 = True。
    fn select(self, state: usize) -> u64 {
        match state {
            0 => self.neg,
            2 => self.pos,
            _ => !(self.pos | self.neg),
        }
    }
}

struct CompiledGate {
    /// 在原 `circuit.gates` 里的下标（故障注入按声明序定位）。
    original: usize,
    /// `a*3+b` 为下标的 9 项真值表；一元门只用前 3 项。
    lut: [Ternary; 9],
    inputs: [usize; 2],
    arity: usize,
    output: usize,
    const_value: Ternary,
}

struct Compiled {
    input_slots: Vec<usize>,
    output_slots: Vec<usize>,
    signal_count: usize,
    gates: Vec<CompiledGate>,
    /// 原门下标 → `gates` 里的拓扑序下标。
    original_to_compiled: Vec<usize>,
    count: usize,
}

/// 一张按主输出给出的真值表（行序见模块文档）。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NamedTable {
    /// 主输出名。
    pub name: String,
    /// 逐行取值。
    pub values: Vec<Ternary>,
}

fn compile(circuit: &Circuit, alg: Algebra) -> Result<Compiled, CircuitError> {
    validate(circuit)?;
    let order = topological_order(circuit)?;
    let mut index: HashMap<&str, usize> = HashMap::new();
    let mut next = 0usize;
    for input in &circuit.inputs {
        if !index.contains_key(input.name()) {
            index.insert(input.name(), next);
            next += 1;
        }
    }
    for gate in &circuit.gates {
        if !index.contains_key(gate.output.name()) {
            index.insert(gate.output.name(), next);
            next += 1;
        }
    }
    let input_slots = circuit
        .inputs
        .iter()
        .map(|signal| index[signal.name()])
        .collect();
    let output_slots = circuit
        .outputs
        .iter()
        .map(|signal| index[signal.name()])
        .collect();
    let mut gates = Vec::with_capacity(order.len());
    let mut original_to_compiled = vec![usize::MAX; circuit.gates.len()];
    for original in order {
        original_to_compiled[original] = gates.len();
        let gate = &circuit.gates[original];
        let arity = gate.kind.arity();
        let mut lut = [Ternary::False; 9];
        match arity {
            0 => lut[0] = gate.const_value.unwrap_or(Ternary::False),
            1 => {
                for (state, slot) in lut.iter_mut().take(3).enumerate() {
                    *slot = gate.kind.eval(&[Ternary::from_index(state)], alg);
                }
            }
            _ => {
                for (state, slot) in lut.iter_mut().enumerate() {
                    *slot = gate.kind.eval(
                        &[
                            Ternary::from_index(state / 3),
                            Ternary::from_index(state % 3),
                        ],
                        alg,
                    );
                }
            }
        }
        gates.push(CompiledGate {
            original,
            lut,
            inputs: if arity == 0 {
                [0, 0]
            } else {
                [
                    index[gate.inputs[0].name()],
                    gate.inputs.get(1).map_or(0, |signal| index[signal.name()]),
                ]
            },
            arity,
            output: index[gate.output.name()],
            const_value: gate.const_value.unwrap_or(Ternary::False),
        });
    }
    let count = circuit.combination_count()?.try_into().map_err(|_| {
        CircuitError::Limit(LimitError::CountOverflow {
            vars: circuit.inputs.len(),
        })
    })?;
    Ok(Compiled {
        input_slots,
        output_slots,
        signal_count: next,
        gates,
        original_to_compiled,
        count,
    })
}

fn run(compiled: &Compiled, wanted: &[usize]) -> Vec<Vec<Ternary>> {
    let mut tables: Vec<Vec<Ternary>> = wanted
        .iter()
        .map(|_| Vec::with_capacity(compiled.count))
        .collect();
    let mut planes = vec![Plane::default(); compiled.signal_count];
    let mut digits = vec![0u8; compiled.input_slots.len()];
    let mut start = 0usize;
    while start < compiled.count {
        let rows = (compiled.count - start).min(ROWS);
        fill_ternary_planes(compiled, start, rows, &mut planes, &mut digits);
        eval_gates(compiled, &mut planes, None);
        for (table, &slot) in tables.iter_mut().zip(wanted) {
            let plane = planes[slot];
            table.extend((0..rows).map(|row| {
                let bit = 1u64 << row;
                if plane.pos & bit != 0 {
                    Ternary::True
                } else if plane.neg & bit != 0 {
                    Ternary::False
                } else {
                    Ternary::Unknown
                }
            }));
        }
        start += rows;
    }
    tables
}

/// 仿真全部主输出，返回按 `circuit.outputs` 顺序排列的真值表。
pub fn simulate_outputs(circuit: &Circuit, alg: Algebra) -> Result<Vec<NamedTable>, CircuitError> {
    let compiled = compile(circuit, alg)?;
    let tables = run(&compiled, &compiled.output_slots);
    Ok(circuit
        .outputs
        .iter()
        .zip(tables)
        .map(|(signal, values)| NamedTable {
            name: signal.name().to_string(),
            values,
        })
        .collect())
}

/// 仿真单个主输出；名字不在 `circuit.outputs` 里时返回 `Ok(None)`。
pub fn simulate_output(
    circuit: &Circuit,
    output: &str,
    alg: Algebra,
) -> Result<Option<Vec<Ternary>>, CircuitError> {
    let Some(slot) = circuit
        .outputs
        .iter()
        .position(|signal| signal.name() == output)
    else {
        return Ok(None);
    };
    let compiled = compile(circuit, alg)?;
    let signal = compiled.output_slots[slot];
    let tables = run(&compiled, &[signal]);
    Ok(Some(tables.into_iter().next().expect("请求了一个输出")))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::circuit::GateKind;
    use std::collections::BTreeSet;
    use trit_core::value::Ternary::*;

    fn sig(name: &str) -> crate::circuit::Signal {
        crate::circuit::Signal::new(name)
    }

    fn chain(inputs: usize, gates: usize) -> Circuit {
        let mut circuit = Circuit::new("chain");
        for index in 0..inputs {
            circuit.add_input(sig(&format!("v{index}")));
        }
        let mut last = "v0".to_string();
        for index in 0..gates {
            let a = last.clone();
            let b = format!("v{}", index % inputs);
            let out = format!("n{index}");
            let kind = match index % 5 {
                0 => GateKind::And,
                1 => GateKind::Or,
                2 => GateKind::Xor,
                3 => GateKind::Nand,
                _ => GateKind::Nor,
            };
            circuit.add_gate(crate::circuit::Gate::new(
                kind,
                vec![sig(&a), sig(&b)],
                sig(&out),
            ));
            last = out;
        }
        circuit.add_gate(crate::circuit::Gate::new(
            GateKind::Buf,
            vec![sig(&last)],
            sig("y"),
        ));
        circuit.add_output(sig("y"));
        circuit
    }

    fn scalar_row(circuit: &Circuit, code: usize, alg: Algebra) -> BTreeMap<String, Ternary> {
        let mut assignment = BTreeMap::new();
        let mut rest = code;
        for input in &circuit.inputs {
            let value = match rest % 3 {
                0 => Ternary::False,
                1 => Ternary::Unknown,
                _ => Ternary::True,
            };
            rest /= 3;
            assignment.insert(input.name().to_string(), value);
        }
        super::super::propagate(circuit, &assignment, alg)
            .expect("scalar propagate")
            .signals
    }

    use std::collections::BTreeMap;

    #[test]
    fn matches_scalar_propagate_on_all_rows() {
        for inputs in 1..=5 {
            for gates in [1, 3, 8, 17] {
                let circuit = chain(inputs, gates);
                for alg in [Algebra::Kleene, Algebra::Lukasiewicz, Algebra::Bochvar] {
                    let table = simulate_output(&circuit, "y", alg)
                        .expect("table")
                        .expect("输出 y 存在");
                    assert_eq!(table.len(), 3usize.pow(inputs as u32));
                    for (code, expected) in table.iter().enumerate() {
                        let scalar = scalar_row(&circuit, code, alg);
                        assert_eq!(
                            scalar["y"], *expected,
                            "inputs={inputs} gates={gates} alg={alg:?} code={code}"
                        );
                    }
                }
            }
        }
    }

    #[test]
    fn output_domains_match_scalar_enumeration() {
        let circuit = chain(4, 9);
        for alg in [Algebra::Kleene, Algebra::Lukasiewicz, Algebra::Bochvar] {
            let (unknown, domains) = output_domains(&circuit, alg).expect("domains");
            let mut expected = BTreeSet::new();
            let mut expected_unknown = 0u64;
            for code in 0..3usize.pow(4) {
                let scalar = scalar_row(&circuit, code, alg);
                let value = scalar["y"];
                expected.insert(value);
                if value.is_unknown() {
                    expected_unknown += 1;
                }
            }
            assert_eq!(domains.len(), 1);
            assert_eq!(domains[0], expected, "alg={alg:?}");
            assert_eq!(unknown, expected_unknown, "alg={alg:?}");
        }
    }

    #[test]
    fn full_table_matches_one_output() {
        let circuit = chain(4, 9);
        let all = simulate_outputs(&circuit, Algebra::Kleene).expect("all");
        assert_eq!(all.len(), 1);
        assert_eq!(
            all[0].values,
            simulate_output(&circuit, "y", Algebra::Kleene)
                .expect("one")
                .expect("输出 y 存在")
        );
        assert_eq!(all[0].name, "y");
    }

    #[test]
    fn passthrough_and_constants() {
        let mut circuit = Circuit::new("pass");
        circuit.add_input(sig("a"));
        circuit.add_output(sig("a"));
        assert_eq!(
            simulate_output(&circuit, "a", Algebra::Kleene)
                .unwrap()
                .unwrap(),
            vec![False, Unknown, True]
        );

        let mut constant = Circuit::new("const");
        constant.add_gate(crate::circuit::Gate::constant(True, sig("y")));
        constant.add_output(sig("y"));
        assert_eq!(
            simulate_output(&constant, "y", Algebra::Kleene)
                .unwrap()
                .unwrap(),
            vec![True]
        );
    }

    #[test]
    fn unknown_output_is_an_error() {
        let circuit = chain(2, 1);
        assert_eq!(
            simulate_output(&circuit, "ghost", Algebra::Kleene).unwrap(),
            None
        );
    }

    #[test]
    fn tail_chunk_is_masked() {
        // 4 输入 = 81 行：最后一块只有 17 行，不能把越界位带进输出。
        let circuit = chain(4, 6);
        let table = simulate_output(&circuit, "y", Algebra::Kleene)
            .unwrap()
            .unwrap();
        assert_eq!(table.len(), 81);
    }
    #[test]
    fn analyze_fault_witness_is_first_mask() {
        let mut circuit = Circuit::new("and");
        circuit.add_input(sig("a"));
        circuit.add_input(sig("b"));
        circuit.add_gate(crate::circuit::Gate::new(
            GateKind::And,
            vec![sig("a"), sig("b")],
            sig("out"),
        ));
        circuit.add_output(sig("out"));
        let report = crate::circuit::analyze(&circuit, Algebra::Kleene).unwrap();
        let sa0 = report
            .faults
            .iter()
            .find(|f| f.gate == "out" && f.input == "a" && f.stuck_at == Ternary::False)
            .expect("应有 out/a SA-0");
        let sa1 = report
            .faults
            .iter()
            .find(|f| f.gate == "out" && f.input == "a" && f.stuck_at == Ternary::True)
            .expect("应有 out/a SA-1");
        assert_eq!(sa0.witness, Some(3), "a=1,b=1 是第一个能区分 SA-0 的向量");
        assert_eq!(sa1.witness, Some(2), "a=0,b=1 是第一个能区分 SA-1 的向量");
    }
}
