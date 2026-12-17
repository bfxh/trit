//! `calibrate --emit-rules` 输出硬链接拒绝：CSV 校准输出不能截断包外共享 inode。

use std::path::{Path, PathBuf};
use std::process::Command;

const CSV: &str = "Flow Duration,Total Fwd Packets,Total Backward Packets,Total Length of Fwd Packets,Total Length of Bwd Packets,Fwd Packet Length Mean,Fwd Packet Length Std,Fwd Packet Length Min,Fwd Packet Length Max,Bwd Packet Length Mean,Bwd Packet Length Std,Bwd Packet Length Min,Bwd Packet Length Max,Flow IAT Mean,Flow IAT Std,Flow IAT Min,Flow IAT Max,Flow Packets/s,Flow Bytes/s,SYN Flag Count,RST Flag Count,FIN Flag Count,PSH Flag Count,Label\n\
1,10,5,100,50,10,2,1,20,10,3,2,15,1000,500,200,3000,100,2000,1,0,1,0,BENIGN\n\
2,20,10,200,100,20,3,2,30,20,4,3,25,2000,700,300,5000,150,3000,2,1,0,1,DoS Hulk\n\
3,30,15,300,150,30,4,3,40,30,5,4,35,3000,900,400,7000,200,4000,3,2,1,2,BENIGN\n\
4,40,20,400,200,40,5,4,50,40,6,5,45,4000,1100,500,9000,250,5000,4,3,2,3,DoS Hulk\n";

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-net-hlink-{}-{tag}", std::process::id()));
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
fn calibrate_rules_hardlink_is_rejected_and_victim_untouched() {
    let root = scratch("rules");
    std::fs::write(root.join("dataset.csv"), CSV).unwrap();
    let victim = root.join("victim.json");
    let out = root.join("target.json");
    std::fs::write(&victim, b"ORIGINAL").unwrap();
    std::fs::hard_link(&victim, &out).unwrap();

    let result = run(&root, &out);
    assert!(!result.status.success(), "硬链接输出必须拒绝: {result:?}");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    std::fs::remove_dir_all(&root).unwrap();
}
