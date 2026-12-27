//! 单切分搜索后的外部 STS 数据审计（不参与候选搜索与 guard）。

use serde_json::{Value, json};
use trit_wspace::{Net, Trit};

use crate::cli::Args;
use crate::data::{self, Loaded};

struct EvalData {
    sentences: Vec<Vec<Trit>>,
    pairs: Vec<(usize, usize, bool)>,
    want: Vec<bool>,
    base_pred: Vec<bool>,
}

fn load(path: &str, base_net: &Net, threshold: f32, cols: usize) -> EvalData {
    let payload: Value = serde_json::from_str(&std::fs::read_to_string(path).expect("eval pairs"))
        .expect("eval json");
    let items = payload
        .get("pairs")
        .and_then(Value::as_array)
        .expect("eval pairs 数组");
    let mut sentences = Vec::with_capacity(items.len() * 2);
    let mut pairs = Vec::with_capacity(items.len());
    let mut want = Vec::with_capacity(items.len());
    for item in items {
        let (a, b) = (data::floats(item, "a"), data::floats(item, "b"));
        assert!(a.len() == cols && b.len() == cols, "eval 维度不一致");
        let label = data::label_of(item, &a, &b, threshold);
        sentences.push(data::trit_row(&a));
        sentences.push(data::trit_row(&b));
        pairs.push((2 * pairs.len(), 2 * pairs.len() + 1, label));
        want.push(label);
    }
    let base_pred = data::judge(base_net, &pairs, &sentences, threshold);
    EvalData {
        sentences,
        pairs,
        want,
        base_pred,
    }
}

pub(crate) fn audit(args: &Args, data: &Loaded, final_net: &Net) -> Option<Value> {
    let path = args.eval_pairs.as_deref()?;
    let eval = load(path, &data.base_net, args.threshold, data.cols);
    let all: Vec<usize> = (0..eval.pairs.len()).collect();
    let final_pred = data::judge(final_net, &eval.pairs, &eval.sentences, args.threshold);
    let baseline = data::metrics(&eval.base_pred, &eval.want, &all);
    let final_metrics = data::metrics(&final_pred, &eval.want, &all);
    let keep_regressions = data::keep_regressions(&eval.base_pred, &final_pred, &eval.want, &all);
    let base_wrong = baseline["wrong"].as_u64().unwrap_or(0) as i64;
    let final_wrong = final_metrics["wrong"].as_u64().unwrap_or(0) as i64;
    let fixed = base_wrong + keep_regressions as i64 - final_wrong;
    Some(json!({
        "pairs_file": path,
        "pairs": eval.pairs.len(),
        "baseline": baseline,
        "final": final_metrics,
        "wrong_delta": final_wrong - base_wrong,
        "keep_regressions": keep_regressions,
        "fixed_regressed_pairs": fixed,
        "certified": keep_regressions == 0,
    }))
}
