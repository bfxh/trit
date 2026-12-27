//! `sts_beam_loop` 的数据加载、切分、预测、指标与输出小工具。
use crate::cli::Args;
use crate::policy::Rng;
pub(crate) use crate::steps::steps_json;
use serde_json::{Value, json};
use trit_wspace::certify::KeepReport;
use trit_wspace::safetensors::{self, Weights};
use trit_wspace::{Net, Trit};
#[path = "data_extra.rs"]
pub(crate) mod data_extra;
pub(crate) struct Loaded {
    pub(crate) sentences: Vec<Vec<Trit>>,
    pub(crate) pairs: Vec<(usize, usize, bool)>,
    pub(crate) want: Vec<bool>,
    pub(crate) xi: Vec<Vec<i8>>,
    pub(crate) base_net: Net,
    pub(crate) base_pred: Vec<bool>,
    pub(crate) base_count: usize,
    pub(crate) extra_train: Vec<usize>,
    pub(crate) rows: usize,
    pub(crate) cols: usize,
}
pub(crate) fn trit_row(values: &[f32]) -> Vec<Trit> {
    let layer = Weights {
        rows: 1,
        cols: values.len(),
        values: values.to_vec(),
    }
    .to_layer()
    .expect("ternarize sentence");
    (0..values.len())
        .map(|col| layer.trit(0, col).expect("trit"))
        .collect()
}
/// 与 fast 路径共用的精确平方阈值判定，避免 f32 开方在边界上翻转标签。
fn trit_positive(left: &[Trit], right: &[Trit], threshold_sq: f64) -> bool {
    let (mut dot, mut na, mut nb) = (0i64, 0i64, 0i64);
    for (a, b) in left.iter().zip(right) {
        let (x, y) = (i64::from(a.to_i8()), i64::from(b.to_i8()));
        dot += x * y;
        na += x * x;
        nb += y * y;
    }
    crate::math::predicted_positive(dot, na, nb, threshold_sq)
}
pub(crate) fn floats(item: &Value, key: &str) -> Vec<f32> {
    item.get(key)
        .and_then(Value::as_array)
        .expect("a/b 必须是数组")
        .iter()
        .map(|value| value.as_f64().expect("浮点数") as f32)
        .collect()
}
pub(crate) fn label_of(item: &Value, a: &[f32], b: &[f32], threshold: f32) -> bool {
    let threshold_sq = f64::from(threshold) * f64::from(threshold);
    match item.get("label").and_then(Value::as_str) {
        Some("positive") => true,
        Some("negative") => false,
        _ => trit_positive(&trit_row(a), &trit_row(b), threshold_sq),
    }
}
pub(crate) fn judge(
    net: &Net,
    pairs: &[(usize, usize, bool)],
    sentences: &[Vec<Trit>],
    threshold: f32,
) -> Vec<bool> {
    let threshold_sq = f64::from(threshold) * f64::from(threshold);
    pairs
        .iter()
        .map(|&(a, b, _)| {
            trit_positive(
                &net.forward(&sentences[a]).expect("forward a"),
                &net.forward(&sentences[b]).expect("forward b"),
                threshold_sq,
            )
        })
        .collect()
}
pub(crate) fn reports(want: &[bool], before: &[bool], after: &[bool]) -> (KeepReport, KeepReport) {
    let (mut keep, mut edit) = (Vec::new(), Vec::new());
    for index in 0..want.len() {
        let bucket = if before[index] == want[index] {
            &mut keep
        } else {
            &mut edit
        };
        bucket.push((want[index], before[index], after[index]));
    }
    let build = |items: &[(bool, bool, bool)]| {
        let pick = |f: fn(&(bool, bool, bool)) -> bool| items.iter().map(f).collect::<Vec<_>>();
        KeepReport::from_verdicts(&pick(|i| i.0), &pick(|i| i.1), &pick(|i| i.2), 64)
    };
    (build(&keep), build(&edit))
}

pub(crate) fn metrics(pred: &[bool], want: &[bool], indices: &[usize]) -> Value {
    let mut right = 0usize;
    for &index in indices {
        right += usize::from(pred[index] == want[index]);
    }
    json!({"pairs": indices.len(), "right": right, "wrong": indices.len() - right})
}

pub(crate) fn keep_regressions(
    before: &[bool],
    after: &[bool],
    want: &[bool],
    indices: &[usize],
) -> usize {
    indices
        .iter()
        .filter(|&&index| before[index] == want[index] && after[index] != want[index])
        .count()
}

pub(crate) fn load(args: &Args) -> Loaded {
    let payload: Value =
        serde_json::from_str(&std::fs::read_to_string(&args.pairs).expect("pairs")).expect("json");
    let items = payload
        .get("pairs")
        .and_then(Value::as_array)
        .expect("pairs 数组");
    let query = safetensors::read_tensor(&args.safetensors, &args.query).expect("query tensor");
    assert!(query.rows == query.cols && query.rows > 0);
    let base_net = Net::new(vec![query.to_layer().expect("ternary query")]).expect("student net");
    let mut sentences = Vec::with_capacity(items.len() * 2);
    let mut pairs = Vec::with_capacity(items.len());
    let mut want = Vec::with_capacity(items.len());
    for item in items {
        let (a, b) = (floats(item, "a"), floats(item, "b"));
        assert_eq!(a.len(), query.cols);
        assert_eq!(b.len(), query.cols);
        let label = label_of(item, &a, &b, args.threshold);
        sentences.push(trit_row(&a));
        sentences.push(trit_row(&b));
        pairs.push((2 * pairs.len(), 2 * pairs.len() + 1, label));
        want.push(label);
    }
    let base_count = pairs.len();
    let extra_train =
        data_extra::append_extra(args, query.cols, &mut pairs, &mut want, &mut sentences);
    let xi: Vec<Vec<i8>> = sentences
        .iter()
        .map(|row| row.iter().map(|trit| trit.to_i8()).collect())
        .collect();
    let base_pred = judge(&base_net, &pairs, &sentences, args.threshold);
    Loaded {
        sentences,
        pairs,
        want,
        xi,
        base_net,
        base_pred,
        base_count,
        extra_train,
        rows: query.rows,
        cols: query.cols,
    }
}

pub(crate) fn split_indices(n: usize, train_ratio: usize, seed: u64) -> (Vec<usize>, Vec<usize>) {
    let mut order: Vec<usize> = (0..n).collect();
    let mut rng = Rng::new(seed);
    for i in (1..n).rev() {
        let j = (rng.next() as usize) % (i + 1);
        order.swap(i, j);
    }
    let split = n * train_ratio / 10;
    (order[..split].to_vec(), order[split..].to_vec())
}

pub(crate) fn guard_pairs(
    data: &Loaded,
    mode: &str,
    train: &[usize],
    val: &[usize],
) -> Vec<(usize, usize, bool)> {
    let indices: Vec<usize> = match mode {
        "val" => val
            .iter()
            .copied()
            .filter(|&index| data.base_pred[index] == data.want[index])
            .collect(),
        "train" => train
            .iter()
            .copied()
            .filter(|&index| data.base_pred[index] == data.want[index])
            .collect(),
        "all" => (0..data.pairs.len())
            .filter(|&index| data.base_pred[index] == data.want[index])
            .collect(),
        _ => Vec::new(),
    };
    indices.into_iter().map(|index| data.pairs[index]).collect()
}

pub(crate) fn emit(report: &Value, out: Option<&str>) {
    let text = serde_json::to_string_pretty(report).expect("json");
    if let Some(path) = out {
        std::fs::write(path, &text).expect("write report");
    }
    println!("{text}");
}
