use super::*;

fn reference(weights: &[i8], x: &[f32], shape: &Shape, out: &mut [f32]) {
    for row in 0..shape.rows {
        let mut acc = 0.0;
        for col in 0..shape.cols {
            acc += f32::from(weights[row * shape.cols + col]) * x[col];
        }
        out[row] = acc;
    }
}

#[test]
fn pack_matches_trit_core() {
    let values: Vec<i8> = (0..18).map(|i| [1, -1, 0][i % 3]).collect();
    let shape = Shape::new(2, 9).unwrap();
    let mut packed = vec![0u8; shape.weights_len()];
    pack_rows_i8(&values, &shape, &mut packed).unwrap();

    let trits: Vec<Ternary> = values
        .iter()
        .map(|&v| match v {
            -1 => Ternary::False,
            0 => Ternary::Unknown,
            _ => Ternary::True,
        })
        .collect();
    let row0 = trit_core::pack::pack(&trits[..9]);
    let row1 = trit_core::pack::pack(&trits[9..]);
    assert_eq!(&packed[..shape.gpr()], &row0[..]);
    assert_eq!(&packed[shape.gpr()..], &row1[..]);
}

#[test]
fn f32_gemv_matches_naive() {
    let shape = Shape::new(7, 23).unwrap();
    let mut weights = vec![0i8; shape.rows() * shape.cols()];
    let mut x = vec![0.0f32; shape.cols()];
    let mut state = 0x1234_5678u32;
    for value in &mut weights {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 16) % 3) as i8 - 1;
    }
    for value in &mut x {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
    }

    let mut packed = vec![0u8; shape.weights_len()];
    pack_rows_i8(&weights, &shape, &mut packed).unwrap();

    let mut tables = vec![0.0f32; shape.table_len()];
    build_tables_f32(&shape, &x, &mut tables).unwrap();
    let mut got = vec![0.0f32; shape.rows()];
    gemv_f32(&shape, &packed, &tables, &mut got).unwrap();

    let mut expected = vec![0.0f32; shape.rows()];
    reference(&weights, &x, &shape, &mut expected);

    for row in 0..shape.rows() {
        assert!((got[row] - expected[row]).abs() <= 1e-4, "row {row}");
    }
}

#[test]
fn f32_384x384_matches_naive() {
    let shape = Shape::new(384, 384).unwrap();
    let mut weights = vec![0i8; shape.rows() * shape.cols()];
    let mut x = vec![0.0f32; shape.cols()];
    let mut state = 0xdead_beefu32;
    for value in &mut weights {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 16) % 3) as i8 - 1;
    }
    for value in &mut x {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
    }

    let mut packed = vec![0u8; shape.weights_len()];
    pack_rows_i8(&weights, &shape, &mut packed).unwrap();
    let mut tables = vec![0.0f32; shape.table_len()];
    build_tables_f32(&shape, &x, &mut tables).unwrap();
    let mut got = vec![0.0f32; shape.rows()];
    gemv_f32(&shape, &packed, &tables, &mut got).unwrap();

    let mut expected = vec![0.0f32; shape.rows()];
    reference(&weights, &x, &shape, &mut expected);

    let mut max_abs = 0.0f32;
    for row in 0..shape.rows() {
        let diff = (got[row] - expected[row]).abs();
        if diff > max_abs {
            max_abs = diff;
        }
    }
    assert!(max_abs <= 2e-5, "384×384 与朴素参考差异过大：{max_abs}");
}

#[test]
fn q16_gemv_matches_f32_reference() {
    let shape = Shape::new(5, 17).unwrap();
    let mut weights = vec![0i8; shape.rows() * shape.cols()];
    let mut x = vec![0.0f32; shape.cols()];
    let mut state = 0x9e37_79b9u32;
    for value in &mut weights {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 16) % 3) as i8 - 1;
    }
    for value in &mut x {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
    }

    let mut packed = vec![0u8; shape.weights_len()];
    pack_rows_i8(&weights, &shape, &mut packed).unwrap();

    let x_q16: Vec<i32> = x.iter().map(|&v| (v * 65_536.0).round() as i32).collect();
    let mut tables = vec![0i32; shape.table_len()];
    build_tables_q16(&shape, &x_q16, &mut tables).unwrap();
    let mut got = vec![0i32; shape.rows()];
    gemv_q16(&shape, &packed, &tables, &mut got).unwrap();

    let mut expected = vec![0.0f32; shape.rows()];
    reference(&weights, &x, &shape, &mut expected);
    for row in 0..shape.rows() {
        let got_f32 = got[row] as f32 / 65_536.0;
        assert!((got_f32 - expected[row]).abs() <= 1e-3, "row {row}");
    }
}
