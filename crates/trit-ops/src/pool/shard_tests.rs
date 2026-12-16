//! 分片不变量：每段有序、段间首尾相接、并集正好是 `0..len`；`usize::MAX` 不许溢出。

use super::of;

#[test]
fn shards_tile_the_whole_range_exactly_once() {
    for len in 0..=300usize {
        for n in 1..=16usize {
            let mut next = 0;
            for k in 0..n {
                let r = of(len, n, k);
                assert_eq!(r.start, next, "段与段之间断开了：len={len} n={n} k={k}");
                assert!(r.end >= r.start, "段有倒退：{r:?}");
                next = r.end;
            }
            assert_eq!(next, len, "最后一段没走到 len：len={len} n={n}");
        }
    }
}

#[test]
fn shard_arithmetic_saturates_instead_of_overflowing() {
    // 两段时 `start + chunk` 正好是 `2^64`：不饱和会在 debug 下 panic、release 下回绕成空段。
    assert_eq!(of(usize::MAX, 2, 1), (1usize << 63)..usize::MAX);
    let tail = of(usize::MAX, 3, 2);
    assert_eq!(tail.end, usize::MAX);
    assert!(tail.start <= tail.end);
}
