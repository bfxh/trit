//! Lean `DratCert` 模型锚点：`verify_drat` 的 RUP、RAT、删除、重言式与反例边界。
//!
//! 对应 `lean/TritFormal/DratCert.lean`：
//! `rupRefutes_sound`、`sat_cons_of_rat`、`checkOK_sound` 与
//! `proofTriple_DratCert_negative`。Lean 侧证明的是检查规则语义
//! （接受 ⇒ 活跃 CNF 不可满足）；这里对真实 Rust 检查器逐例对拍。

use trit_sat::cert::{CertError, CertLimits, Cnf, DratProof, ProofStep, verify_drat};

fn two_var_unsat() -> Cnf {
    two_var_unsat_with_vars(2)
}

fn two_var_unsat_with_vars(num_vars: usize) -> Cnf {
    Cnf::new(
        num_vars,
        vec![vec![1, 2], vec![-1, 2], vec![1, -2], vec![-1, -2]],
    )
    .expect("2 变量全四子句 CNF 合法")
}

#[test]
fn lean_drat_cert_rup_core_anchor() {
    let cnf = two_var_unsat();
    let proof = DratProof::parse("1 0\n2 0\n0\n", CertLimits::default()).expect("DRAT 合法");
    let stats = verify_drat(&cnf, &proof).expect("RUP 证明应通过");
    assert_eq!(stats.additions, 3);
    assert_eq!(stats.rup_steps, 3);
    assert_eq!(stats.rat_steps, 0);

    // 根层单位传播冲突无需任何添加步骤即可接受（Lean `CheckOK.last` 分支）。
    let root_conflict = Cnf::new(1, vec![vec![1], vec![-1]]).expect("CNF 合法");
    let empty = DratProof::parse("", CertLimits::default()).expect("空证书合法");
    let stats = verify_drat(&root_conflict, &empty).expect("根层冲突应接受");
    assert_eq!(stats.additions, 0);
    assert_eq!(stats.rup_steps, 0);

    // 初始根层冲突在进入步骤循环前就接受，后续步骤不应被计入。
    let junk = DratProof::parse("d 1 0\n", CertLimits::default()).expect("DRAT 合法");
    let stats = verify_drat(&root_conflict, &junk).expect("初始根层冲突应提前接受");
    assert_eq!(stats.additions, 0);
    assert_eq!(stats.deletions, 0);

    // 初始 CNF 含空子句：不可满足，检查器直接接受（即使证书带步骤）。
    let has_empty = Cnf::new(0, vec![vec![]]).expect("空子句 CNF 合法");
    assert!(verify_drat(&has_empty, &empty).is_ok());
    let extra = DratProof::parse("1 0\n", CertLimits::default()).expect("DRAT 合法");
    assert!(verify_drat(&has_empty, &extra).is_ok());

    // 去掉一条子句后 CNF 可满足，空子句不再有 RUP 依据。
    let satisfiable = Cnf::new(2, vec![vec![1, 2], vec![-1, 2], vec![1, -2]]).expect("CNF 合法");
    let bad = DratProof::parse("0\n", CertLimits::default()).expect("DRAT 合法");
    assert!(matches!(
        verify_drat(&satisfiable, &bad),
        Err(CertError::InvalidProofStep { .. }) | Err(CertError::MissingEmptyClause)
    ));
}

#[test]
fn lean_drat_cert_rat_and_delete_anchor() {
    let cnf = two_var_unsat_with_vars(3);
    let proof =
        DratProof::parse("3 0\nd 3 0\n1 0\n2 0\n0\n", CertLimits::default()).expect("DRAT 合法");
    let stats = verify_drat(&cnf, &proof).expect("含 RAT 与删除的证明应通过");
    assert_eq!(stats.additions, 4);
    assert_eq!(stats.deletions, 1);
    assert_eq!(stats.rat_steps, 1);
    assert_eq!(stats.rup_steps, 3);

    // 删除全部原始子句后，空子句不能凭空通过 RUP。
    let deletes_only = DratProof::parse(
        "d 1 2 0\nd -1 2 0\nd 1 -2 0\nd -1 -2 0\n0\n",
        CertLimits::default(),
    )
    .expect("DRAT 合法");
    assert_eq!(
        verify_drat(&cnf, &deletes_only),
        Err(CertError::InvalidProofStep { step: 4 })
    );
}

#[test]
fn lean_drat_cert_tautology_and_noop_delete_anchor() {
    let cnf = two_var_unsat_with_vars(3);
    let proof =
        DratProof::parse("-3 3 0\nd 3 0\n1 0\n2 0\n0\n", CertLimits::default()).expect("DRAT 合法");
    assert_eq!(
        proof.steps(),
        &[
            ProofStep::Add(vec![-3, 3]),
            ProofStep::Delete(vec![3]),
            ProofStep::Add(vec![1]),
            ProofStep::Add(vec![2]),
            ProofStep::Add(vec![]),
        ]
    );
    let stats = verify_drat(&cnf, &proof).expect("重言式与空操作删除应通过");
    assert_eq!(stats.additions, 4);
    assert_eq!(stats.deletions, 1);
    assert_eq!(stats.rup_steps, 4);
    assert_eq!(stats.rat_steps, 0);
}

#[test]
fn lean_drat_cert_order_insensitive_delete_anchor() {
    // Lean `removeClause` 按 `cert.rs::same_clause` 忽略子句内文字顺序：
    // 删除 `2 1 0` 应命中活跃子句 `1 2 0`，最终活跃子句数为 5 而不是 6。
    let cnf = two_var_unsat_with_vars(3);
    let proof = DratProof::parse("3 0\nd 3 0\n1 0\n2 0\nd 2 1 0\n0\n", CertLimits::default())
        .expect("DRAT 合法");
    let stats = verify_drat(&cnf, &proof).expect("顺序无关删除应通过");
    assert_eq!(stats.additions, 4);
    assert_eq!(stats.deletions, 2);
    assert_eq!(stats.rup_steps, 3);
    assert_eq!(stats.rat_steps, 1);
    assert_eq!(stats.active_clauses, 5);
}

#[test]
fn lean_drat_cert_negative_rat_anchor() {
    // 对应 Lean `proofTriple_DratCert_negative`：F={p} 时添加 ¬p 既非 RUP，
    // 消解子句 [] 也不是 RUP（F 可满足），因此必须拒绝。
    let unit = Cnf::new(1, vec![vec![1]]).expect("CNF 合法");
    let proof = DratProof::parse("-1 0\n", CertLimits::default()).expect("DRAT 合法");
    assert_eq!(
        verify_drat(&unit, &proof),
        Err(CertError::InvalidProofStep { step: 0 })
    );

    // 删除后无法再推出冲突；篡改 CNF 也必须拒绝原证书。
    let cnf = two_var_unsat();
    let proof = DratProof::parse("1 0\n2 0\n0\n", CertLimits::default()).expect("DRAT 合法");
    let mut tampered: Vec<Vec<i32>> = cnf.clauses().to_vec();
    tampered.pop().expect("CNF 不应为空");
    let tampered_cnf = Cnf::new(cnf.num_vars(), tampered).expect("篡改后 CNF 仍合法");
    assert!(verify_drat(&tampered_cnf, &proof).is_err());
}
