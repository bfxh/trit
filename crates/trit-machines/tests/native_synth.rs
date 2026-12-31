//! Public-API truth tables for the NTVM-1 synthesis module.

use trit_machines::native::Trit;
use trit_machines::native::synth::{
    Column, ROWS, Summary, UNARY_IDENTITY, k3_inputs, k3_round, k3_targets, unary_apply, unary_code,
};

#[test]
fn column_from_rows_from_fn_rows_and_get_agree_on_the_27_rows() {
    let [x, y, z] = k3_inputs();
    let rebuilt_x = Column::from_rows(&x.rows());
    assert_eq!(rebuilt_x, x);
    assert_eq!(Column::from_fn(|a, _, _| a), x, "from_fn keeps x slowest");
    assert_eq!(Column::from_fn(|_, b, _| b), y);
    assert_eq!(Column::from_fn(|_, _, c| c), z);
    for row in 0..ROWS {
        assert_eq!(x.get(row), Trit::ALL[row / 9]);
        assert_eq!(y.get(row), Trit::ALL[(row / 3) % 3]);
        assert_eq!(z.get(row), Trit::ALL[row % 3]);
    }
}

#[test]
fn unary_apply_unary_code_and_identity_cover_all_27_functions() {
    for function in 0..27u8 {
        let outputs = [Trit::Neg, Trit::Zero, Trit::Pos].map(|x| unary_apply(function, x));
        assert_eq!(unary_code(outputs), function);
        for x in Trit::ALL {
            assert_eq!(unary_apply(UNARY_IDENTITY, x), x);
        }
    }
}

#[test]
fn summary_get_and_column_roundtrip_one_round() {
    let [x, y, z] = k3_inputs();
    let one_round = k3_targets(1).r0;
    let summary = Summary::from_column(one_round);
    assert_eq!(summary.column(), one_round);
    for y_trit in Trit::ALL {
        for z_trit in Trit::ALL {
            let expected = unary_code([Trit::Neg, Trit::Zero, Trit::Pos].map(|x_trit| {
                let row = 9 * x_trit.code() as usize
                    + 3 * y_trit.code() as usize
                    + z_trit.code() as usize;
                k3_round(x.get(row), y.get(row), z.get(row)).0
            }));
            assert_eq!(summary.get(y_trit, z_trit), expected);
        }
    }
}

#[test]
fn scalar_k3_round_matches_every_column_of_the_first_round() {
    let [x, y, z] = k3_inputs();
    let round = k3_targets(1);
    for row in 0..ROWS {
        let (r0, r3, r4, r5) = k3_round(x.get(row), y.get(row), z.get(row));
        assert_eq!(r0, round.r0.get(row), "r0 row {row}");
        assert_eq!(r3, round.r3.get(row), "r3 row {row}");
        assert_eq!(r4, round.r4.get(row), "r4 row {row}");
        assert_eq!(r5, round.r5.get(row), "r5 row {row}");
    }
}
