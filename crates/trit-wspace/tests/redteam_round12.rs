//! 第十二轮红队回归 R48–R50：残差跳连在 safetensors / GGUF 导出与分片合并中的静默丢失。

use std::fs;
use std::path::PathBuf;
use std::process::{Command, Output};

use trit_wspace::artifact_shard::{WeightManifest, WeightShard, join};
use trit_wspace::{Error, Layer, Net, from_wsp, to_wsp};

fn temp_dir(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-redteam12-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("临时目录");
    dir
}

fn run(args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args(args)
        .output()
        .expect("启动 CLI")
}

fn residual_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0])
            .expect("测试层")
            .residual(),
        Layer::new(1, 2, &[1, 1], &[0]).expect("输出层"),
    ])
    .expect("残差网")
}

fn write_source_dir(dir: &std::path::Path, net: &Net) {
    fs::create_dir_all(dir).expect("目录");
    fs::write(dir.join("0000-layer0.wsp"), to_wsp(net)).expect("写 WSP1");
    fs::write(
        dir.join("manifest.json"),
        r#"{"tensors":[{"name":"layer0","file":"0000-layer0.wsp"}]}"#,
    )
    .expect("写 manifest");
}

#[test]
fn r48_safetensors_export_rejects_residual_layers() {
    let dir = temp_dir("r48");
    let path = dir.join("resid.wsp");
    fs::write(&path, to_wsp(&residual_net())).expect("写残差 WSP1");
    let out = dir.join("out.safetensors");
    let failed = run(&[
        "export-safetensors",
        path.to_str().expect("路径"),
        "--out",
        out.to_str().expect("输出"),
    ]);
    assert!(!failed.status.success(), "单文件导出必须拒绝残差层");
    let stderr = String::from_utf8_lossy(&failed.stderr);
    assert!(stderr.contains("残差层"), "{stderr}");
    assert!(!out.exists(), "拒绝时不能留下部分 safetensors 输出");

    let src = dir.join("src");
    let single = Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0])
            .expect("测试层")
            .residual(),
    ])
    .expect("单层残差网");
    write_source_dir(&src, &single);
    let dir_out = dir.join("dir.safetensors");
    let failed = run(&[
        "export-safetensors-dir",
        src.to_str().expect("源目录"),
        "--out",
        dir_out.to_str().expect("输出"),
    ]);
    assert!(!failed.status.success(), "目录导出必须拒绝残差层");
    assert!(
        String::from_utf8_lossy(&failed.stderr).contains("残差层"),
        "{failed:?}"
    );
    assert!(!dir_out.exists());
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn r49_gguf_export_rejects_residual_source() {
    let dir = temp_dir("r49");
    let src = dir.join("src");
    let single = Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0])
            .expect("测试层")
            .residual(),
    ])
    .expect("单层残差网");
    write_source_dir(&src, &single);
    let out = dir.join("out.gguf");
    let failed = run(&[
        "export-gguf",
        src.to_str().expect("源目录"),
        "--out",
        out.to_str().expect("输出"),
    ]);
    assert!(!failed.status.success(), "GGUF 导出必须拒绝残差层");
    let stderr = String::from_utf8_lossy(&failed.stderr);
    assert!(stderr.contains("残差层"), "{stderr}");
    assert!(!out.exists(), "拒绝时不能留下部分 GGUF 输出");
    let audit = run(&["gguf-audit", src.to_str().expect("源目录")]);
    assert!(!audit.status.success(), "GGUF 审计也必须拒绝残差层");
    assert!(String::from_utf8_lossy(&audit.stderr).contains("残差层"));
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn r50_shard_join_rejects_residual_shard() {
    let manifest = WeightManifest {
        rows: 2,
        cols: 2,
        shard_rows: 2,
        shards: vec![WeightShard {
            file: "part-000.wsp".into(),
            start: 0,
            rows: 2,
        }],
    };
    let residual = Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0])
            .expect("测试层")
            .residual(),
    ])
    .expect("单层残差网");
    let text = to_wsp(&residual);
    let error = join(&manifest, &[text]).expect_err("residual 分片必须拒绝合并");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("残差层"), "{error}");

    let plain = Net::new(vec![Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("测试层")])
        .expect("普通单层网");
    let joined = join(&manifest, &[to_wsp(&plain)]).expect("普通分片合并仍应可用");
    assert_eq!(joined, plain);
    assert_eq!(from_wsp(&to_wsp(&joined)).expect("往返"), plain);
}