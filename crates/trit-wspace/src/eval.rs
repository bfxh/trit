//! 单次前向的验证评估：一次 `outputs_of` 同时算出 loss / exact / accuracy / 见证 / 混淆矩阵 / 行为签名。
//! 旧路径反复跑前向；这里把逐样本结果收进 [`Evaluation`]，所有读数从同一份输出派生。
//! 额外提供 [`audit`]：报读数前先审 oracle 自身（重复输入、矛盾标注、域覆盖、类别失衡、留出集差距、置信区间）。
use std::collections::HashMap;

use serde_json::{Value, json};

use crate::error::Result;
use crate::net::Net;
use crate::oracle::Oracle;
use crate::trit::Trit;

/// 单个期望类别的读数。
#[derive(Clone, Debug, PartialEq)]
pub struct ClassStat {
    /// 类别下标（一维输出 0/1 表示非正/正；多维输出是最大 trit 的位置）。
    pub label: usize,
    /// 该类的样本数（只计期望类别落在 `0..classes` 的样本）。
    pub count: usize,
    /// 该类的命中数。
    pub correct: usize,
    /// 该类命中率；无样本时为 0。
    pub accuracy: f64,
}

/// 分类读数：期望类别 × 预测类别。
#[derive(Clone, Debug, PartialEq)]
pub struct Classification {
    /// 类别数。
    pub classes: usize,
    /// 混淆矩阵（行=期望，列=预测）。
    pub confusion: Vec<Vec<usize>>,
    /// 逐类统计。
    pub per_class: Vec<ClassStat>,
}

impl Classification {
    /// 转成 JSON（键与 `wire::classification_value` 一致）。
    #[must_use]
    pub fn to_value(&self) -> Value {
        let per_class: Vec<Value> = self
            .per_class
            .iter()
            .map(|stat| {
                json!({
                    "label": stat.label,
                    "count": stat.count,
                    "correct": stat.correct,
                    "accuracy": stat.accuracy,
                })
            })
            .collect();
        json!({
            "classes": self.classes,
            "per_class": per_class,
            "confusion": self.confusion,
        })
    }
}

/// 一次完整评估：逐样本输出只保留一份。
#[derive(Clone, Debug)]
pub struct Evaluation {
    /// 网络在 oracle 上的逐样本输出。
    pub outputs: Vec<Vec<Trit>>,
    /// 失配样本下标（升序）。
    pub mismatches: Vec<usize>,
    /// 失配样本数。
    pub loss: usize,
    /// 逐样本准确率。
    pub accuracy: f32,
    /// 64 位行为指纹（与 `Behavior::signature` 同口径）。
    pub signature: u64,
    /// 分类读数。
    pub classification: Classification,
}

impl Evaluation {
    /// 是否逐样本完全一致。
    #[must_use]
    pub fn exact(&self) -> bool {
        self.loss == 0
    }

    /// 样本数。
    #[must_use]
    pub fn samples(&self) -> usize {
        self.outputs.len()
    }

    /// 读数（loss / exact / accuracy）。
    #[must_use]
    pub fn metrics_value(&self) -> Value {
        json!({
            "loss": self.loss,
            "exact": self.exact(),
            "accuracy": self.accuracy,
        })
    }

    /// 失配见证 → JSON；`limit` 控制返回条数（`0`=全部、`count` 始终是全量）。
    #[must_use]
    pub fn mismatches_value(&self, oracle: &Oracle, limit: usize) -> Value {
        let limit = if limit == 0 { usize::MAX } else { limit }.min(self.mismatches.len());
        let items: Vec<Value> = self
            .mismatches
            .iter()
            .take(limit)
            .filter_map(|&index| {
                let input = oracle.inputs().get(index)?;
                let want = oracle.outputs().get(index)?;
                let got = self.outputs.get(index)?;
                Some(json!({
                    "index": index,
                    "input": crate::wire::trits_text(input),
                    "want": crate::wire::trits_text(want),
                    "got": crate::wire::trits_text(got),
                }))
            })
            .collect();
        json!({
            "count": self.loss,
            "items": items,
            "truncated": self.loss > items.len(),
        })
    }
}

