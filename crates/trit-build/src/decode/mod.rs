//! TRB2 解码入口：校验魔数/长度/名字/CRC，重出 CSV 与 C 查表（不重建 blob）。
use crate::{
    alg_name,
    artifacts::{self, Backend},
    store::ArtifactStore,
    trb,
};
use anyhow::{Context, Error, Result};
use std::{fs, path::Path};

pub(crate) fn cmd_decode(blob_path: &Path, out_dir: &Path) -> Result<()> {
    trit_fsguard::dir::check_dir(out_dir, "输出目录").map_err(Error::msg)?;
    let blob = fs::read(blob_path).with_context(|| format!("读 {} 失败", blob_path.display()))?;
    let (values, vars, alg) = trb::decode(&blob)?;
    let has_names = blob.get(4) == Some(&trb::VERSION);
    fs::create_dir_all(out_dir)
        .with_context(|| format!("创建输出目录 {} 失败", out_dir.display()))?;
    let header = format!(
        "# trit-build decode (TRB2)
# file: {}
# variables: {}
# assignments: {}
# verified: crc3{}",
        blob_path.display(),
        vars.join(","),
        values.len(),
        if has_names { " + names_hash" } else { "" }
    );
    let store = ArtifactStore::for_out(out_dir);
    let outputs = artifacts::emit_artifacts(
        artifacts::EmitRequest {
            out_dir,
            store: &store,
            header: &header,
            vars: &vars,
            values: &values,
            algebra: alg,
            rail: None,
            direct_source: None,
            backend: Backend::Table,
            compact: false,
            compress_text: false,
        },
        true,
    )?;
    let manifest = serde_json::json!({
        "tool": "trit-build",
        "mode": "decode",
        "source": {"path": blob_path.display().to_string(), "kind": "trb2", "bytes": blob.len()},
        "options": {"variables": vars, "assignments": values.len(), "algebra": alg_name(alg)},
        "verified": {"crc3": true, "namesHash": has_names, "trits": values.len()},
        "outputs": outputs,
    });
    crate::store::write_atomic(&out_dir.join("build.json"), manifest.to_string().as_bytes())
        .with_context(|| "写 build.json 失败")?;
    println!("{manifest}");
    Ok(())
}
