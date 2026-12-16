//! pgwire 连接上限与空闲超时：防止未认证客户端无限 spawn 线程。

use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::Duration;

pub const MAX_CONNECTIONS: usize = 64;
pub const READ_TIMEOUT: Duration = Duration::from_secs(30);

#[derive(Debug)]
pub struct Limiter {
    active: AtomicUsize,
}

impl Limiter {
    pub fn new(max: usize) -> Self {
        Self {
            active: AtomicUsize::new(max),
        }
    }

    pub fn try_enter(self: &Arc<Self>) -> Option<Slot> {
        loop {
            let remaining = self.active.load(Ordering::Acquire);
            if remaining == 0 {
                return None;
            }
            if self
                .active
                .compare_exchange_weak(
                    remaining,
                    remaining - 1,
                    Ordering::AcqRel,
                    Ordering::Acquire,
                )
                .is_ok()
            {
                return Some(Slot {
                    limiter: Arc::clone(self),
                });
            }
        }
    }
}

pub struct Slot {
    limiter: Arc<Limiter>,
}

impl Drop for Slot {
    fn drop(&mut self) {
        self.limiter.active.fetch_add(1, Ordering::AcqRel);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cap_is_enforced_and_released_on_drop() {
        let limiter = Arc::new(Limiter::new(2));
        let a = limiter.try_enter().unwrap();
        let b = limiter.try_enter().unwrap();
        assert!(limiter.try_enter().is_none());
        drop(a);
        assert!(limiter.try_enter().is_some());
        drop(b);
    }
}
