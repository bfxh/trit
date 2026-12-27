//! Lean `BelnapMerge` 模型锚点：四值格律、`merge_truth` / `merge_knowledge`
//! 的交换性/幂等性与 `T` 判定边界。
//!
//! 对应 `lean/TritFormal/BelnapMerge.lean`：
//! `consensus_*` / `gullibility_*` 格律、`mergeTruth_perm`、`mergeKnowledge_perm`、
//! `mergeTruth_eq_T_iff`、`mergeKnowledge_eq_T_iff`、`proofTriple_BelnapMerge_negative`。

use trit_belnap::{B4, merge_knowledge, merge_truth};

const ALL: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];
const NTF: [B4; 3] = [B4::N, B4::F, B4::T];

#[test]
fn lean_belnap_lattice_laws_anchor() {
    for a in ALL {
        assert_eq!(a.consensus(a), a);
        assert_eq!(a.gullibility(a), a);
        for b in ALL {
            assert_eq!(a.consensus(b), b.consensus(a));
            assert_eq!(a.gullibility(b), b.gullibility(a));
            assert_eq!(
                a.consensus(a.gullibility(b)),
                a,
                "consensus absorb {a:?} {b:?}"
            );
            assert_eq!(
                a.gullibility(a.consensus(b)),
                a,
                "gullibility absorb {a:?} {b:?}"
            );
            for c in ALL {
                assert_eq!(
                    a.consensus(b.consensus(c)),
                    a.consensus(b).consensus(c),
                    "consensus assoc {a:?} {b:?} {c:?}"
                );
                assert_eq!(
                    a.gullibility(b.gullibility(c)),
                    a.gullibility(b).gullibility(c),
                    "gullibility assoc {a:?} {b:?} {c:?}"
                );
                assert_eq!(
                    a.consensus(b.gullibility(c)),
                    a.consensus(b).gullibility(a.consensus(c)),
                    "consensus distrib {a:?} {b:?} {c:?}"
                );
                assert_eq!(
                    a.gullibility(b.consensus(c)),
                    a.gullibility(b).consensus(a.gullibility(c)),
                    "gullibility distrib {a:?} {b:?} {c:?}"
                );
            }
        }
    }
}

#[test]
fn lean_belnap_merge_perm_and_idem_anchor() {
    assert_eq!(merge_truth([]), B4::N);
    assert_eq!(merge_knowledge([]), B4::N);
    for a in ALL {
        assert_eq!(merge_truth([a]), a);
        assert_eq!(merge_knowledge([a]), a);
        assert_eq!(merge_truth([a, a]), a);
        assert_eq!(merge_knowledge([a, a]), a);
        for b in ALL {
            assert_eq!(merge_truth([a, b]), a.or(b));
            assert_eq!(merge_knowledge([a, b]), a.consensus(b));
            for c in ALL {
                let list = [a, b, c];
                let truth = merge_truth(list);
                let knowledge = merge_knowledge(list);
                let permutations = [
                    [a, b, c],
                    [a, c, b],
                    [b, a, c],
                    [b, c, a],
                    [c, a, b],
                    [c, b, a],
                ];
                for p in permutations {
                    assert_eq!(merge_truth(p), truth, "truth perm {p:?}");
                    assert_eq!(merge_knowledge(p), knowledge, "knowledge perm {p:?}");
                }
            }
        }
    }
}

#[test]
fn lean_belnap_merge_eq_t_boundary_anchor() {
    let lists = [
        vec![],
        vec![B4::N],
        vec![B4::F],
        vec![B4::T],
        vec![B4::N, B4::T],
        vec![B4::F, B4::T],
        vec![B4::T, B4::T],
    ];
    for claims in lists {
        let contains_t = claims.contains(&B4::T);
        let all_t = !claims.is_empty() && claims.iter().all(|c| *c == B4::T);
        assert_eq!(
            merge_truth(claims.iter().copied()) == B4::T,
            contains_t,
            "truth T iff contains T {claims:?}"
        );
        assert_eq!(
            merge_knowledge(claims.iter().copied()) == B4::T,
            all_t,
            "knowledge T iff nonempty all-T {claims:?}"
        );
    }
    // 两条定理的前提都是声明只取 N/F/T；B 不在前提内，不能用这两条 T 判定。
    assert_eq!(merge_truth([B4::T, B4::B]), B4::T);
    assert_eq!(merge_knowledge([B4::T, B4::B]), B4::T);
    // 反证锚点：同样两个来源，真序与知识序结果不同。
    assert_ne!(merge_truth([B4::T, B4::F]), merge_knowledge([B4::T, B4::F]));
    for a in NTF {
        for b in NTF {
            assert_eq!(merge_truth([a, b]), merge_truth([b, a]));
            assert_eq!(merge_knowledge([a, b]), merge_knowledge([b, a]));
        }
    }
}
