//! 打印 `WSPCanonicalTraceData.lean` 的完整内容；由
//! `scripts/wsp_trace_align.py` 调用，不手工编辑生成文件。

fn main() {
    match trit_wspace::gauge::lean_trace_fixture() {
        Ok(source) => print!("{source}"),
        Err(error) => {
            eprintln!("生成 Lean fixture 失败：{error}");
            std::process::exit(1);
        }
    }
}
