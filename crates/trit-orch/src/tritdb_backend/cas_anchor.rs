//! CAS 快照的 anchor sidecar：记录 manifest 头，并可选做 HMAC。

use std::path::{Path, PathBuf};

use tritdb_cas::{Anchor, Hash};

use crate::Error;

pub(super) fn path(cas_root: &Path) -> PathBuf {
    cas_root.join("trit-trace.anchor")
}

pub(super) fn read_head(cas_root: &Path, key: Option<&[u8]>) -> Result<Option<Hash>, Error> {
    let path = self::path(cas_root);
    let bytes = match std::fs::read(&path) {
        Ok(bytes) => bytes,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(io(&path, error)),
    };
    let anchor = Anchor::decode(&bytes).map_err(|error| Error::TraceAnchorParse {
        path: path.display().to_string(),
        message: error.to_string(),
    })?;
    match (key, anchor.hmac.is_some()) {
        (Some(key), true) if anchor.verify(key) => {}
        (None, false) => {}
        _ => {
            return Err(Error::TraceAnchorMismatch {
                path: path.display().to_string(),
            });
        }
    }
    Ok(Some(anchor.head))
}

pub(super) fn write_head(
    cas_root: &Path,
    head: Hash,
    key: Option<&[u8]>,
) -> Result<PathBuf, Error> {
    let path = self::path(cas_root);
    trit_fsguard::dir::ensure_dir(cas_root, "CAS 锚点目录").map_err(|message| Error::TraceIo {
        path: path.display().to_string(),
        message,
    })?;
    let mut anchor = Anchor::new(head);
    if let Some(key) = key {
        anchor.sign(key);
    }
    crate::io_atomic::trace_write(&path, &anchor.encode(), "CAS 锚点")?;
    Ok(path)
}

fn io(path: &Path, error: std::io::Error) -> Error {
    Error::TraceIo {
        path: path.display().to_string(),
        message: error.to_string(),
    }
}
