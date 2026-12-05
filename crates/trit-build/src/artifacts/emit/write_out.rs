use std::io::{self, Write};
use std::path::Path;

use anyhow::Result;
use serde_json::{Map, Value};
use trit_core::Algebra;
use trit_core::value::Ternary;

use super::super::lookup::write_lookup_c;
use super::super::tables::write_truth_csv;
use super::super::write::{output_json_len, write_artifact, write_stream_artifact};
use super::Artifact;
use crate::store::ArtifactStore;

pub(super) fn write_artifacts(
    artifacts: Vec<(&'static str, Artifact)>,
    out_dir: &Path,
    store: &ArtifactStore,
    vars: &[String],
    values: &[Ternary],
    algebra: Algebra,
) -> Result<Map<String, Value>> {
    let mut outputs = Map::new();
    for (name, artifact) in artifacts {
        let path = out_dir.join(name);
        let (hash, bytes) = match artifact {
            Artifact::Bytes(bytes) => {
                let hash = write_artifact(store, &path, &bytes)?;
                (hash, bytes.len() as u64)
            }
            Artifact::Csv(gzip) => write_stream_artifact(store, &path, |writer| {
                if gzip {
                    write_gzip(writer, |inner| write_truth_csv(inner, vars, values))
                } else {
                    write_truth_csv(writer, vars, values)
                }
            })?,
            Artifact::Lookup(gzip) => write_stream_artifact(store, &path, |writer| {
                if gzip {
                    write_gzip(writer, |inner| write_lookup_c(inner, vars, values, algebra))
                } else {
                    write_lookup_c(writer, vars, values, algebra)
                }
            })?,
        };
        outputs.insert(name.to_string(), output_json_len(store, bytes, &hash));
    }
    Ok(outputs)
}

/// 把文本产物包进确定性 gzip 流；mtime 固定为 0，同一输入逐字节可复现。
fn write_gzip<F>(writer: &mut dyn Write, emit: F) -> io::Result<()>
where
    F: FnOnce(&mut dyn Write) -> io::Result<()>,
{
    let mut encoder = flate2::GzBuilder::new()
        .mtime(0)
        .write(writer, flate2::Compression::default());
    emit(&mut encoder)?;
    encoder.finish()?;
    Ok(())
}
