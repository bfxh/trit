//! `trit-machines native ...` CLI: assemble, disassemble, and run NTVM-1 text.

use std::fs;

use trit_machines::native::{
    Fault, LANES, MEM_WORDS, Machine, REGS, Trit, TritWord, assemble, decode, disassemble, encode,
};

fn usage() -> String {
    "用法：trit-machines native <asm FILE|disasm HEX|run FILE [--fuel N] [--mem ADDR=NZP]>"
        .to_string()
}

pub fn run(args: &[String]) -> Result<(), String> {
    match args.first().map(String::as_str) {
        Some("asm") => asm_cmd(&args[1..]),
        Some("disasm") => disasm_cmd(&args[1..]),
        Some("run") => run_cmd(&args[1..]),
        _ => Err(usage()),
    }
}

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

fn asm_cmd(args: &[String]) -> Result<(), String> {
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

fn disasm_cmd(args: &[String]) -> Result<(), String> {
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

fn run_cmd(args: &[String]) -> Result<(), String> {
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
