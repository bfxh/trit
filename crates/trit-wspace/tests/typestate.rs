//! WSP 类型状态回归：CheckedPatch / BoundJournal / VerifiedAuditLog / ValidatedShardCursor。
use trit_wspace::shard::Checkpoint;
use trit_wspace::{
    AuditLog, Edit, Error, Layer, Net, Oracle, Patch, ShardCursor, ShardReplay, Trit, checksum,
};

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
        Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
    ])
    .expect("xor net")
}

fn set_patch(to: Trit) -> Patch {
    Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to,
    }])
}

fn xor_oracle() -> Oracle {
    Oracle::boolean(2, |bits| bits[0] != bits[1]).expect("oracle")
}

#[rustfmt::skip]
fn sample_log() -> (AuditLog, Net) {
    let start = xor_net();
    let mut broken = start.clone();
    set_patch(Trit::Zero).apply(&mut broken).expect("break");
    let mut fixed = broken.clone();
    set_patch(Trit::Neg).apply(&mut fixed).expect("fix");
    let o = &xor_oracle();
    let mut log = AuditLog::new();
    record(&mut log, "break", &start, &broken, set_patch(Trit::Zero), true, o);
    record(&mut log, "fix", &broken, &fixed, set_patch(Trit::Neg), true, o);
    record(&mut log, "noop", &fixed, &fixed, set_patch(Trit::Neg), false, o);
    (log, fixed)
}

fn record(log: &mut AuditLog, name: &str, a: &Net, b: &Net, p: Patch, applied: bool, o: &Oracle) {
    log.record_with_oracle(name, a, b, p, applied, false, Some(o))
        .expect(name);
}

#[test]
fn checked_patch_reuses_validation_and_rejects_other_arch() {
    let patch = set_patch(Trit::Zero);
    let start = xor_net();
    let checked = patch.checked(&start).expect("checked");
    assert_eq!(checked.arch(), start.arch());

    let mut a = start.clone();
    let mut b = start.clone();
    let journal_a = checked.apply(&mut a).expect("apply a");
    let journal_b = checked.apply(&mut b).expect("apply b");
    assert_eq!(checksum(&a), checksum(&b));
    assert_eq!(journal_a.after(), journal_b.after());

    let mut manual = start.clone();
    patch.apply(&mut manual).expect("manual");
    assert_eq!(a, manual);

    let other = Net::zeros(&[1, 1]).expect("other arch");
    let mut other_mut = other.clone();
    assert!(matches!(
        checked.apply(&mut other_mut),
        Err(Error::ArchMismatch)
    ));
    let other_checked = patch.checked(&other).expect("该编辑对 1x1 形状也合法");
    assert_eq!(other_checked.arch(), other.arch());
    let mut start_mut = start.clone();
    assert!(matches!(
        other_checked.apply(&mut start_mut),
        Err(Error::ArchMismatch)
    ));
    assert_eq!(other_mut, other, "架构不匹配必须无副作用");
}

#[test]
fn bound_journal_undo_skips_revalidation_but_stays_correct() {
    let patch = set_patch(Trit::Zero);
    let start = xor_net();
    let mut net = start.clone();
    let bound = patch.apply_bound(&mut net).expect("apply bound");
    let after = checksum(bound.net());
    assert_ne!(after, checksum(&start));
    bound.undo();
    assert_eq!(net, start, "绑定借用保证期间无篡改，undo 应精确恢复");

    let mut committed = start.clone();
    let bound = set_patch(Trit::Neg)
        .apply_bound(&mut committed)
        .expect("apply bound");
    let _net = bound.into_net();
    assert_ne!(checksum(&committed), after, "提交后保留修改");

    let mut j = start.clone();
    let journal = patch.apply(&mut j).expect("apply");
    let mut tampered = j.clone();
    let _ = set_patch(Trit::Neg).apply(&mut tampered).expect("tamper");
    assert!(journal.bind(&mut tampered).is_err());
    j = start.clone();
    let journal = patch.apply(&mut j).expect("apply again");
    journal.bind(&mut j).expect("bind").undo();
    assert_eq!(j, start);
}

#[test]
fn verified_audit_log_replays_without_rechecking_chain() {
    let (log, fixed) = sample_log();
    let view = log.verify().expect("verify chain");
    assert_eq!(view.entries().len(), 3);
    let (report, net) = view.replay_net(&xor_net()).expect("replay");
    assert_eq!(report.entries, 3);
    assert_eq!(report.final_checksum, checksum(&fixed));
    assert_eq!(net, fixed);
    assert_eq!(view.replay(&xor_net()).expect("replay twice"), report);
    assert_eq!(
        log.replay_net(&xor_net()).expect("direct"),
        (report.clone(), fixed.clone())
    );

    let mut lines: Vec<String> = log.to_jsonl().lines().map(str::to_string).collect();
    let mut first: serde_json::Value = serde_json::from_str(&lines[0]).expect("first");
    let chain = u64::from_str_radix(first["chain"].as_str().expect("chain hex"), 16).expect("hex");
    first["chain"] = serde_json::json!(format!("{:016x}", chain ^ 1));
    lines[0] = first.to_string();
    let broken = AuditLog::from_jsonl(&(lines.join("\n") + "\n")).expect("parse tampered");
    assert!(broken.verify().is_err());
    assert!(broken.replay_net(&xor_net()).is_err());
}

#[test]
fn validated_shard_cursor_and_try_resume_are_equivalent_to_streaming() {
    let (log, fixed) = sample_log();
    let texts = log.clone().into_shards(1).expect("split").to_texts();
    assert_eq!(texts.len(), 3);

    let mut cursor = ShardCursor::new().validate().expect("genesis valid");
    cursor.push(&texts[0]).expect("shard 0");
    assert_eq!((cursor.shard_count(), cursor.entries()), (1, 1));
    let ckpt = Checkpoint {
        shard: 1,
        entries: 1,
        head: cursor.head(),
        net: xor_net(),
        applied: 0,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    };
    assert!(ShardReplay::try_resume(&ckpt).is_err());
    assert!(ShardReplay::resume(&ckpt).is_err());

    let mut full = ShardReplay::new(&xor_net());
    full.push(&texts[0]).expect("shard 0");
    let checkpoint = full.checkpoint();
    let mut resumed = ShardReplay::resume(&checkpoint).expect("resume");
    for text in &texts[1..] {
        resumed.push(text).expect("resumed shard");
    }
    let (report, net) = resumed.finish();
    assert_eq!(report.entries, 3);
    assert_eq!(report.final_checksum, checksum(&fixed));
    assert_eq!(net, fixed);

    let mut validated = ShardCursor::new().validate().expect("valid");
    validated.push(&texts[0]).expect("shard 0");
    let head = validated.head();
    assert!(validated.push(&texts[0]).is_err(), "乱序应拒绝");
    assert_eq!(
        (
            validated.shard_count(),
            validated.entries(),
            validated.head()
        ),
        (1, 1, head)
    );
}
