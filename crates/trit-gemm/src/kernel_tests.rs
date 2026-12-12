use super::*;

fn xorshift(state: &mut u64) -> u64 {
    let mut x = *state;
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    *state = x;
    x
}

fn trits(count: usize, seed: u64) -> Vec<i8> {
    let mut state = seed | 1;
    (0..count)
        .map(|_| match xorshift(&mut state) % 3 {
            0 => -1,
            1 => 0,
            _ => 1,
        })
        .collect()
}

#[test]
fn bit_parallel_matches_naive() {
    for (m, n, k) in [
        (1, 1, 1),
        (1, 4, 1),
        (2, 5, 2),
        (3, 5, 7),
        (4, 12, 3),
        (4, 4, 64),
        (5, 3, 65),
        (8, 9, 130),
    ] {
        let a = trits(m * k, 0x1234_5678 ^ m as u64);
        let b = trits(k * n, 0x9abc_def0 ^ n as u64);
        let fast = gemm(m, n, k, &a, &b).expect("合法");
        let slow = gemm_naive(m, n, k, &a, &b).expect("合法");
        assert_eq!(fast, slow, "形状 {m}×{n}×{k}");
    }
}

#[test]
fn k_zero_gives_zeros() {
    assert_eq!(gemm(2, 3, 0, &[], &[]).expect("合法"), vec![0; 6]);
}

#[test]
fn threads_do_not_change_results() {
    let (m, n, k) = (7, 11, 70);
    let a = trits(m * k, 42);
    let b = trits(k * n, 43);
    let pa = pack_rows(m, k, &a).expect("合法");
    let pb = pack_cols(k, n, &b).expect("合法");
    let single = gemm_packed_threads(&pa, &pb, 1).expect("合法");
    for threads in [2, 3, 8] {
        assert_eq!(
            gemm_packed_threads(&pa, &pb, threads).expect("合法"),
            single
        );
    }
}

#[test]
fn shape_mismatch_is_reported() {
    assert_eq!(
        gemm(2, 2, 3, &[0; 6], &[0; 4]),
        Err(GemmError::Shape {
            expected: 6,
            got: 4
        })
    );
    let pa = pack_rows(2, 3, &[0; 6]).expect("合法");
    let pb = pack_cols(2, 2, &[0; 4]).expect("合法");
    assert_eq!(
        gemm_packed(&pa, &pb),
        Err(GemmError::Mismatch { k: 3, rows: 2 })
    );
    assert!(matches!(
        gemm(usize::MAX, 1, 2, &[], &[]),
        Err(GemmError::Shape { .. })
    ));
    assert!(matches!(
        gemm_naive(usize::MAX, 1, 2, &[], &[]),
        Err(GemmError::Shape { .. })
    ));
}
