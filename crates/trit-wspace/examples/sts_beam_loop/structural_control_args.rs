//! 结构编辑公共控制参数（positive weight / 残差层改动预算）解析与校验。
use crate::cli::Args;

pub(crate) fn try_parse(args: &mut Args, arg: &str, it: &mut impl Iterator<Item = String>) -> bool {
    let raw = match arg {
        "--positive-weight" | "--residual-edit-budget" => it.next().expect(arg),
        _ => return false,
    };
    let parsed: f64 = raw.parse().expect(arg);
    if arg == "--positive-weight" {
        args.gen_opts.structural.positive_weight = parsed;
    } else {
        args.gen_opts.structural.residual_edit_budget = parsed;
    }
    true
}

pub(crate) fn validate(args: &Args) {
    let s = &args.gen_opts.structural;
    assert!(
        s.positive_weight.is_finite() && (0.1..=20.0).contains(&s.positive_weight),
        "--positive-weight 越界"
    );
    assert!(
        s.residual_edit_budget.is_finite() && (0.0..=1.0).contains(&s.residual_edit_budget),
        "--residual-edit-budget 越界"
    );
}