/// 跑一次前向，产出完整评估。
#[rustfmt::skip] pub fn evaluate(net: &Net, oracle: &Oracle) -> Result<Evaluation> {
    oracle.check_arch(net)?; let expected = oracle.outputs();
    let classes = expected.first().map_or(1, |row| if row.len() == 1 { 2 } else { row.len() });
    if classes > 1024 { return Err(crate::Error::Wire(format!("分类类别数 {classes} 超过上限 1024"))); }
    let outputs = oracle.outputs_of(net)?;
    let mut confusion = vec![vec![0usize; classes]; classes];
    let mut mismatches = Vec::new();
    let mut signature = 0xcbf2_9ce4_8422_2325_u64;
    for (index, (got, want)) in outputs.iter().zip(expected).enumerate() {
        signature = fnv(signature, &(got.len() as u64).to_le_bytes());
        for &trit in got {
            signature = fnv(signature, &[trit.to_i8() as u8]);
        }
        if got != want {
            mismatches.push(index);
        }
        let want_class = class_of(want);
        let got_class = class_of(got);
        if want_class < classes && got_class < classes {
            confusion[want_class][got_class] += 1;
        }
    }
    let loss = mismatches.len();
    let accuracy = if outputs.is_empty() {
        0.0
    } else {
        1.0 - loss as f32 / outputs.len() as f32
    };
    let per_class: Vec<ClassStat> = (0..classes)
        .map(|label| {
            let count: usize = confusion[label].iter().sum();
            let correct = confusion[label][label];
            ClassStat {
                label,
                count,
                correct,
                accuracy: if count == 0 {
                    0.0
                } else {
                    correct as f64 / count as f64
                },
            }
        })
        .collect();
    Ok(Evaluation {
        outputs,
        mismatches,
        loss,
        accuracy,
        signature,
        classification: Classification {
            classes,
            confusion,
            per_class,
        },
    })
}

/// 类别映射：一维输出按符号（`Neg/Zero` → 0，`Pos` → 1）；多维按最大 trit 的位置。
#[must_use]
pub fn class_of(values: &[Trit]) -> usize {
    if values.len() == 1 {
        return usize::from(values[0].to_i8() > 0);
    }
    let mut best = 0usize;
    let mut best_value = i8::MIN;
    for (index, trit) in values.iter().enumerate() {
        if trit.to_i8() > best_value {
            best_value = trit.to_i8();
            best = index;
        }
    }
    best
}

/// 行为验证块：把单次评估与 oracle 审计压成统一的 `verification` 结构。
///
/// `require_exact=true` 表示调用方要求行为完全一致（例如 `require_after`）；
/// 否则只报告读数，`ok` 由 oracle 自身是否自洽决定。
#[must_use]
pub fn behavioral_verification(
    evaluation: &Evaluation,
    audit: &OracleAudit,
    require_exact: bool,
) -> Value {
    let exact = evaluation.exact();
    let oracle_valid = audit.contradictions == 0;
    let sample_ok = audit.exhaustive || audit.samples >= 8;
    let holdout_ok = audit
        .holdout
        .as_ref()
        .is_none_or(|holdout| holdout.gap <= 0.05);
    let mut checks = vec![
        json!({"name": "oracle_valid", "ok": oracle_valid,
               "detail": format!("{} contradictions", audit.contradictions)}),
        json!({"name": "sample_sufficient", "ok": sample_ok,
        "detail": if audit.exhaustive {
            format!("{} samples, exhaustive domain", audit.samples)
        } else {
            format!("{} samples (need >= 8)", audit.samples)
        }}),
        json!({"name": "behavior_exact", "ok": exact,
               "detail": format!("loss {}", evaluation.loss)}),
    ];
    if let Some(holdout) = &audit.holdout {
        checks.push(json!({
            "name": "holdout_gap",
            "ok": holdout_ok,
            "detail": format!("gap {:.3} over {} samples", holdout.gap, holdout.holdout_samples),
        }));
    }
    // `ok` 是“验证通过”，不是“拿到了读数”：样本不足、留出集掉点、或行为不完全一致
    // 都不能算通过。`require_exact` 只控制调用方是否把非 exact 当成硬失败。
    let ok = oracle_valid && sample_ok && exact && holdout_ok;
    json!({
        "level": "behavioral",
        "ok": ok,
        "required_exact": require_exact,
        "checks": checks,
        "oracle": {
            "samples": audit.samples,
            "exhaustive": audit.exhaustive,
            "coverage": audit.coverage,
            "verdict": audit.verdict,
            "majority_baseline": audit.majority_baseline,
            "confidence": {"low": audit.confidence_low, "high": audit.confidence_high},
            "holdout": audit.holdout.as_ref().map(|holdout| json!({
                "holdout_samples": holdout.holdout_samples,
                "holdout_loss": holdout.holdout_loss,
                "gap": holdout.gap,
            })),
        },
        "warnings": audit.warnings,
    })
}

