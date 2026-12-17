//! 断点保存的输出边界：同目录遗留 `.tmp` 硬链接不能被写穿，
//! 目标本身是硬链接时也必须拒绝而不是覆盖目录项。

#![cfg(feature = "gpu")]

use std::fs;
use std::path::{Path, PathBuf};

use trit_parts::net::Net;

const VICTIM: &[u8] = b"ORIGINAL";

struct Scratch(PathBuf);
impl Drop for Scratch {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn scratch(tag: &str) -> Scratch {
    let dir = std::env::temp_dir().join(format!(
        "trit-parts-state-output-{}-{tag}",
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

#[test]
fn state_save_ignores_hardlinked_legacy_tmp() {
    let dir = scratch("state-tmp");
    let target = dir.0.join("checkpoint.tpn");
    let (victim, tmp) = victim_and_link(&dir.0, "checkpoint.tmp");
    let net = Net::random(7);
    trit_parts::state::save(&net, &target, 5, 9).expect("保存断点应成功");
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
    assert_eq!(fs::read(&tmp).unwrap(), VICTIM);
    let (_, step, rng) = trit_parts::state::load(&target).expect("回读断点应成功");
    assert_eq!((step, rng), (5, Some(9)));
}

#[test]
fn state_save_rejects_hardlinked_target() {
    let dir = scratch("state-target");
    let (victim, target) = victim_and_link(&dir.0, "checkpoint.tpn");
    let net = Net::random(7);
    let error = trit_parts::state::save(&net, &target, 5, 9).expect_err("目标为硬链接必须拒绝");
    assert!(
        error.to_string().contains("硬链接"),
        "错误应点明硬链接: {error}"
    );
    assert_eq!(fs::read(&victim).unwrap(), VICTIM);
}
