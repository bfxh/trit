//! TPM1 保存的输出边界：同目录遗留 `.tmp` 硬链接不能被写穿，
//! 目标本身是硬链接时也必须拒绝而不是覆盖目录项。

use std::fs;
use std::path::{Path, PathBuf};

use trit_parts::tpm::{TpmLayer, TpmModel};

const VICTIM: &[u8] = b"ORIGINAL";

struct Scratch(PathBuf);
impl Drop for Scratch {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn scratch(tag: &str) -> Scratch {
    let dir = std::env::temp_dir().join(format!(
        "trit-parts-tpm-output-{}-{tag}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    Scratch(dir)
}

fn victim_and_link(dir: &Path, link_name: &str) -> (PathBuf, PathBuf) {
    let victim = dir.join("victim.bin");
    let link = dir.join(link_name);
    fs::write(&victim, VICTIM).unwrap();
    fs::hard_link(&victim, &link).unwrap();
    (victim, link)
}

fn model() -> TpmModel {
    TpmModel {
        layers: vec![TpmLayer {
            q: vec![1, 0, -1, 1],
            scale: vec![0.5, 0.25],
            gamma: vec![1.0, 1.0],
            beta: vec![0.0, 0.0],
            bias: vec![0.1, -0.2],
            cin: 2,
            cout: 2,
            kk: 1,
            relu: true,
            convt: false,
        }],
    }
}

#[test]
fn tpm_save_ignores_hardlinked_legacy_tmp() {
    let dir = scratch("tpm-tmp");
    let target = dir.0.join("model.tpm");
    let (victim, tmp) = victim_and_link(&dir.0, "model.tmp");
    model().save(&target).expect("保存 TPM1 应成功");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    assert_eq!(fs::read(&tmp).unwrap(), VICTIM);
    let back = TpmModel::load(&target).expect("回读 TPM1 应成功");
    assert_eq!(back.layers[0].q, model().layers[0].q);
}

#[test]
fn tpm_save_rejects_hardlinked_target() {
    let dir = scratch("tpm-target");
    let (victim, target) = victim_and_link(&dir.0, "model.tpm");
    let error = model().save(&target).expect_err("目标为硬链接必须拒绝");
    assert!(
        error.to_string().contains("硬链接"),
        "错误应点明硬链接: {error}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
}
