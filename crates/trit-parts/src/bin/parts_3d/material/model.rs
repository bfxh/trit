//! 手工材质模型的加载与评分：文件由 `material-fit --out` 写成 `mu` / `sd` / `w` 行。

use std::path::Path;

use super::super::features::LOOK_FEATURES;

/// 材质模型：`w[k][0]` 是截距，其后是 `LOOK_FEATURES.len()` 个特征权重。
pub(crate) struct MaterialModel {
    mu: Vec<f32>,
    sd: Vec<f32>,
    w: Vec<Vec<f32>>,
}

pub(crate) fn load_material_model(path: &Path) -> Result<MaterialModel, String> {
    let txt = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut mu = Vec::new();
    let mut sd = Vec::new();
    let mut w: Vec<Vec<f32>> = Vec::new();
    for line in txt.lines() {
        let p: Vec<&str> = line.split_whitespace().collect();
        match p.first().copied() {
            Some("mu") if p.len() >= 3 => mu.push(p[2].parse().unwrap_or(0.0)),
            Some("sd") if p.len() >= 3 => sd.push(p[2].parse().unwrap_or(1.0)),
            Some("w") if p.len() >= 4 => {
                let (k, j, v): (usize, usize, f32) = (
                    p[1].parse().unwrap_or(0),
                    p[2].parse().unwrap_or(0),
                    p[3].parse().unwrap_or(0.0),
                );
                while w.len() <= k {
                    w.push(Vec::new());
                }
                if w[k].len() <= j {
                    w[k].resize(j + 1, 0.0);
                }
                w[k][j] = v;
            }
            _ => {}
        }
    }
    if mu.is_empty() || w.is_empty() {
        return Err("模型文件不完整（缺 mu 或 w）".into());
    }
    let dim = LOOK_FEATURES.len();
    if mu.len() != dim {
        return Err(format!("模型 mu 维度 {}，期望 {dim}", mu.len()));
    }
    if sd.len() != dim {
        return Err(format!("模型 sd 维度 {}，期望 {dim}", sd.len()));
    }
    for (k, wk) in w.iter().enumerate() {
        if wk.len() < dim + 1 {
            return Err(format!(
                "模型 w[{k}] 维度 {}，期望至少 {}",
                wk.len(),
                dim + 1
            ));
        }
    }
    Ok(MaterialModel { mu, sd, w })
}

impl MaterialModel {
    pub(crate) fn scores(&self, x: &[f32]) -> Vec<f32> {
        self.w
            .iter()
            .map(|wk| {
                let mut s = wk.first().copied().unwrap_or(0.0);
                for (j, v) in x.iter().enumerate() {
                    let mu = self.mu.get(j).copied().unwrap_or(0.0);
                    let sd = self.sd.get(j).copied().unwrap_or(1.0);
                    let z = (v - mu) / sd.max(1e-6);
                    s += wk.get(j + 1).copied().unwrap_or(0.0) * z;
                }
                s
            })
            .collect()
    }
}

#[cfg(test)]
mod tests {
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
    fn scores_defends_against_short_vectors() {
        let m = MaterialModel {
            mu: Vec::new(),
            sd: Vec::new(),
            w: vec![vec![0.0; 23]],
        };
        assert_eq!(m.scores(&[1.0; 22]).len(), 1);
    }
}
