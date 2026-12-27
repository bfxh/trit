//! MCP HTTP 请求体读取与跨连接在途字节预算：64 条连接各占 32 MiB 会线性放大内存。

use std::net::TcpStream;
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

use super::super::MAX_BODY;
use super::deadline::Deadline;
use super::{Rejected, reject};

pub(super) const MAX_INFLIGHT_BODY: usize = MAX_BODY;

#[derive(Clone, Default)]
pub(crate) struct BodyBudget {
    used: Arc<AtomicUsize>,
}

impl BodyBudget {
    pub(crate) fn new() -> Self {
        Self::default()
    }

    pub(super) fn reserve(&self, bytes: usize) -> Result<BodyPermit, Rejected> {
        let mut current = self.used.load(Ordering::Acquire);
        loop {
            let Some(next) = current.checked_add(bytes) else {
                return Err(reject(
                    503,
                    format!("并发请求体在途字节溢出：{current} + {bytes}"),
                ));
            };
            if next > MAX_INFLIGHT_BODY {
                return Err(reject(
                    503,
                    format!("并发请求体在途字节 {next} 超过上限 {MAX_INFLIGHT_BODY}"),
                ));
            }
            match self.used.compare_exchange_weak(
                current,
                next,
                Ordering::AcqRel,
                Ordering::Acquire,
            ) {
                Ok(_) => {
                    return Ok(BodyPermit {
                        used: Arc::clone(&self.used),
                        bytes,
                    });
                }
                Err(actual) => current = actual,
            }
        }
    }
}

pub(crate) struct BodyPermit {
    used: Arc<AtomicUsize>,
    bytes: usize,
}

impl Drop for BodyPermit {
    fn drop(&mut self) {
        if self.bytes > 0 {
            self.used.fetch_sub(self.bytes, Ordering::AcqRel);
        }
    }
}

pub(super) fn read_body(
    stream: &mut TcpStream,
    deadline: &Deadline,
    mut body: Vec<u8>,
    content_length: usize,
    budget: Option<&BodyBudget>,
) -> Result<(Vec<u8>, Option<BodyPermit>), Rejected> {
    let permit = match budget {
        Some(budget) => Some(budget.reserve(content_length)?),
        None => None,
    };
    body.reserve(content_length.saturating_sub(body.len()));
    let mut chunk = [0u8; 4096];
    while body.len() < content_length {
        let read = deadline.read(stream, &mut chunk)?;
        if read == 0 {
            return Err(reject(400, "请求体不完整"));
        }
        body.extend_from_slice(&chunk[..read]);
    }
    body.truncate(content_length);
    Ok((body, permit))
}
