//! 故障注入的复算口径：三种网表形状 × 两个规模，打印 `analyze_faults` 的墙钟。
//!
//! 对应 `docs/engineering/BUILD-PERF.md` §12 的读数表。用法：
//! `cargo run --release -p trit-circuit --example fault_bench`
//!
//! 三种形状刻意覆盖锥大小的两端：`chain` 每道门都通向主输出（锥 = 整段后缀，
//! 是最坏情况）；`random` 扇入稀疏且大半是死逻辑（锥通常只有一两道门）；
//! `layered` 是常见的分层网表。
use std::time::Instant;

use trit_circuit::circuit::{Circuit, Gate, GateKind, Signal, analyze_faults};
use trit_core::algebra::Algebra;

fn sig(name: &str) -> Signal {
    Signal::new(name)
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
        circuit.add_gate(Gate::new(kind, vec![sig(&a), sig(&b)], sig(&out)));
        last = out;
    }
    circuit.add_gate(Gate::new(GateKind::Buf, vec![sig(&last)], sig("y")));
    circuit.add_output(sig("y"));
    circuit
}

fn random(inputs: usize, gates: usize, seed: u64) -> Circuit {
    let mut circuit = Circuit::new("random");
    for index in 0..inputs {
        circuit.add_input(sig(&format!("v{index}")));
    }
    let mut state = seed | 1;
    let mut next = || {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        state
    };
    for index in 0..gates {
        let pool = inputs + index;
        let a = next() as usize % pool;
        let b = next() as usize % pool;
        let name = |slot: usize| {
            if slot < inputs {
                format!("v{slot}")
            } else {
                format!("n{}", slot - inputs)
            }
        };
        let kind = match next() % 4 {
            0 => GateKind::And,
            1 => GateKind::Or,
            2 => GateKind::Xor,
            _ => GateKind::Buf,
        };
        let ins = if kind == GateKind::Buf {
            vec![sig(&name(a))]
        } else {
            vec![sig(&name(a)), sig(&name(b))]
        };
        circuit.add_gate(Gate::new(kind, ins, sig(&format!("n{index}"))));
    }
    circuit.add_gate(Gate::new(
        GateKind::Buf,
        vec![sig(&format!("n{}", gates - 1))],
        sig("y"),
    ));
    circuit.add_output(sig("y"));
    circuit
}

fn layered(inputs: usize, layers: usize, width: usize, seed: u64) -> Circuit {
    let mut circuit = Circuit::new("layered");
    for index in 0..inputs {
        circuit.add_input(sig(&format!("v{index}")));
    }
    let mut state = seed | 1;
    let mut next = || {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        state
    };
    let mut prev: Vec<String> = (0..inputs).map(|i| format!("v{i}")).collect();
    for layer in 0..layers {
        let mut current = Vec::with_capacity(width);
        for slot in 0..width {
            let a = next() as usize % prev.len();
            let b = next() as usize % prev.len();
            let name = format!("l{layer}n{slot}");
            let kind = match next() % 3 {
                0 => GateKind::And,
                1 => GateKind::Or,
                _ => GateKind::Xor,
            };
            circuit.add_gate(Gate::new(
                kind,
                vec![sig(&prev[a]), sig(&prev[b])],
                sig(&name),
            ));
            current.push(name);
        }
        prev = current;
    }
    circuit.add_gate(Gate::new(
        GateKind::Buf,
        vec![sig(prev.last().expect("层非空"))],
        sig("y"),
    ));
    circuit.add_output(sig("y"));
    circuit
}

fn main() {
    for (label, circuit) in [
        ("chain-1000", chain(10, 1000)),
        ("chain-3000", chain(10, 3000)),
        ("random-1000", random(10, 1000, 7)),
        ("random-3000", random(10, 3000, 11)),
        ("layered-10x300", layered(10, 10, 300, 5)),
        ("layered-20x150", layered(10, 20, 150, 9)),
    ] {
        let start = Instant::now();
        let faults = analyze_faults(&circuit, Algebra::Kleene).expect("faults");
        let elapsed = start.elapsed();
        let observable = faults.iter().filter(|f| f.observable).count();
        println!(
            "{label}: gates={} faults={} observable={} {:.3}s",
            circuit.gates.len(),
            faults.len(),
            observable,
            elapsed.as_secs_f64()
        );
    }
}
