//! 第四十四轮红队：精确差分行级对齐工作量与普通差集候选编辑规模护栏。

use trit_wspace::{Layer, Net, Patch};

fn scaled_rows(scales: &[f32]) -> Net {
    let rows = scales.len();
    let layer = Layer::with_scales(rows, 1, &vec![0; rows], &vec![0; rows], scales.to_vec())
        .expect("layer");
    Net::new(vec![layer]).expect("net")
}

#[test]
fn r177_diff_exact_rejects_large_row_align_work() {
    let from = scaled_rows(&[1.0, 2.0, 3.0]);
    let to = scaled_rows(&[3.0, 2.0, 1.0]);
    let patch = Patch::diff_exact(&from, &to).expect("small row gauge");
    let mut got = from.clone();
    patch.apply(&mut got).expect("apply small");
    assert_eq!(got, to);

    let rows = 5000;
    let scales: Vec<f32> = (0..rows).map(|index| 1.0 + index as f32).collect();
    let mut reversed = scales.clone();
    reversed.reverse();
    let large_from = scaled_rows(&scales);
    let large_to = scaled_rows(&reversed);
    let error: trit_wspace::Error = Patch::diff_exact(&large_from, &large_to)
        .expect_err("large row alignment work must be rejected");
    assert!(error.to_string().contains("行级 gauge 对齐工作量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r178_patch_diff_rejects_large_candidate_edits() {
    let small = Net::zeros(&[2, 2]).expect("small net");
    let patch = Patch::diff(&small, &small).expect("small diff");
    assert!(patch.is_empty());

    let large = Net::zeros(&[1001, 1000]).expect("large net");
    let error = Patch::diff(&large, &large).expect_err("large diff candidates must be rejected");
    assert!(error.to_string().contains("权重补丁候选编辑估算"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}