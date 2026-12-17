//! 轨迹水位：最后一次成功 append 的 seq，用于检测尾部截断。
//!
//! 水位写经 fsguard 原子替换（唯一临时文件 + rename）；写一半崩溃不会留下半截
//! 水位，最坏只是落后（少报，不会误报）。

use std::fs;
use std::path::Path;

use crate::Error;

use super::TraceEventStore;

impl TraceEventStore {
    pub(super) fn write_guarded(&self, path: &Path, bytes: &[u8], noun: &str) -> Result<(), Error> {
        trit_fsguard::save::write(path, bytes, noun)
            .map_err(|message| self.io(std::io::Error::other(message)))
    }

    pub(super) fn write_watermark(&self, seq: u64) -> Result<(), Error> {
        let path = self.watermark_path();
        trit_fsguard::save::write(&path, format!("{seq}\n"), "轨迹水位").map_err(|message| {
            Error::TraceIo {
                path: path.display().to_string(),
                message,
            }
        })
    }

    pub(super) fn read_watermark(&self) -> Result<Option<u64>, Error> {
        let path = self.watermark_path();
        match fs::read_to_string(&path) {
            Ok(text) => text
                .trim()
                .parse::<u64>()
                .map(Some)
                .map_err(|_| Error::TraceWatermark {
                    path: path.display().to_string(),
                    message: format!("bad watermark {text:?}"),
                }),
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => Ok(None),
            Err(error) => Err(Error::TraceIo {
                path: path.display().to_string(),
                message: error.to_string(),
            }),
        }
    }
}
