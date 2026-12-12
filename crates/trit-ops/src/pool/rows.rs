//! 按行分片：把一段 `*mut T` 按行切给池里的线程。
//!
//! 正确性依赖 `Pool::run` 的完整屏障：返回前所有 worker 都已结束，裸指针只在一次
//! 派发内有效，每个 worker 只写自己那段互不重叠的行。

use super::global;

/// 裸指针包装：让闭包满足 `Send + Sync`。
#[derive(Clone, Copy)]
pub struct Ptr<T>(*mut T);

// SAFETY: 只在 `par_rows_mut` 内使用，每个 worker 只访问自己那一段。
unsafe impl<T> Send for Ptr<T> {}
// SAFETY: 同上；切片被按行切分，无重叠写。
unsafe impl<T> Sync for Ptr<T> {}

impl<T> Ptr<T> {
    /// 包装裸指针。
    #[inline]
    pub fn new(ptr: *mut T) -> Self {
        Ptr(ptr)
    }

    /// 取裸指针。
    #[inline]
    pub fn get(&self) -> *mut T {
        self.0
    }
}

/// 按行分给池里的线程，每个线程拿到自己那一段的裸指针。
///
/// # Safety
/// `ptr` 必须指向至少 `len` 个有效元素；`f` 在不同行之间不得产生重叠写。
pub unsafe fn par_rows_mut<T: 'static, F>(ptr: *mut T, len: usize, f: F)
where
    F: Fn(*mut T, usize) + Send + Sync + 'static,
{
    let pool = global();
    let n = pool.threads();
    if n == 1 || len < 32 {
        for r in 0..len {
            // SAFETY: 由调用方保证。
            unsafe { f(ptr.add(r), r) };
        }
        return;
    }
    let base = Ptr(ptr);
    let chunk = len.div_ceil(n);
    pool.run(move |k| {
        let start = k * chunk;
        let end = ((k + 1) * chunk).min(len);
        for r in start..end {
            // SAFETY: 各 k 的 [start, end) 互不相交。
            unsafe { f(base.get().add(r), r) };
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn visits_every_row_when_len_is_not_divisible() {
        let mut hits = vec![0u32; 1003];
        // SAFETY: 每行只被一个 worker 拿一次，`+= 1` 不跨界。
        unsafe { par_rows_mut(hits.as_mut_ptr(), hits.len(), |p, _| *p += 1) };
        assert!(hits.iter().all(|&h| h == 1), "有行没被访问：分片漏了尾巴");
    }
}
