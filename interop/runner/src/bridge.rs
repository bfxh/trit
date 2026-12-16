use crate::{check_vector, FILES, SPEC_VERSION};
use serde_json::Value;
use std::{
    collections::{HashMap, HashSet},
    fs,
    path::Path,
};

pub(super) fn check_bridge(
    dir: &Path,
    bridge_path: &Path,
    profiles: Option<&HashSet<String>>,
) -> bool {
    if profiles.is_some_and(HashSet::is_empty) {
        eprintln!("bridge: --profiles is empty");
        return false;
    }
    let text = match fs::read_to_string(bridge_path) {
        Ok(t) => t,
        Err(e) => {
            eprintln!("bridge: cannot read {}: {e}", bridge_path.display());
            return false;
        }
    };
    let mut actual: HashMap<String, Value> = HashMap::new();
    for (line_no, line) in text.lines().enumerate() {
        if line.trim().is_empty() {
            continue;
        }
        let v: Value = match serde_json::from_str(line) {
            Ok(v) => v,
            Err(e) => {
                eprintln!("bridge: line {} invalid JSON: {e}", line_no + 1);
                return false;
            }
        };
        let id = match v.get("id").and_then(Value::as_str) {
            Some(id) => id.to_string(),
            None => {
                eprintln!("bridge: line {} missing id", line_no + 1);
                return false;
            }
        };
        if actual.insert(id.clone(), v).is_some() {
            eprintln!("bridge: duplicate id {id}");
            return false;
        }
    }

    let mut golden_ids = HashSet::new();
    let mut checked_profiles = HashSet::new();
    let (mut total, mut passed, mut failed) = (0usize, 0usize, 0usize);

    for file in FILES {
        // Non-bulk producers (e.g. C) need not load the opt-in profile.
        if file == "bulk.json" && profiles.is_some_and(|want| !want.contains("bulk")) {
            continue;
        }
        let path = dir.join(file);
        let text = match fs::read_to_string(&path) {
            Ok(t) => t,
            Err(e) => {
                eprintln!("bridge: cannot read {}: {e}", path.display());
                failed += 1;
                continue;
            }
        };
        let root: Value = match serde_json::from_str(&text) {
            Ok(v) => v,
            Err(e) => {
                eprintln!("bridge: {file} invalid JSON: {e}");
                failed += 1;
                continue;
            }
        };
        if root.get("spec_version").and_then(Value::as_str) != Some(SPEC_VERSION) {
            eprintln!("bridge: {file} spec_version mismatch");
            failed += 1;
            continue;
        }
        let profile = match root.get("profile").and_then(Value::as_str) {
            Some(p) => p,
            None => {
                eprintln!("bridge: {file} missing profile");
                failed += 1;
                continue;
            }
        };
        if file == "bulk.json" && (profile != "bulk" || root["encoding"] != "bitplane") {
            eprintln!("FAIL bulk file profile/encoding");
            failed += 1;
            continue;
        }
        if let Some(want) = profiles {
            if !want.contains(profile) {
                continue;
            }
            checked_profiles.insert(profile.to_string());
        }
        let vectors = match root.get("vectors").and_then(Value::as_array) {
            Some(v) => v,
            None => {
                eprintln!("bridge: {file} missing vectors");
                failed += 1;
                continue;
            }
        };
        for vector in vectors {
            total += 1;
            let id = vector
                .get("id")
                .and_then(Value::as_str)
                .unwrap_or("<missing-id>");
            if !golden_ids.insert(id.to_string()) {
                eprintln!("FAIL duplicate golden id {id}");
                failed += 1;
                continue;
            }
            let line = match actual.get(id) {
                Some(v) => v,
                None => {
                    failed += 1;
                    eprintln!("FAIL bridge missing {id}");
                    continue;
                }
            };
            // Triangulate: a matching Lean line and golden answer must not hide a
            // disagreement with the actual Rust implementation on the golden input.
            if profile == "bulk" {
                if let Err(e) = check_vector(profile, "bitplane", vector) {
                    eprintln!("FAIL bulk Rust {id}: {e}");
                    failed += 1;
                    continue;
                }
            }
            let well_shaped = line.as_object().is_some_and(|m| m.len() == 2);
            let ok = well_shaped
                && match (vector.get("expected"), vector.get("expect_error")) {
                    (Some(expected), None) => {
                        line.get("expected").is_some_and(|value| value == expected)
                    }
                    (None, Some(expected_error)) => {
                        let want = expected_error.as_str().unwrap_or("");
                        line.get("error").and_then(Value::as_str) == Some(want)
                    }
                    _ => false,
                };
            if ok {
                passed += 1;
            } else {
                failed += 1;
                eprintln!("FAIL bridge {id}: golden={vector} actual={line}");
            }
        }
    }

    if let Some(want) = profiles {
        let mut missing: Vec<&String> = want
            .iter()
            .filter(|p| !checked_profiles.contains(*p))
            .collect();
        missing.sort();
        for profile in missing {
            failed += 1;
            eprintln!("bridge: profile {profile} has no vector file");
        }
    }

    for id in actual.keys() {
        if !golden_ids.contains(id) {
            failed += 1;
            eprintln!("FAIL bridge extra {id}");
        }
    }

    println!(
        "bridge: {passed}/{total} pass, {failed} fail, {} lines",
        actual.len()
    );
    failed == 0
}
