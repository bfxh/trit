//! `trit-ops::pool/**` 子模块的代码级锚点：把 `shard` / `backoff` / `nested` /
//! `deadlock` / `workers` / `shared` / `rows` / `lock` / `thread_key` / `job` 的
//! 真实 Rust 行为与 `PoolInternalsSpec` / `PoolInternalsRefines` 模型对拍。

use super::rows::shard;
use super::*;
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::atomic::Ordering;
use std::time::Duration;

fn shard_model(len: usize, n: usize, k: usize) -> (usize, usize) {
    let chunk = len.div_ceil(n);
    let start = k.saturating_mul(chunk).min(len);
    let end = start.saturating_add(chunk).min(len);
    (start, end)
}

#[test]
fn pool_shard_and_rows_anchor_refine_model() {
    for len in [0usize, 1, 2, 7, 10, 31, 32, 33, 100, usize::MAX] {
        for n in [1usize, 2, 3, 4, 7] {
            let mut previous_end = 0usize;
            for k in 0..n {
                let got = shard::of(len, n, k);
                let (start, end) = shard_model(len, n, k);
                assert_eq!(got, start..end, "len={len} n={n} k={k}");
                assert_eq!(got.start, previous_end, "len={len} n={n} k={k}");
                assert!(got.start <= got.end && got.end <= len);
                if k == 0 {
                    assert_eq!(got.start, 0);
                }
                if k == n - 1 {
                    assert_eq!(got.end, len);
                }
                previous_end = got.end;
            }
        }
    }

    let mut x = 5u32;
    let p = Ptr::new(&mut x as *mut u32);
    assert_eq!(p.get(), &mut x as *mut u32);

    let mut data: Vec<u32> = (0..40).collect();
    let seen: Arc<Vec<AtomicUsize>> = Arc::new((0..40).map(|_| AtomicUsize::new(0)).collect());
    let seen_for = Arc::clone(&seen);
    unsafe {
        rows::par_rows_mut(data.as_mut_ptr(), data.len(), move |ptr, row| {
            *ptr = row as u32 + 100;
            seen_for[row].fetch_add(1, Ordering::Relaxed);
        });
    }
    assert!(seen.iter().all(|s| s.load(Ordering::Relaxed) == 1));
    assert_eq!(data, (0..40).map(|r| r as u32 + 100).collect::<Vec<_>>());

    let mut small = [0u32; 8];
    let small_ref = &mut small;
    unsafe {
        rows::par_rows_mut(small_ref.as_mut_ptr(), small_ref.len(), |ptr, row| {
            *ptr = row as u32;
        });
    }
    assert_eq!(small, [0, 1, 2, 3, 4, 5, 6, 7]);
}

#[test]
fn pool_nested_deadlock_and_aux_anchor_refine_model() {
    static POOL_A: u8 = 0;
    static POOL_B: u8 = 0;
    let a = &raw const POOL_A as *const ();
    let b = &raw const POOL_B as *const ();

    let guard = nested::enter(a, true);
    assert!(nested::locked());
    assert!(
        catch_unwind(AssertUnwindSafe(|| nested::assert_not_nested(a))).is_err(),
        "同池嵌套必须 panic"
    );
    assert!(
        catch_unwind(AssertUnwindSafe(|| nested::assert_not_nested(b))).is_ok(),
        "跨池嵌套必须放行"
    );
    drop(guard);
    assert!(!nested::locked());
    assert!(catch_unwind(AssertUnwindSafe(|| nested::assert_not_nested(a))).is_ok());

    let key = thread_key::key();
    assert!(key >= 1);
    assert_eq!(thread_key::key(), key);
    let other_key = std::thread::spawn(thread_key::key).join().unwrap();
    assert_ne!(other_key, key);
    assert_eq!(deadlock::node(7, true).thread, 0);
    assert_eq!(deadlock::node(7, false).thread, key);

    // 有 locked 边的 A(locked) -> B(key) -> A(locked) 成环时必须 panic。
    let g_a = nested::enter(a, true);
    let l1 = deadlock::enter(b, false);
    let g_b = nested::enter(b, false);
    let l2 = deadlock::enter(a, true);
    let cyc = catch_unwind(AssertUnwindSafe(|| {
        deadlock::assert_acyclic(a as usize, true)
    }));
    assert!(cyc.is_err(), "含 locked 边的跨池等待环必须 panic");
    drop(l2);
    drop(g_b);
    drop(l1);
    drop(g_a);
    assert!(catch_unwind(AssertUnwindSafe(|| nested::assert_not_nested(a))).is_ok());

    // 全 unlocked 边的 A(key) -> B(key) 路径不触发 panic。
    let g_a = nested::enter(a, false);
    let l1 = deadlock::enter(b, false);
    let g_b = nested::enter(b, false);
    let unlocked = catch_unwind(AssertUnwindSafe(|| {
        deadlock::assert_acyclic(a as usize, false)
    }));
    assert!(unlocked.is_ok(), "全 unlocked 路径不应判成死锁");
    drop(g_b);
    drop(l1);
    drop(g_a);

    let job = job::Job::new(|k| {
        assert_eq!(k, 3);
    });
    job.call(3);

    let poisoned = Mutex::new(7usize);
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let _guard = poisoned.lock().expect("首次上锁");
        panic!("毒化锁");
    }));
    assert_eq!(*lock::lock(&poisoned), 7);

    let shared = Shared::new();
    let free = run_lock::acquire(&shared, a, false);
    drop(free);
}

#[test]
fn pool_backoff_workers_and_shared_anchor_refine_model() {
    let mut spins = 0u32;
    let shared = Shared::new();
    backoff::wait_pending(&shared);
    for i in 0..4096u32 {
        backoff::step(&mut spins);
        assert_eq!(spins, i + 1);
    }
    for _ in 0..4 {
        backoff::step(&mut spins);
        assert_eq!(spins, 4096);
    }

    let shared = Arc::new(Shared::new());
    let mut attempts = 0usize;
    let failed = catch_unwind(AssertUnwindSafe(|| {
        workers::start_with(&shared, 4, |body| {
            attempts += 1;
            if attempts == 3 {
                Err(std::io::Error::other("spawn boom"))
            } else {
                Ok(std::thread::spawn(body))
            }
        });
    }));
    assert!(failed.is_err(), "spawn 失败必须 panic");
    assert_eq!(attempts, 3);
    assert!(shared.stopped.load(Ordering::Acquire));
    assert_eq!(shared.epoch.load(Ordering::Acquire), 1);

    let shared = Arc::new(Shared::new());
    let hits = Arc::new(AtomicUsize::new(0));
    let h = Arc::clone(&hits);
    *lock::lock(&shared.job) = Some(Arc::new(job::Job::new(move |k| {
        assert_eq!(k, 1);
        h.fetch_add(1, Ordering::SeqCst);
    })));
    shared.pending.store(1, Ordering::Release);
    shared.epoch.store(1, Ordering::Release);
    let worker_shared = Arc::clone(&shared);
    let worker = std::thread::spawn(move || Shared::worker_loop(worker_shared, 1));
    for _ in 0..1000 {
        if shared.pending.load(Ordering::Acquire) == 0 {
            break;
        }
        std::thread::sleep(Duration::from_millis(1));
    }
    assert_eq!(shared.pending.load(Ordering::Acquire), 0);
    assert_eq!(hits.load(Ordering::SeqCst), 1);
    shared.stopped.store(true, Ordering::Release);
    shared.epoch.fetch_add(1, Ordering::Release);
    worker.join().unwrap();
}
