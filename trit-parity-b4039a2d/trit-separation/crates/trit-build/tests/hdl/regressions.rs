use super::*;

#[test]
fn verify_hdl_cache_hit_regenerates_tb_and_reexecutes() {
    if !simulator_available() {
        eprintln!("跳过：没有 iverilog/vvp");
        return;
    }
    let dir = scratch("cache-hit");
    let source = dir.join("e.tri");
    fs::write(&source, "a & b\n").unwrap();
    let out = dir.join("out");
    let outdir = out.to_str().unwrap();

    // 先只导出 design.v；第二次才请求 HDL 验证，两者应共用同一份缓存。
    let (stdout, stderr, code) =
        run(&[source.to_str().unwrap(), "--out", outdir, "--emit-verilog"]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");
    assert!(out.join("design.v").exists());
    assert!(!out.join("design_tb.v").exists());

    let (stdout, stderr, code) = run(&[source.to_str().unwrap(), "--out", outdir, "--verify-hdl"]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":true"), "{stdout}");
    let manifest: serde_json::Value = serde_json::from_str(stdout.trim()).unwrap();
    assert_eq!(
        manifest["verified"]["hdl"]["result"], "OK 9 rows",
        "{manifest}"
    );
    assert!(out.join("design_tb.v").exists());
    assert!(out.join("expected.mem").exists());
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn a_broken_design_is_caught_by_the_testbench() {
    if !simulator_available() {
        eprintln!("跳过：没有 iverilog/vvp");
        return;
    }
    let dir = scratch("broken");
    let source = dir.join("e.tri");
    fs::write(&source, "a & b\n").unwrap();
    let out = dir.join("out");
    let (_, stderr, code) = run(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--verify-hdl",
    ]);
    assert_eq!(code, 0, "{stderr}");
    // 换成一个永远输出 Unknown 的同端口模块：testbench 必须报 MISMATCH。
    fs::write(
        out.join("design.v"),
        "module trit_module(
  input wire a_p, a_n,
  input wire b_p, b_n,
  output wire y_p, y_n
);
  assign y_p = 1'b0;
  assign y_n = 1'b0;
endmodule
",
    )
    .unwrap();
    let iverilog = std::env::var("TRIT_IVERILOG").unwrap_or_else(|_| "iverilog".to_string());
    let vvp = std::env::var("TRIT_VVP").unwrap_or_else(|_| "vvp".to_string());
    let compile = Command::new(&iverilog)
        .args(["-g2012", "-o", "bad.vvp", "design_tb.v", "design.v"])
        .current_dir(&out)
        .output()
        .unwrap();
    assert!(
        compile.status.success(),
        "{}",
        String::from_utf8_lossy(&compile.stderr)
    );
    let sim = Command::new(&vvp)
        .arg("bad.vvp")
        .current_dir(&out)
        .output()
        .unwrap();
    let stdout = String::from_utf8_lossy(&sim.stdout);
    assert!(!sim.status.success(), "错设计必须让 testbench 红：{stdout}");
    assert!(stdout.contains("MISMATCH"), "{stdout}");
    let _ = fs::remove_dir_all(&dir);
}
