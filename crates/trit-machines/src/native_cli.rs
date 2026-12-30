//! `trit-machines native ...` CLI: assemble, disassemble, run and synthesize NTVM-1 text.

mod commands;

fn usage() -> String {
    "用法：trit-machines native <asm FILE|disasm HEX|run FILE [--fuel N] [--mem ADDR=NZP]|synth [--bound]>"
        .to_string()
}

pub fn run(args: &[String]) -> Result<(), String> {
    match args.first().map(String::as_str) {
        Some("asm") => commands::asm_cmd(&args[1..]),
        Some("disasm") => commands::disasm_cmd(&args[1..]),
        Some("run") => commands::run_cmd(&args[1..]),
        Some("synth") => commands::synth_cmd(&args[1..]),
        _ => Err(usage()),
    }
}
