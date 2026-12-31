//! `native synth` JSON report.

use trit_machines::native::synth::bool_net::verify_bool_network;
use trit_machines::native::synth::bound::lower_bound;
use trit_machines::native::synth::quick::QuickTable;
use trit_machines::native::synth::{
    K3_ROUNDS, K3Equivalence, k3_candidate_9, k3_candidate_13, k3_chain_program, k3_targets,
    search_template, verify_k3,
};
use trit_machines::native::{Op, encode};

fn equivalence_json(report: K3Equivalence) -> serde_json::Value {
    serde_json::json!({
        "r0": report.r0,
        "r3": report.r3,
        "r4": report.r4,
        "r5": report.r5,
        "memory": report.memory,
        "preserved": report.preserved,
        "full": report.full(),
        "output_only": report.output_only(),
    })
}

fn program_json(program: &[Op]) -> Result<serde_json::Value, String> {
    let bytes = encode(program).map_err(|err| format!("编码失败：{err:?}"))?;
    Ok(serde_json::json!({
        "instructions": program.len(),
        "bytes": bytes.len(),
        "hex": super::hex_encode(&bytes),
    }))
}

fn bool_network_json() -> serde_json::Value {
    let report = verify_bool_network();
    let tables: String = report
        .tables
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect();
    serde_json::json!({
        "nodes": report.nodes,
        "blocks": report.blocks,
        "tables": tables,
        "legal_local": report.legal_local,
        "random_vectors": report.random_vectors,
        "placed_vectors": report.placed_vectors,
        "checked": report.checked(),
        "mismatches": report.mismatches,
        "passed": report.passed(),
    })
}

pub(crate) fn synth_cmd(args: &[String]) -> Result<(), String> {
    let mut with_bound = false;
    for arg in args {
        match arg.as_str() {
            "--bound" => with_bound = true,
            other => return Err(format!("未知选项：{other}")),
        }
    }
    let targets = k3_targets(K3_ROUNDS);
    let search = search_template();
    let original = k3_chain_program(K3_ROUNDS);
    let candidate13 = k3_candidate_13();
    let candidate9 = k3_candidate_9();
    let equivalence13 = verify_k3(&candidate13).map_err(|fault| format!("复验失败：{fault:?}"))?;
    let equivalence9 = verify_k3(&candidate9).map_err(|fault| format!("复验失败：{fault:?}"))?;
    let bitplanes = |column: trit_machines::native::synth::Column| {
        let (pos, neg) = column.bits();
        serde_json::json!({"pos": format!("0x{pos:08x}"), "neg": format!("0x{neg:08x}")})
    };
    let quick = QuickTable::for_k3_chain(&original);
    let quick_entries: Vec<serde_json::Value> = quick
        .iter()
        .flat_map(QuickTable::entries)
        .map(|(start, span, replacement)| {
            serde_json::json!({"start": start, "span": span, "replacement": replacement})
        })
        .collect();
    let mut obj = serde_json::json!({
        "rounds": K3_ROUNDS,
        "targets": {
            "r0": bitplanes(targets.r0),
            "r3": bitplanes(targets.r3),
            "r4": bitplanes(targets.r4),
            "r5": bitplanes(targets.r5),
        },
        "template": {
            "tested": search.tested,
            "distinct_outputs": search.distinct_outputs,
            "round23_hits": search.round23_hits,
            "round24_hits": search.round24_hits,
            "four_output_hits": search.four_output_hits,
            "appended_last_round_hits": search.appended_last_round_hits,
        },
        "bool_network": bool_network_json(),
        "quick_fragment": {
            "available": quick.is_some(),
            "entries": quick_entries,
        },
        "original": program_json(&original)?,
        "candidate13": {
            "program": program_json(&candidate13)?,
            "equivalence": equivalence_json(equivalence13),
        },
        "candidate9": {
            "program": program_json(&candidate9)?,
            "equivalence": equivalence_json(equivalence9),
        },
    });
    if with_bound {
        let report = lower_bound();
        let layers: Vec<serde_json::Value> = report
            .layers
            .iter()
            .map(|row| {
                serde_json::json!({
                    "new_values": row.new_values,
                    "states": row.states,
                    "functions": row.functions,
                    "target_hits": row.target_hits,
                })
            })
            .collect();
        obj["lower_bound"] = serde_json::json!({
            "layers": layers,
            "closure": {
                "none": report.closure_by_mask[0],
                "r4_only": report.closure_by_mask[0b0100],
                "r0_r4_r5": report.closure_by_mask[0b1101],
                "all_four": report.closure_by_mask[0b1111],
            },
            "distinct_pairs": report.distinct_pairs,
            "pair_evaluations": report.pair_evaluations,
            "target_pairs": report.target_pairs,
            "states_hit_by_target_pairs": report.states_hit_by_target_pairs,
        });
    }
    println!("{}", serde_json::to_string_pretty(&obj).unwrap_or_default());
    Ok(())
}
