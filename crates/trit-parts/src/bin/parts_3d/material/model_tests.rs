//! 材质模型维度与 `w` 索引契约：缺 `sd`、短 `mu`、短 `w` 行、`k`/`j` 溢出都必须在加载期拒绝。

use std::path::PathBuf;

use super::{MaterialModel, load_material_model};

struct Temp(PathBuf);

impl Drop for Temp {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

fn write_model(tag: &str, mu: usize, sd: usize, rows: usize, row_len: usize) -> (Temp, String) {
    let dir = std::env::temp_dir().join(format!("trit-mat-{tag}-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let mut txt = String::new();
    for j in 0..mu {
        txt.push_str(&format!("mu f{j} 0\n"));
    }
    for j in 0..sd {
        txt.push_str(&format!("sd f{j} 1\n"));
    }
    for k in 0..rows {
        for j in 0..row_len {
            txt.push_str(&format!("w {k} {j} 0\n"));
        }
    }
    std::fs::write(dir.join("model.txt"), &txt).unwrap();
    (Temp(dir), txt)
}

fn err_for(tag: &str, txt: &str) -> String {
    let dir = std::env::temp_dir().join(format!("trit-mat-{tag}-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join("model.txt"), txt).unwrap();
    let e = match load_material_model(&dir.join("model.txt")) {
        Ok(_) => panic!("畸形 w 行必须被拒"),
        Err(e) => e,
    };
    let _ = std::fs::remove_dir_all(&dir);
    e
}

#[test]
fn missing_sd_is_rejected() {
    let (tmp, _) = write_model("nosd", 22, 0, 4, 23);
    let Err(e) = load_material_model(&tmp.0.join("model.txt")) else {
        panic!("缺 sd 必须被拒");
    };
    assert!(e.contains("sd 维度 0"), "{e}");
}

#[test]
fn short_mu_is_rejected() {
    let (tmp, _) = write_model("shortmu", 1, 22, 4, 23);
    let Err(e) = load_material_model(&tmp.0.join("model.txt")) else {
        panic!("短 mu 必须被拒");
    };
    assert!(e.contains("mu 维度 1"), "{e}");
}

#[test]
fn short_weight_row_is_rejected() {
    let (tmp, _) = write_model("shortw", 22, 22, 4, 22);
    let Err(e) = load_material_model(&tmp.0.join("model.txt")) else {
        panic!("短 w 行必须被拒");
    };
    assert!(e.contains("w[0] 维度 22"), "{e}");
}

#[test]
fn valid_model_scores_without_panicking() {
    let (tmp, _) = write_model("valid", 22, 22, 4, 23);
    let Ok(m) = load_material_model(&tmp.0.join("model.txt")) else {
        panic!("22 维完整模型必须被接受");
    };
    let sc = m.scores(&[0.0; 22]);
    assert_eq!(sc.len(), 4);
    assert!(sc.iter().all(|v| v.is_finite()));
}

#[test]
fn max_j_is_rejected_before_resize() {
    let txt = format!("mu 0 0\nw 0 {} 0\n", usize::MAX);
    assert_eq!(txt.len(), 34);
    let e = err_for("maxj", &txt);
    assert!(e.contains("j="), "{e}");
}

#[test]
fn max_k_is_rejected_before_growing_rows() {
    let txt = format!("mu 0 0\nw {} 0 0\n", usize::MAX);
    let e = err_for("maxk", &txt);
    assert!(e.contains("k="), "{e}");
}

#[test]
fn scores_defends_against_short_vectors() {
    let m = MaterialModel {
        mu: Vec::new(),
        sd: Vec::new(),
        w: vec![vec![0.0; 23]],
    };
    assert_eq!(m.scores(&[1.0; 22]).len(), 1);
}
