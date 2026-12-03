//! `calibrate --emit-rules` 输出闸门（#971）：末级或祖先链接都必须拒绝。

#![cfg(unix)]

use std::path::{Path, PathBuf};
use std::process::Command;

const CSV: &str = "Flow Duration,Total Fwd Packets,Total Backward Packets,Total Length of Fwd Packets,Total Length of Bwd Packets,Fwd Packet Length Mean,Fwd Packet Length Std,Fwd Packet Length Min,Fwd Packet Length Max,Bwd Packet Length Mean,Bwd Packet Length Std,Bwd Packet Length Min,Bwd Packet Length Max,Flow IAT Mean,Flow IAT Std,Flow IAT Min,Flow IAT Max,Flow Packets/s,Flow Bytes/s,SYN Flag Count,RST Flag Count,FIN Flag Count,PSH Flag Count,Label\n\
1,10,5,100,50,10,2,1,20,10,3,2,15,1000,500,200,3000,100,2000,1,0,1,0,BENIGN\n\
2,20,10,200,100,20,3,2,30,20,4,3,25,2000,700,300,5000,150,3000,2,1,0,1,DoS Hulk\n\
3,30,15,300,150,30,4,3,40,30,5,4,35,3000,900,400,7000,200,4000,3,2,1,2,BENIGN\n\
4,40,20,400,200,40,5,4,50,40,6,5,45,4000,1100,500,9000,250,5000,4,3,2,3,DoS Hulk\n";

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-net-971-{}-{tag}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn run(root: &Path, rules: &Path) -> std::process::Output {
    Command::new(env!("CARGO_BIN_EXE_trit-net"))
        .arg("calibrate")
        .arg(root.join("dataset.csv"))
        .args([
            "--epochs",
            "1",
            "--hidden",
            "2",
            "--features",
            "3",
            "--no-select",
        ])
        .args(["--bands", "0.2,0.4", "--train-fraction", "0.7"])
        .arg("--emit-rules")
        .arg(rules)
        .output()
        .unwrap()
}

#[test]
fn symlink_target_and_parent_are_rejected() {
    let root = scratch("symlink");
    std::fs::write(root.join("dataset.csv"), CSV).unwrap();
    let outside = root.join("outside");
    std::fs::create_dir_all(&outside).unwrap();
    let victim = outside.join("rules.json");
    std::fs::write(&victim, b"ORIGINAL").unwrap();

    std::os::unix::fs::symlink(&victim, root.join("target.json")).unwrap();
    let target = run(&root, &root.join("target.json"));
    assert!(!target.status.success(), "末级链接必须拒绝: {target:?}");

    let link = root.join("link");
    std::os::unix::fs::symlink(&outside, &link).unwrap();
    let parent = run(&root, &link.join("rules.json"));
    assert!(!parent.status.success(), "祖先链接必须拒绝: {parent:?}");

    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