/// Oracle 审计结论。
#[derive(Clone, Debug)]
pub struct OracleAudit {
    /// 样本数。
    pub samples: usize,
    /// 输入维度。
    pub input_dim: usize,
    /// 输出维度。
    pub output_dim: usize,
    /// 互异输入数。
    pub unique_inputs: usize,
    /// 重复输入行数（`samples - unique_inputs`）。
    pub duplicates: usize,
    /// 同一输入对应不同输出的条目数；非零表示验证集自相矛盾。
    pub contradictions: usize,
    /// 输入域名称：`boolean` / `ternary` / `explicit`。
    pub domain: &'static str,
    /// 输入域大小；`explicit` 为 `None`。
    pub domain_size: Option<usize>,
    /// 覆盖率（互异输入 / 域大小）；`explicit` 为 `None`。
    pub coverage: Option<f64>,
    /// 是否穷举了整个声明域。
    pub exhaustive: bool,
    /// 期望类别的样本分布。
    pub class_counts: Vec<usize>,
    /// 多数类基线准确率（`max(class_counts) / samples`）。
    pub majority_baseline: f64,
    /// 95% Wilson 置信区间下界。
    pub confidence_low: f64,
    /// 95% Wilson 置信区间上界。
    pub confidence_high: f64,
    /// 留出集读数；穷举或样本过少时为 `None`。
    pub holdout: Option<Holdout>,
    /// 判决：`invalid` / `complete` / `exhaustive-fail` / `sampled-pass` /
    /// `sampled-fail` / `weak`。
    pub verdict: &'static str,
    /// 可行动的弱验证警告。
    pub warnings: Vec<String>,
    /// 审计是否做了逐输入去重（超大 oracle 会跳过以控内存）。
    pub deduplicated: bool,
}

/// 留出集读数（按样本下标 `index % 4 == 3` 固定留出 25%）。
#[derive(Clone, Debug, PartialEq)]
pub struct Holdout {
    /// 训练侧样本数。
    pub train_samples: usize,
    /// 留出侧样本数。
    pub holdout_samples: usize,
    /// 训练侧失配数。
    pub train_loss: usize,
    /// 留出侧失配数。
    pub holdout_loss: usize,
    /// 训练准确率减留出准确率；正值表示过拟合迹象。
    pub gap: f64,
}

impl OracleAudit {
    /// 转成 JSON。
    #[must_use]
    pub fn to_value(&self) -> Value {
        json!({
            "samples": self.samples,
            "input_dim": self.input_dim,
            "output_dim": self.output_dim,
            "unique_inputs": self.unique_inputs,
            "duplicates": self.duplicates,
            "contradictions": self.contradictions,
            "domain": self.domain,
            "domain_size": self.domain_size,
            "coverage": self.coverage,
            "exhaustive": self.exhaustive,
            "class_counts": self.class_counts,
            "majority_baseline": self.majority_baseline,
            "confidence": {"low": self.confidence_low, "high": self.confidence_high},
            "holdout": self.holdout.as_ref().map(|holdout| json!({
                "train_samples": holdout.train_samples,
                "holdout_samples": holdout.holdout_samples,
                "train_loss": holdout.train_loss,
                "holdout_loss": holdout.holdout_loss,
                "gap": holdout.gap,
            })),
            "verdict": self.verdict,
            "warnings": self.warnings,
            "deduplicated": self.deduplicated,
        })
    }
}

