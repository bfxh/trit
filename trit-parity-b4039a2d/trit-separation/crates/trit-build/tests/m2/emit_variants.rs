use super::*;

#[test]
fn emit_verilog_writes_algebra_specific_designs() {
    let dir = scratch("alg");
    let source = dir.join("e.tri");
    fs::write(&source, "a => b\n").expect("写源文件");
    let mut designs = Vec::new();
    for algebra in ["kleene", "lukasiewicz", "bochvar"] {
        let out = dir.join(algebra);
        let (_, stderr, code) = run(&[
            source.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
            "--emit-verilog",
            "--algebra",
            algebra,
        ]);
        assert_eq!(code, 0, "{algebra}: {stderr}");
        designs.push(fs::read_to_string(out.join("design.v")).unwrap());
    }
    assert_ne!(designs[0], designs[1], "Ł3 的蕴含不能导出成 K3");
    assert_ne!(designs[0], designs[2], "B3 的毒值传播不能导出成 K3");
    let _ = fs::remove_dir_all(&dir);
}
