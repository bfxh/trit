//! 符号审计输出（拆分子模块）。

use trit_jepa::SymbolicReport;

pub(crate) fn print_symbolic(sym: &SymbolicReport) {
    println!("\n## trit-symbolic exact audit");
    let rows = [
        ("SIR exact rational S+I+R=1", sym.sir_sum),
        ("oscillator exact x²+y²=1", sym.oscillator_invariant),
        (
            "oscillator quadratic solve y from x,Q",
            sym.oscillator_quadratic,
        ),
        ("oscillator 2x2 inverse rotation", sym.oscillator_linear),
        (
            "oscillator Q(R(t,1))=t²+1 polynomial",
            sym.polynomial_identity,
        ),
    ];
    for (name, r) in rows {
        println!(
            "- {name}: {}/{} pass (failures={})",
            r.checks - r.failures,
            r.checks,
            r.failures
        );
    }
    let r = &sym.repair;
    println!(
        "- probe SIR repair: checked={} already_exact={} repaired_ok={} max_abs_shift={:.4}",
        r.checked, r.already_exact, r.repaired_ok, r.max_abs_shift
    );
}