/// 审 oracle：重复/矛盾标注、域覆盖、类别失衡、留出差距、Wilson 区间。
///
/// `evaluation` 可以是同一 oracle 上的既有读数；给 `None` 时只看 oracle 结构，
/// 留出集与判决按“未评估”处理。
pub fn audit(oracle: &Oracle, evaluation: Option<&Evaluation>) -> OracleAudit {
    let samples = oracle.len();
    let input_dim = oracle.inputs()[0].len();
    let output_dim = oracle.outputs()[0].len();
    let classes = if output_dim == 1 { 2 } else { output_dim };

    // 超大 oracle 不做逐输入去重：内存换不来多少信息，直接标 skipped。
    const MAX_DEDUP: usize = 200_000;
    let deduplicated = samples <= MAX_DEDUP;
    let mut unique_inputs = samples;
    let mut duplicates = 0usize;
    let mut contradictions = 0usize;
    if deduplicated {
        let mut seen: HashMap<&[Trit], &[Trit]> = HashMap::with_capacity(samples);
        for (input, output) in oracle.inputs().iter().zip(oracle.outputs()) {
            match seen.get(input.as_slice()) {
                None => {
                    seen.insert(input.as_slice(), output.as_slice());
                }
                Some(previous) => {
                    duplicates += 1;
                    if *previous != output.as_slice() {
                        contradictions += 1;
                    }
                }
            }
        }
        unique_inputs = seen.len();
    }

    let mut class_counts = vec![0usize; classes];
    for output in oracle.outputs() {
        let class = class_of(output);
        if class < classes {
            class_counts[class] += 1;
        }
    }
    let majority_baseline = if samples == 0 {
        0.0
    } else {
        class_counts.iter().copied().max().unwrap_or(0) as f64 / samples as f64
    };

    let (domain, domain_size) = detect_domain(oracle);
    let exhaustive = deduplicated && domain_size.is_some_and(|size| unique_inputs == size);
    let coverage = if deduplicated {
        domain_size.map(|size| {
            if size == 0 {
                0.0
            } else {
                unique_inputs as f64 / size as f64
            }
        })
    } else {
        None
    };

    let accuracy = evaluation.map_or_else(
        || 0.0,
        |eval| {
            if eval.samples() == 0 {
                0.0
            } else {
                1.0 - eval.loss as f64 / eval.samples() as f64
            }
        },
    );
    let (confidence_low, confidence_high) = wilson(accuracy, samples);

    let holdout = evaluation.and_then(|eval| {
        if exhaustive || samples < 8 {
            return None;
        }
        let mut train_samples = 0usize;
        let mut holdout_samples = 0usize;
        let mut train_loss = 0usize;
        let mut holdout_loss = 0usize;
        for index in 0..samples {
            let is_holdout = index % 4 == 3;
            let mismatch = eval.mismatches.binary_search(&index).is_ok();
            if is_holdout {
                holdout_samples += 1;
                holdout_loss += usize::from(mismatch);
            } else {
                train_samples += 1;
                train_loss += usize::from(mismatch);
            }
        }
        let train_accuracy = if train_samples == 0 {
            0.0
        } else {
            1.0 - train_loss as f64 / train_samples as f64
        };
        let holdout_accuracy = if holdout_samples == 0 {
            0.0
        } else {
            1.0 - holdout_loss as f64 / holdout_samples as f64
        };
        Some(Holdout {
            train_samples,
            holdout_samples,
            train_loss,
            holdout_loss,
            gap: train_accuracy - holdout_accuracy,
        })
    });

    let mut warnings = Vec::new();
    if contradictions > 0 {
        warnings.push(format!(
            "验证集有 {contradictions} 条矛盾标注（同一输入给了不同输出）；exact 不可能成立"
        ));
    }
    if samples < 8 {
        warnings.push(format!("只有 {samples} 个样本，统计结论不成立"));
    }
    if duplicates > 0 {
        warnings.push(format!("有 {duplicates} 条重复输入，覆盖率被高估"));
    }
    if majority_baseline >= 0.9 && samples >= 8 {
        warnings.push(format!(
            "多数类基线 {majority_baseline:.3}，准确率可能只反映类别失衡"
        ));
    }
    if let Some(holdout) = &holdout
        && holdout.gap > 0.05
    {
        warnings.push(format!(
            "训练/留出准确率差 {:.3}，存在过拟合迹象（留出 {} 样本）",
            holdout.gap, holdout.holdout_samples
        ));
    }
    if !deduplicated {
        warnings.push(format!("样本数超过 {MAX_DEDUP}，未做重复/矛盾审计"));
    }

    let exact = evaluation.is_some_and(|eval| eval.exact());
    let verdict = if contradictions > 0 {
        "invalid"
    } else if exhaustive {
        if exact { "complete" } else { "exhaustive-fail" }
    } else if samples < 8 {
        "weak"
    } else if exact {
        "sampled-pass"
    } else {
        "sampled-fail"
    };

    OracleAudit {
        samples,
        input_dim,
        output_dim,
        unique_inputs,
        duplicates,
        contradictions,
        domain,
        domain_size,
        coverage,
        exhaustive,
        class_counts,
        majority_baseline,
        confidence_low,
        confidence_high,
        holdout,
        verdict,
        warnings,
        deduplicated,
    }
}

