use super::*;
use crate::search::initial_state;
use trit_wspace::Net;

fn change(state: &State, ctx: &Ctx, row: usize, col: usize, to: i8) -> Change {
    let from = ctx.old_value(&state.net, row, col);
    Change {
        row,
        col,
        from,
        to: if to == from { -from } else { to },
        bias: false,
    }
}

#[test]
fn pair_cost_matches_applied_state_for_same_and_distinct_rows() {
    let net = Net::random(&[4, 4], 7).expect("net");
    let xi = vec![
        vec![1, 0, -1, 0],
        vec![0, 1, 0, -1],
        vec![1, -1, 1, 0],
        vec![-1, 0, 0, 1],
    ];
    let pairs = vec![(0, 1, true), (1, 2, false), (2, 3, true), (0, 3, false)];
    let want: Vec<bool> = pairs.iter().map(|pair| pair.2).collect();
    let ctx = Ctx::new(
        xi,
        pairs,
        want,
        &[0, 1, 2, 3],
        4,
        4,
        0.5,
        "margin",
        0.05,
        &net,
        Vec::new(),
        0.0,
        0.0,
        false,
        "weights",
        0,
    );
    let state = initial_state(net, &ctx);
    let c1 = change(&state, &ctx, 0, 1, 1);
    let c2 = change(&state, &ctx, 2, 3, -1);
    let c3 = change(&state, &ctx, 0, 2, -1);
    for (first, second) in [(c1, c2), (c1, c3)] {
        let expected = eval_pair_cost(&state, &ctx, first, second, f64::INFINITY);
        let out = apply_action(
            &state,
            Action {
                first,
                second: Some(second),
            },
            0.0,
            &ctx,
        );
        assert!((expected - out.cost).abs() < 1e-9);
        assert_eq!(out.steps.last().expect("step").changes.len(), 2);
    }
}
