//! trit-log 的格式/过滤/落盘闸门单测。

use super::*;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

fn filters(pairs: &[(&str, Level)]) -> Vec<(String, Level)> {
    let mut out: Vec<(String, Level)> = pairs
        .iter()
        .map(|(target, level)| (normalize_target(target), *level))
        .collect();
    out.sort_by_key(|(target, _)| std::cmp::Reverse(target.len()));
    out
}

#[test]
fn parses_every_level_and_alias() {
    assert_eq!(parse_level("ERROR"), Some(Level::Error));
    assert_eq!(parse_level("warning"), Some(Level::Warn));
    assert_eq!(parse_level("off"), Some(Level::Off));
    assert_eq!(parse_level("nope"), None);
}

#[test]
fn default_is_info() {
    assert_eq!(State::new().default, Level::Info);
}

#[test]
fn filter_spec_parses_bare_and_scoped() {
    let mut state = State::new();
    state.apply_spec("warn, trit-parts=debug, trit_parts::train = trace, broken, =nope");
    assert_eq!(state.default, Level::Warn);
    assert_eq!(
        effective_level(&state.filters, state.default, "trit_parts"),
        Level::Debug
    );
    assert_eq!(
        effective_level(&state.filters, state.default, "trit_parts::train"),
        Level::Trace
    );
    assert_eq!(
        effective_level(&state.filters, state.default, "trit_parts::train::step"),
        Level::Trace
    );
    assert_eq!(
        effective_level(&state.filters, state.default, "trit_core"),
        Level::Warn
    );
}

#[test]
fn longest_prefix_wins() {
    let f = filters(&[
        ("trit_parts", Level::Debug),
        ("trit_parts::train", Level::Trace),
    ]);
    assert_eq!(
        effective_level(&f, Level::Info, "trit_parts::train"),
        Level::Trace
    );
    assert_eq!(
        effective_level(&f, Level::Info, "trit_parts::model"),
        Level::Debug
    );
    assert_eq!(effective_level(&f, Level::Info, "trit_partsx"), Level::Info);
}

#[test]
fn render_text_has_utc_stamp_and_level() {
    let state = State::new();
    assert_eq!(
        state.render(Level::Warn, "trit_parts::train", "坏批", 0),
        "1970-01-01T00:00:00.000Z WARN  trit_parts::train - 坏批"
    );
    assert_eq!(iso8601(1_700_000_000_123), "2023-11-14T22:13:20.123Z");
}

#[test]
fn render_jsonl_escapes() {
    let mut state = State::new();
    state.format = Format::Jsonl;
    let line = state.render(Level::Error, "trit::x", "引号\" 反斜杠\\ 换行\n", 0);
    assert_eq!(
        line,
        "{\"ts\":\"1970-01-01T00:00:00.000Z\",\"level\":\"error\",\"target\":\"trit::x\",\"msg\":\"引号\\\" 反斜杠\\\\ 换行\\n\"}"
    );
    assert!(!line.contains('\n'));
}

#[test]
fn civil_dates_round_trip_known_points() {
    assert_eq!(civil_from_days(0), (1970, 1, 1));
    assert_eq!(civil_from_days(19_782), (2024, 2, 29));
    assert_eq!(civil_from_days(-1), (1969, 12, 31));
}

#[test]
fn off_silences_everything() {
    let mut state = State::new();
    state.default = Level::Off;
    assert!(!state.enabled(Level::Error, "trit::x"));
}

fn scratch(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-log-test-{tag}-{}-{}",
        std::process::id(),
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos()
    ));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn open_sink_rejects_hardlink_target() {
    let dir = scratch("hardlink");
    let victim = dir.join("victim.log");
    let linked = dir.join("sink.log");
    trit_fsguard::save::write(&victim, b"ORIGINAL", "夹具").unwrap();
    std::fs::hard_link(&victim, &linked).unwrap();
    assert!(open_sink(&linked).is_none(), "硬链接日志目标必须拒绝");
    assert_eq!(std::fs::read(&victim).unwrap(), b"ORIGINAL");
    let _ = std::fs::remove_dir_all(dir);
}

#[test]
fn open_sink_appends_to_regular_file() {
    let dir = scratch("regular");
    let path = dir.join("sink.log");
    trit_fsguard::save::write(&path, b"first\n", "夹具").unwrap();
    {
        let mut file = open_sink(&path).expect("普通文件应放行");
        writeln!(file, "second").unwrap();
    }
    assert_eq!(std::fs::read_to_string(&path).unwrap(), "first\nsecond\n");
    let _ = std::fs::remove_dir_all(dir);
}
