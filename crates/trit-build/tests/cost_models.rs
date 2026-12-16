//! CLI 代价模型入口：四种名字都能落到 manifest / expr.txt，未知值给全选项。

mod common;

use std::fs;

use common::{out_dir, run_json, scratch, write_source};

#[test]
fn cost_models_are_recorded_and_unknown_names_list_all_options() {
    let dir = scratch("cost-models");
    let source = write_source(&dir, "cost", "(a & b) & c\n");
    for model in ["nodes", "gates", "area", "latency"] {
        let out = out_dir(&dir, model);
        let (manifest, stderr, code) = run_json(&[
            source.to_str().unwrap(),
            "--out",
            out.to_str().unwrap(),
            "--full",
            "--cost",
            model,
        ]);
        assert_eq!(code, 0, "{model}: {stderr}\n{manifest}");
        assert_eq!(manifest["options"]["costModel"], model, "{manifest}");
        let expr = fs::read_to_string(out.join("expr.txt")).unwrap();
        assert!(
            expr.contains(&format!("cost={model}")),
            "{model}: expr.txt 没记录代价模型\n{expr}"
        );
    }

    let (manifest, stderr, code) = run_json(&[
        source.to_str().unwrap(),
        "--out",
        out_dir(&dir, "bad").to_str().unwrap(),
        "--cost",
        "power",
    ]);
    assert_ne!(code, 0, "{manifest}");
    assert!(
        stderr.contains("nodes / gates / area / latency"),
        "未知代价模型应列出全部候选: {stderr}"
    );
    let _ = fs::remove_dir_all(&dir);
}
