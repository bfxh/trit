//! 缓存命中后的补验：`--verify-c` / `--verify-hdl` 命中缓存也要重跑，并把结果写回清单。

use std::fs;
use std::path::Path;

use anyhow::{Context, Result};
use serde_json::{Value, json};

use crate::artifacts;
use crate::store::{ArtifactStore, write_atomic};
use crate::{direct, hdl, trb};

pub(crate) fn revalidate(
    summary: &mut Value,
    manifest_path: &Path,
    out_dir: &Path,
    store: &ArtifactStore,
    verify_c: bool,
    verify_hdl: bool,
) -> Result<()> {
    if verify_c {
        let vars = summary["options"]["variables"]
            .as_array()
            .context("缓存清单缺少 options.variables")?
            .iter()
            .filter_map(Value::as_str)
            .map(str::to_owned)
            .collect::<Vec<_>>();
        let rows = summary["options"]["assignments"]
            .as_u64()
            .context("缓存清单缺少 options.assignments")? as usize;
        let result = direct::verify(out_dir, &vars, rows)?;
        let verified = summary
            .get_mut("verified")
            .and_then(Value::as_object_mut)
            .context("缓存清单缺少 verified 对象")?;
        verified.insert(
            "c".to_string(),
            json!({
                "backend": "direct",
                "function": "f",
                "rows": rows,
                "result": result,
            }),
        );
        summary["options"]["verifyC"] = json!(true);
        persist_summary(manifest_path, out_dir, summary)?;
    }
    if verify_hdl {
        // 缓存只复用 design.v / truth.tritbin；tb 与 expected.mem 按次重建，不参与键。
        let truth = fs::read(out_dir.join("truth.tritbin"))
            .with_context(|| "缓存命中但缺少 truth.tritbin，无法重建 HDL 验证")?;
        let (values, vars, _) = trb::decode(&truth)?;
        let testbench = hdl::testbench(&vars, &values)?;
        let expected = hdl::expected_mem(&values);
        let tb_hash =
            artifacts::write_artifact(store, &out_dir.join("design_tb.v"), testbench.as_bytes())?;
        let mem_hash =
            artifacts::write_artifact(store, &out_dir.join("expected.mem"), expected.as_bytes())?;
        let outputs = summary
            .get_mut("outputs")
            .and_then(Value::as_object_mut)
            .context("缓存清单缺少 outputs")?;
        outputs.insert(
            "design_tb.v".to_string(),
            artifacts::output_json(store, testbench.as_bytes(), &tb_hash),
        );
        outputs.insert(
            "expected.mem".to_string(),
            artifacts::output_json(store, expected.as_bytes(), &mem_hash),
        );
        let result = hdl::verify(out_dir)?;
        let verified = summary
            .get_mut("verified")
            .and_then(Value::as_object_mut)
            .context("缓存清单缺少 verified 对象")?;
        verified.insert(
            "hdl".to_string(),
            json!({
                "simulator": "iverilog/vvp",
                "rows": values.len(),
                "result": result,
            }),
        );
        summary["options"]["verifyHdl"] = json!(true);
        persist_summary(manifest_path, out_dir, summary)?;
    }
    Ok(())
}
fn persist_summary(manifest_path: &Path, out_dir: &Path, summary: &Value) -> Result<()> {
    let summary_json = summary.to_string();
    write_atomic(manifest_path, summary_json.as_bytes()).with_context(|| "更新缓存清单失败")?;
    write_atomic(&out_dir.join("build.json"), summary_json.as_bytes())
        .with_context(|| "更新 build.json 失败")?;
    Ok(())
}