/// 输入域识别：全 `Neg/Pos` 视为布尔域（`2^n`），含 `Zero` 视为三值域（`3^n`）；
/// 变量数超过穷举上限时按显式列表处理。
fn detect_domain(oracle: &Oracle) -> (&'static str, Option<usize>) {
    let n = oracle.inputs()[0].len();
    let boolean_values = oracle
        .inputs()
        .iter()
        .all(|row| row.iter().all(|trit| *trit != Trit::Zero));
    if boolean_values && n <= 20 {
        return ("boolean", Some(1usize << n));
    }
    if !boolean_values && n <= 10 {
        return ("ternary", Some(3usize.pow(n as u32)));
    }
    ("explicit", None)
}

/// 95% Wilson 区间；`n=0` 时返回 (0,0)。
fn wilson(accuracy: f64, n: usize) -> (f64, f64) {
    if n == 0 {
        return (0.0, 0.0);
    }
    let n = n as f64;
    let z = 1.96_f64;
    let p = accuracy.clamp(0.0, 1.0);
    let denominator = 1.0 + z * z / n;
    let center = (p + z * z / (2.0 * n)) / denominator;
    let half = z * (p * (1.0 - p) / n + z * z / (4.0 * n * n)).sqrt() / denominator;
    ((center - half).max(0.0), (center + half).min(1.0))
}

fn fnv(mut hash: u64, bytes: &[u8]) -> u64 {
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x100_0000_01b3);
    }
    hash
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::oracle::Oracle;

    fn xor() -> (Net, Oracle) {
        let net = Net::new(vec![
            crate::Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
            crate::Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
        ])
        .expect("xor");
        (
            net,
            Oracle::boolean(2, |bits| bits[0] != bits[1]).expect("oracle"),
        )
    }

    #[test]
    fn single_pass_matches_legacy_readings() {
        let (net, oracle) = xor();
        let evaluation = evaluate(&net, &oracle).expect("evaluate");
        assert_eq!(evaluation.loss, oracle.loss(&net).expect("loss"));
        assert_eq!(evaluation.exact(), oracle.exact(&net).expect("exact"));
        assert_eq!(evaluation.accuracy, oracle.accuracy(&net).expect("acc"));
        assert_eq!(evaluation.mismatches.len(), evaluation.loss);
        assert_eq!(evaluation.classification.classes, 2);
        assert_eq!(
            evaluation.classification.to_value(),
            crate::wire::classification_value(&net, &oracle).expect("legacy")
        );
        assert_eq!(
            evaluation.mismatches_value(&oracle, 8)["count"],
            json!(evaluation.loss)
        );
    }

    #[test]
    fn audit_flags_contradiction_and_weak_sample() {
        let oracle = Oracle::new(
            vec![vec![Trit::Neg], vec![Trit::Neg]],
            vec![vec![Trit::Pos], vec![Trit::Neg]],
        )
        .expect("oracle");
        let audit = audit(&oracle, None);
        assert_eq!(audit.contradictions, 1);
        assert_eq!(audit.verdict, "invalid");
        assert_eq!(audit.samples, 2);
        assert!(
            audit
                .warnings
                .iter()
                .any(|warning| warning.contains("矛盾"))
        );
    }

    #[test]
    fn audit_detects_exhaustive_boolean_domain() {
        let (_net, oracle) = xor();
        let evaluation = evaluate(&_net, &oracle).expect("evaluate");
        let audit = audit(&oracle, Some(&evaluation));
        assert_eq!(audit.domain, "boolean");
        assert_eq!(audit.domain_size, Some(4));
        assert!(audit.exhaustive);
        assert_eq!(audit.coverage, Some(1.0));
        assert_eq!(audit.verdict, "complete");
        assert!(audit.holdout.is_none());
    }

    #[test]
    fn behavioral_verification_does_not_call_mismatch_ok() {
        let (net, _) = xor();
        let and = Oracle::boolean(2, |bits| bits[0] && bits[1]).expect("and");
        let evaluation = evaluate(&net, &and).expect("evaluate");
        let audit = audit(&and, Some(&evaluation));
        let value = behavioral_verification(&evaluation, &audit, false);
        assert!(!value["ok"].as_bool().expect("ok"));
        assert_eq!(value["oracle"]["exhaustive"], true);
        assert_eq!(value["required_exact"], false);
        assert_eq!(value["checks"][2]["name"], "behavior_exact");
        assert_eq!(value["checks"][2]["ok"], false);
    }

    #[test]
    fn wilson_interval_stays_inside_unit() {
        let (low, high) = wilson(1.0, 4);
        assert!(low > 0.0 && low < 1.0);
        assert!(high <= 1.0);
        let (low, high) = wilson(0.0, 4);
        assert!(low >= 0.0 && high < 1.0);
        assert_eq!(wilson(0.0, 0), (0.0, 0.0));
    }
}
