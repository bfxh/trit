//! `jepa_audit` 的格式化输出（从主程序拆出，保持单文件职责面与行数预算）。

use trit_jepa::eval::Anova;
use trit_jepa::{AuditReport, RolloutReport, SymbolicReport, System, TrainConfig, TrainReport};

pub(crate) fn print_report(
    system: System,
    report: &AuditReport,
    train: &TrainReport,
    cfg: &TrainConfig,
) {
    println!(
        "\n## system={} dim={} sizes(train/val/test)={}/{}/{}",
        system.name(),
        system.dim(),
        report.sizes.0,
        report.sizes.1,
        report.sizes.2
    );
    println!(
        "cfg: hidden={} latent={} epochs={} batch={} lr={} var_weight={} var_margin={} seed={}",
        cfg.hidden,
        cfg.latent,
        cfg.epochs,
        cfg.batch_size,
        cfg.lr,
        cfg.var_weight,
        cfg.var_margin,
        cfg.seed
    );
    println!(
        "train: steps={} latent_cos={:.4} var_loss={:.4} total_loss={:.4}",
        train.steps, train.latent_cos, train.var_loss, train.total_loss
    );
    println!(
        "latent cosine: train={:.4} test={:.4}",
        report.train_cos, report.test_cos
    );
    println!("| method | R² | w_between | R²_within | R²_between | C_between | C_within |");
    println!("|---|---:|---:|---:|---:|---:|---:|");
    for m in &report.methods {
        println!(
            "| {} | {:.4} | {:.4} | {:.4} | {:.4} | {:.4} | {:.4} |",
            m.name,
            m.r2,
            m.anova.w_between,
            m.anova.r2_within,
            m.anova.r2_between,
            m.anova.c_between,
            m.anova.c_within
        );
    }
    if let Some(m) = report.methods.iter().find(|m| m.name == "jepa-readout") {
        print!("jepa-readout ANOVA detail: ");
        print_anova(&m.anova);
    }
    println!(
        "probe physical {:?}: mean_R²={:.4} per_dim={:?} max_abs_err={:.4} lambda={}",
        report.probe.names,
        report.probe.mean_r2,
        report
            .probe
            .r2
            .iter()
            .map(|v| round4(*v))
            .collect::<Vec<_>>(),
        report.probe.max_abs_err,
        report.probe.lambda
    );
}

pub(crate) fn print_rollout(report: &RolloutReport) {
    println!(
        "branch policy: h16={} h32={}",
        if report.branch_jump16 {
            "jump16"
        } else {
            "main"
        },
        if report.branch_jump32 {
            "jump32"
        } else {
            "main"
        }
    );
    println!("rollout R² by horizon (test windows):");
    println!(
        "| horizon | jepa | jepa-calibrated | jepa-branch | jepa-teacher | ridge-rollout | persist | linear-extrap |"
    );
    println!("|---:|---:|---:|---:|---:|---:|---:|---:|");
    for i in 0..report.horizons.len() {
        println!(
            "| {} | {:.4} | {:.4} | {:.4} | {:.4} | {:.4} | {:.4} | {:.4} |",
            report.horizons[i],
            report.jepa[i],
            report.jepa_calibrated[i],
            report.jepa_branch[i],
            report.jepa_teacher[i],
            report.ridge_rollout[i],
            report.persist[i],
            report.linear_extrap[i]
        );
    }
}

pub(crate) fn print_ood(system: System, report: &AuditReport, roll: &RolloutReport) {
    println!(
        "\n### OOD system={} (train/val 分布内，test 分布外；sizes={}/{}/{})",
        system.name(),
        report.sizes.0,
        report.sizes.1,
        report.sizes.2
    );
    println!("| method | R² | w_between | R²_within | R²_between |");
    println!("|---|---:|---:|---:|---:|");
    for m in &report.methods {
        println!(
            "| {} | {:.4} | {:.4} | {:.4} | {:.4} |",
            m.name, m.r2, m.anova.w_between, m.anova.r2_within, m.anova.r2_between
        );
    }
    println!(
        "OOD probe physical {:?}: mean_R²={:.4} per_dim={:?} max_abs_err={:.4}",
        report.probe.names,
        report.probe.mean_r2,
        report
            .probe
            .r2
            .iter()
            .map(|v| round4(*v))
            .collect::<Vec<_>>(),
        report.probe.max_abs_err
    );
    print!("OOD ");
    print_rollout(roll);
}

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

fn print_anova(a: &Anova) {
    println!(
        "SST_between={:.2} SST_within={:.2} SSE_between={:.2} SSE_within={:.2}",
        a.sst_between, a.sst_within, a.sse_between, a.sse_within
    );
}

fn round4(v: f64) -> f64 {
    (v * 10000.0).round() / 10000.0
}
