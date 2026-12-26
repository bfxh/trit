use super::*;

#[test]
fn packing_round_trips_across_word_boundaries() {
    for len in [1usize, 31, 32, 33, 100] {
        let a: Vec<i32> = (0..len).map(|i| (i % 3) as i32 - 1).collect();
        let b: Vec<i32> = (0..len).map(|i| ((i * 2) % 3) as i32 - 1).collect();
        let (a_pos, a_neg) = pack_dual_rail(&a);
        let (b_pos, b_neg) = pack_dual_rail(&b);
        assert_eq!(
            dot_words(&a_pos, &a_neg, &b_pos, &b_neg),
            dot_scalar(&a, &b),
            "len={len}"
        );
    }
}

#[test]
fn all_four_sign_products_are_counted() {
    // 四种组合各出现一次：(+1,-1) 与 (-1,+1) 各贡献 -1，(+1,+1)=+1，(-1,-1)=+1。
    let (a_pos, a_neg) = pack_dual_rail(&[1, -1, 1, -1]);
    let (b_pos, b_neg) = pack_dual_rail(&[-1, 1, 1, -1]);
    assert_eq!(dot_words(&a_pos, &a_neg, &b_pos, &b_neg), 0);
    assert_eq!(dot_scalar(&[1, -1, 1, -1], &[-1, 1, 1, -1]), 0);
    // 只保留最后一个乘积 (-1)(-1)=+1，其余为 -1：净和 1-1-0+2 = 2。
    let (b2_pos, b2_neg) = pack_dual_rail(&[-1, -1, 1, -1]);
    assert_eq!(dot_words(&a_pos, &a_neg, &b2_pos, &b2_neg), 2);
}

#[test]
fn positive_vectors_do_not_land_on_the_negative_rail() {
    // a 只有 +1、b 只有 -1：两侧必须落在不同导轨，乘积才是 -1。
    // （若 a、b 同形，把 +1 写错到负导轨会两边同时错、结果反而对得上。）
    let (a_pos, a_neg) = pack_dual_rail(&[1, 0, 0, 0]);
    let (b_pos, b_neg) = pack_dual_rail(&[-1, 0, 0, 0]);
    assert_eq!(dot_words(&a_pos, &a_neg, &b_pos, &b_neg), -1);
}

#[test]
fn column_packing_and_matmul_match_scalar_reference() {
    // 非整字边界（k=100 → 4 字尾 28 位零填充）+ 非方阵，边界与转置一起钉。
    let m = 7usize;
    let k = 100usize;
    let n = 5usize;
    let mut state = 0x9E37_79B9_7F4A_7C15u64;
    let mut next = || {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        (state % 3) as i32 - 1
    };
    let a: Vec<i32> = (0..m * k).map(|_| next()).collect();
    let b: Vec<i32> = (0..k * n).map(|_| next()).collect();
    let mut a_rows: Vec<Vec<i32>> = Vec::new();
    for row in 0..m {
        a_rows.push(a[row * k..(row + 1) * k].to_vec());
    }
    let (a_pos, a_neg) = pack_rows(&a, k);
    let (b_pos, b_neg) = pack_columns(&b, k, n);
    let packed = matmul_words(m, n, &a_pos, &a_neg, &b_pos, &b_neg);
    for row in 0..m {
        for col in 0..n {
            let column: Vec<i32> = (0..k).map(|r| b[r * n + col]).collect();
            let expected = dot_scalar(&a_rows[row], &column);
            assert_eq!(
                packed[row * n + col],
                expected,
                "({row},{col}) 打包路径与标量参考不一致"
            );
        }
    }
}

#[test]
fn zeros_do_not_contribute() {
    let (a_pos, a_neg) = pack_dual_rail(&[1, 0, -1, 0]);
    let (b_pos, b_neg) = pack_dual_rail(&[1, 1, -1, -1]);
    assert_eq!(dot_words(&a_pos, &a_neg, &b_pos, &b_neg), 2);
}
