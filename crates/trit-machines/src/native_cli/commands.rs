//! Subcommand bodies for the `native` CLI.

use std::fs;

use trit_machines::native::synth::bound::lower_bound;
use trit_machines::native::synth::{
    K3_ROUNDS, K3Equivalence, k3_candidate_9, k3_candidate_13, k3_chain_program, k3_targets,
    search_template, verify_k3,
};
use trit_machines::native::{
    Fault, LANES, MEM_WORDS, Machine, Op, REGS, Trit, TritWord, assemble, decode, disassemble,
    encode,
};

fn read_source(path: &str) -> Result<String, String> {
    fs::read_to_string(path).map_err(|err| format!("读不到源文件 {path}：{err}"))
}

fn hex_encode(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len() * 2);
    for byte in bytes {
        out.push_str(&format!("{byte:02x}"));
    }
    out
}

fn hex_decode(raw: &str) -> Result<Vec<u8>, String> {
    let compact: String = raw.chars().filter(|c| !c.is_whitespace()).collect();
    if !compact.len().is_multiple_of(2) {
        return Err("十六进制字节串长度必须为偶数".to_string());
    }
    let digits: Vec<u8> = compact.bytes().collect();
    let mut bytes = Vec::with_capacity(digits.len() / 2);
    for pair in digits.chunks(2) {
        let text = std::str::from_utf8(pair).map_err(|_| "十六进制串不是 UTF-8".to_string())?;
        let byte = u8::from_str_radix(text, 16).map_err(|_| format!("非法十六进制字节：{text}"))?;
        bytes.push(byte);
    }
    Ok(bytes)
}

fn trit_char(value: Trit) -> char {
    match value {
        Trit::Neg => 'N',
        Trit::Zero => 'Z',
        Trit::Pos => 'P',
    }
}

fn word_string(word: TritWord) -> String {
    word.to_lanes().iter().map(|t| trit_char(*t)).collect()
}

fn parse_word(raw: &str) -> Result<TritWord, String> {
    let mut lanes = Vec::new();
    for c in raw.chars() {
        let value = match c {
            'N' | 'n' | '-' => Trit::Neg,
            'Z' | 'z' | '0' => Trit::Zero,
            'P' | 'p' | '+' | '1' => Trit::Pos,
            _ => return Err(format!("非法三值字符：{c}（只允许 N/Z/P）")),
        };
        lanes.push(value);
        if lanes.len() > LANES {
            return Err(format!("内存字最多 {LANES} 个 lane"));
        }
    }
    if lanes.is_empty() {
        return Err("内存字不能为空".to_string());
    }
    Ok(TritWord::from_slice(&lanes))
}

pub(super) fn asm_cmd(args: &[String]) -> Result<(), String> {
    let path = args
        .first()
        .ok_or_else(|| "native asm 需要源文件路径".to_string())?;
    let ops = assemble(&read_source(path)?).map_err(|err| err.to_string())?;
    let bytes = encode(&ops).map_err(|err| format!("编码失败：{err:?}"))?;
    let obj = serde_json::json!({
        "instructions": ops.len(),
        "bytes": bytes.len(),
        "hex": hex_encode(&bytes),
    });
    println!("{}", serde_json::to_string_pretty(&obj).unwrap_or_default());
    Ok(())
}

pub(super) fn disasm_cmd(args: &[String]) -> Result<(), String> {
    let hex = args
        .first()
        .ok_or_else(|| "native disasm 需要十六进制字节串".to_string())?;
    let bytes = hex_decode(hex)?;
    let ops = decode(&bytes).map_err(|err| format!("解码失败：{err:?}"))?;
    print!("{}", disassemble(&ops));
    Ok(())
}

fn fault_name(fault: Fault) -> &'static str {
    match fault {
        Fault::PcOutOfBounds => "PcOutOfBounds",
        Fault::RegisterOutOfRange => "RegisterOutOfRange",
        Fault::AddressOutOfRange => "AddressOutOfRange",
        Fault::StepLimit => "StepLimit",
    }
}

pub(super) fn run_cmd(args: &[String]) -> Result<(), String> {
    let mut path: Option<&str> = None;
    let mut fuel: u64 = 1024;
    let mut words: Vec<(usize, TritWord)> = Vec::new();
    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--fuel" => {
                i += 1;
                let raw = args.get(i).ok_or_else(|| "--fuel 缺少参数".to_string())?;
                fuel = raw
                    .parse()
                    .map_err(|_| format!("--fuel 不是非负整数：{raw}"))?;
            }
            "--mem" => {
                i += 1;
                let raw = args.get(i).ok_or_else(|| "--mem 缺少参数".to_string())?;
                let (addr_text, lanes_text) = raw
                    .split_once('=')
                    .ok_or_else(|| format!("--mem 应写成 ADDR=NZP：{raw}"))?;
                let addr: usize = addr_text
                    .parse()
                    .map_err(|_| format!("内存地址不是整数：{addr_text}"))?;
                if addr >= MEM_WORDS {
                    return Err(format!("内存地址超出范围（0..{}）：{addr}", MEM_WORDS - 1));
                }
                words.push((addr, parse_word(lanes_text)?));
            }
            other if other.starts_with("--") => return Err(format!("未知选项：{other}")),
            other => {
                if path.replace(other).is_some() {
                    return Err("native run 只接受一个源文件路径".to_string());
                }
            }
        }
        i += 1;
    }
    let path = path.ok_or_else(|| "native run 需要源文件路径".to_string())?;
    let ops = assemble(&read_source(path)?).map_err(|err| err.to_string())?;
    let mut machine = Machine::new();
    for (addr, word) in words {
        machine.set_mem(addr, word);
    }
    let report = machine
        .run(&ops, fuel)
        .map_err(|fault| format!("运行失败：{}", fault_name(fault)))?;
    let regs: Vec<String> = (0..REGS).map(|i| word_string(machine.reg(i))).collect();
    let memory_nonzero: Vec<serde_json::Value> = machine
        .memory()
        .iter()
        .enumerate()
        .filter(|(_, word)| **word != TritWord::ZERO)
        .map(|(addr, word)| serde_json::json!({"addr": addr, "lanes": word_string(*word)}))
        .collect();
    let obj = serde_json::json!({
        "steps": report.steps,
        "flag": trit_char(report.flag).to_string(),
        "halted": report.halted,
        "regs": regs,
        "memory_nonzero": memory_nonzero,
    });
    println!("{}", serde_json::to_string_pretty(&obj).unwrap_or_default());
    Ok(())
}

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
        "hex": hex_encode(&bytes),
    }))
}

pub(super) fn synth_cmd(args: &[String]) -> Result<(), String> {
    let mut with_bound = false;
    for arg in args {
        match arg.as_str() {
            "--bound" => with_bound = true,
            other => return Err(format!("未知选项：{other}")),
        }
    }
    let targets = k3_targets(K3_ROUNDS);
    let search = search_template();
    let candidate13 = k3_candidate_13();
    let candidate9 = k3_candidate_9();
    let equivalence13 = verify_k3(&candidate13).map_err(|fault| format!("复验失败：{fault:?}"))?;
    let equivalence9 = verify_k3(&candidate9).map_err(|fault| format!("复验失败：{fault:?}"))?;
    let bitplanes = |column: trit_machines::native::synth::Column| {
        let (pos, neg) = column.bits();
        serde_json::json!({"pos": format!("0x{pos:08x}"), "neg": format!("0x{neg:08x}")})
    };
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
        "original": program_json(&k3_chain_program(K3_ROUNDS))?,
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
