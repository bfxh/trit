//! 额外训练 pairs 的加载（官方 STS-B train 作为 --extra-train-pairs）。

use serde_json::Value;

use super::{Loaded, floats, label_of, trit_row};
use crate::cli::Args;

pub(crate) fn append_extra(
    args: &Args,
    cols: usize,
    pairs: &mut Vec<(usize, usize, bool)>,
    want: &mut Vec<bool>,
    sentences: &mut Vec<Vec<trit_wspace::Trit>>,
) -> Vec<usize> {
    let Some(path) = &args.gen_opts.extra_train_pairs else {
        return Vec::new();
    };
    let payload: Value = serde_json::from_str(&std::fs::read_to_string(path).expect("extra train"))
        .expect("extra train json");
    let items = payload
        .get("pairs")
        .and_then(Value::as_array)
        .expect("extra pairs 数组");
    let mut extra_train = Vec::with_capacity(items.len());
    for item in items {
        let (a, b) = (floats(item, "a"), floats(item, "b"));
        assert_eq!(a.len(), cols);
        assert_eq!(b.len(), cols);
        let label = label_of(item, &a, &b, args.threshold);
        sentences.push(trit_row(&a));
        sentences.push(trit_row(&b));
        let index = pairs.len();
        pairs.push((2 * index, 2 * index + 1, label));
        want.push(label);
        extra_train.push(index);
    }
    extra_train
}

pub(crate) fn all_test_or_split(args: &Args, data: &Loaded) -> (Vec<usize>, Vec<usize>) {
    let (mut train, test) = if args.gen_opts.all_test {
        (Vec::new(), (0..data.base_count).collect())
    } else {
        super::split_indices(data.base_count, args.train_ratio, args.seed)
    };
    train.extend_from_slice(&data.extra_train);
    (train, test)
}
