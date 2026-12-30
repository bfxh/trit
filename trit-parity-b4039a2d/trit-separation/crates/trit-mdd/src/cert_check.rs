use std::collections::HashSet;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_eval::{Assignment, decode_assignment, eval};

use crate::cert::{AssignmentWitness, CertError, TableCert};

pub(crate) fn verify_table(
    cert: &TableCert,
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
    max_points: u64,
) -> Result<(), CertError> {
    if cert.alg != alg || &cert.lhs != lhs || &cert.rhs != rhs {
        return Err(CertError::StatementMismatch);
    }
    let declared: HashSet<&str> = cert.vars.iter().map(String::as_str).collect();
    let covered = lhs
        .variables()
        .iter()
        .chain(&rhs.variables())
        .all(|name| declared.contains(name.as_str()));
    if declared.len() != cert.vars.len() || !covered {
        return Err(CertError::StatementMismatch);
    }
    let actual = u32::try_from(cert.vars.len())
        .ok()
        .and_then(|n| 3u64.checked_pow(n))
        .ok_or(CertError::PointBudget {
            points: u64::MAX,
            limit: max_points,
        })?;
    if actual != cert.points {
        return Err(CertError::PointCountMismatch {
            claimed: cert.points,
            actual,
        });
    }
    if actual > max_points {
        return Err(CertError::PointBudget {
            points: actual,
            limit: max_points,
        });
    }
    for index in 0..actual {
        let assignment = decode_assignment(index, &cert.vars);
        let left = eval(lhs, &assignment, alg);
        let right = eval(rhs, &assignment, alg);
        if left != right {
            return Err(CertError::TableMismatch {
                index,
                lhs: left,
                rhs: right,
            });
        }
    }
    Ok(())
}

pub(crate) fn verify_witness(
    witness: &AssignmentWitness,
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
) -> Result<(), CertError> {
    if witness.values.len() != witness.vars.len() {
        return Err(CertError::StatementMismatch);
    }
    let mut assignment = Assignment::new();
    for (name, value) in witness.vars.iter().zip(&witness.values) {
        assignment.set(name.clone(), *value);
    }
    let left = eval(lhs, &assignment, alg);
    let right = eval(rhs, &assignment, alg);
    if left != witness.lhs {
        return Err(CertError::WitnessValueMismatch {
            recorded: witness.lhs,
            actual: left,
        });
    }
    if right != witness.rhs {
        return Err(CertError::WitnessValueMismatch {
            recorded: witness.rhs,
            actual: right,
        });
    }
    if left == right {
        return Err(CertError::WitnessNotRefuting(left));
    }
    Ok(())
}
