//! CLI：pwaudit —— 离线口令审计（三值判定、可复算台账）。
//!
//! 并行口径：`--jobs N` 按**目标**分片（一个目标只由一个线程处理），不是按候选分片。
//! 这样每个目标的 `tries` 与单线程完全一致，台账可逐字节复算；按候选分片会让
//! `tries` 随调度漂移，直接破坏 J2。

use std::fs::File;
use std::io::{BufRead, BufReader, Write};
use std::process::exit;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex, MutexGuard};
use std::thread;
use std::time::Instant;

/// 取锁只走恢复路径：持锁线程 panic 只表示那一次写入中断，不该把整次审计钉死。
fn lock_or_recover<T>(m: &Mutex<T>) -> MutexGuard<'_, T> {
    m.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

use pwaudit::metrics::Metrics;
mod cli;
mod verdict;

use cli::parse_args;
use pwaudit::rules::{Order, RuleSpec, Rules, ScoreModel, mask_space};
use pwaudit::target::{Algo, sha256};
use verdict::{Outcome, Verdict};

struct Target {
    id: String,
    algo_raw: String,
    hash: String,
}

fn main() {
    let opt = parse_args();
    let targets_path = match &opt.targets {
        Some(p) => p.clone(),
        None => {
            eprintln!("缺少 --targets <路径>");
            exit(2);
        }
    };
    let out_path = match &opt.out {
        Some(p) => p.clone(),
        None => {
            eprintln!("缺少 --out <路径>");
            exit(2);
        }
    };
    let dict_path = match &opt.dict {
        Some(p) => p.clone(),
        None => {
            eprintln!("缺少 --dict <词表路径>");
            exit(2);
        }
    };
    let auth = match &opt.auth {
        Some(a) => a.clone(),
        None => {
            eprintln!("缺少 --i-own-this \"<授权声明>\"：本模块只处理使用者自己的清单");
            exit(2);
        }
    };
    let jobs = opt.jobs.clamp(1, 256);

    let targets_bytes = std::fs::read(&targets_path).unwrap_or_else(|e| {
        eprintln!("读不到清单 {}: {}", targets_path.display(), e);
        exit(2);
    });
    let dict_bytes = std::fs::read(&dict_path).unwrap_or_else(|e| {
        eprintln!("读不到词表 {}: {}", dict_path.display(), e);
        exit(2);
    });

    // J6：清单里出现 URL 形态直接拒绝——本模块没有网络栈。
    if targets_bytes.windows(3).any(|w| w == b"://") {
        eprintln!("清单里出现 URL 形态，拒绝执行（J6：不做在线）");
        exit(3);
    }

    // 规则来源：外部文件优先，否则用预设。
    let (spec, rules_sha, preset_name, rules_bytes) = match &opt.rules {
        Some(p) => {
            let bytes = std::fs::read(p).unwrap_or_else(|e| {
                eprintln!("读不到规则文件 {}: {}", p.display(), e);
                exit(2);
            });
            let text = String::from_utf8(bytes.clone()).unwrap_or_else(|_| {
                eprintln!("规则文件不是 UTF-8：{}", p.display());
                exit(2);
            });
            let spec = RuleSpec::parse(&text).unwrap_or_else(|e| {
                eprintln!("规则文件非法（{}）：{}", p.display(), e);
                exit(2);
            });
            let sha = pwaudit::target::hex(&sha256(&bytes));
            (spec, Some(sha), "custom".to_string(), bytes.len() as u64)
        }
        None => (
            RuleSpec::preset(opt.preset),
            None,
            opt.preset.name().to_string(),
            0u64,
        ),
    };

    // 掩码必须带显式空间上界：算不出来或超界一律拒绝，不悄悄截断。
    if let Some(m) = &opt.mask {
        match mask_space(m) {
            None => {
                eprintln!("掩码非法：{}（只认 ?l / ?u / ?d / ?s 与字面量）", m);
                exit(2);
            }
            Some(space) => {
                if space > opt.mask_max_space {
                    eprintln!(
                        "掩码空间 {} 超过 --mask-max-space {}（想跑就显式提高上限）",
                        space, opt.mask_max_space
                    );
                    exit(2);
                }
            }
        }
    }

    // 内存预算：候选流式生成，峰值不随候选空间增长；这里管的是输入规模 + 线程缓冲。
    if let Some(cap_mb) = opt.max_ram_mb {
        let est = targets_bytes.len() as u64
            + dict_bytes.len() as u64
            + rules_bytes
            + (jobs as u64) * (1 << 20);
        if est > cap_mb.saturating_mul(1 << 20) {
            eprintln!(
                "内存预算不足：预估峰值 {:.1} MiB > --max-ram-mb {} MiB（清单 {:.1} MiB / 词表 {:.1} MiB / 每线程 1 MiB）",
                est as f64 / (1024.0 * 1024.0),
                cap_mb,
                targets_bytes.len() as f64 / (1024.0 * 1024.0),
                dict_bytes.len() as f64 / (1024.0 * 1024.0)
            );
            exit(3);
        }
    }

    let targets_sha = pwaudit::target::hex(&sha256(&targets_bytes));
    let dict_sha = pwaudit::target::hex(&sha256(&dict_bytes));

    if let Some(exp) = &opt.expect_sha
        && exp.trim().to_ascii_lowercase() != targets_sha
    {
        eprintln!("清单 sha256 与 --expect-sha256 不符（J6）");
        exit(3);
    }

    let rules = Arc::new(
        Rules::load(&dict_path, spec, opt.mask.clone(), opt.order).unwrap_or_else(|e| {
            eprintln!("词表解析失败: {}", e);
            exit(2);
        }),
    );

    // 打分排序的模型：权重 + 词频，只影响顺序、不增删候选。
    let (score_model, score_sha, freq_sha) = if opt.order == Order::Score {
        let sp = match &opt.score {
            Some(p) => p.clone(),
            None => {
                eprintln!("--order score 需要 --score <权重文件>");
                exit(2);
            }
        };
        let bytes = std::fs::read(&sp).unwrap_or_else(|e| {
            eprintln!("读不到权重文件 {}: {}", sp.display(), e);
            exit(2);
        });
        let text = String::from_utf8(bytes.clone()).unwrap_or_else(|_| {
            eprintln!("权重文件不是 UTF-8：{}", sp.display());
            exit(2);
        });
        let weights = ScoreModel::parse_weights(&text).unwrap_or_else(|e| {
            eprintln!("权重文件非法（{}）：{}", sp.display(), e);
            exit(2);
        });
        let (freq, freq_sha) = match &opt.freq {
            Some(p) => {
                let b = std::fs::read(p).unwrap_or_else(|e| {
                    eprintln!("读不到词频文件 {}: {}", p.display(), e);
                    exit(2);
                });
                let t = String::from_utf8(b.clone()).unwrap_or_else(|_| {
                    eprintln!("词频文件不是 UTF-8：{}", p.display());
                    exit(2);
                });
                (
                    ScoreModel::parse_freq(&t),
                    Some(pwaudit::target::hex(&sha256(&b))),
                )
            }
            None => (Default::default(), None),
        };
        (
            Some(ScoreModel { weights, freq }),
            Some(pwaudit::target::hex(&sha256(&bytes))),
            freq_sha,
        )
    } else {
        (None, None, None)
    };
    let score_model = Arc::new(score_model);

    // 零依赖 CLI，台账路径由用户显式给出；裸写已在 scripts/output_write_baseline.json 登记放行。
    let mut out = File::create(&out_path).unwrap_or_else(|e| {
        eprintln!("写不了台账 {}: {}", out_path.display(), e);
        exit(2);
    });

    let mask_json = match &opt.mask {
        Some(m) => format!("\"{}\"", json_escape(m)),
        None => "null".to_string(),
    };
    let rules_sha_json = match &rules_sha {
        Some(v) => format!("\"{}\"", v),
        None => "null".to_string(),
    };
    let score_sha_json = match &score_sha {
        Some(v) => format!("\"{}\"", v),
        None => "null".to_string(),
    };
    let freq_sha_json = match &freq_sha {
        Some(v) => format!("\"{}\"", v),
        None => "null".to_string(),
    };
    let ram_json = match opt.max_ram_mb {
        Some(v) => v.to_string(),
        None => "null".to_string(),
    };
    writeln!(
        out,
        "{{\"schema\":\"pwaudit/1\",\"kind\":\"meta\",\"targets_sha256\":\"{}\",\"dict_sha256\":\"{}\",\"rules_sha256\":{},\"auth\":\"{}\",\"preset\":\"{}\",\"order\":\"{}\",\"mask\":{},\"mask_max_space\":{},\"budget_tries\":{},\"budget_time_ms\":{},\"max_ram_mb\":{},\"jobs\":{},\"score_sha256\":{},\"freq_sha256\":{}}}",
        targets_sha,
        dict_sha,
        rules_sha_json,
        json_escape(&auth),
        preset_name,
        opt.order.name(),
        mask_json,
        opt.mask_max_space,
        opt.budget_tries,
        opt.time_limit_ms,
        ram_json,
        jobs,
        score_sha_json,
        freq_sha_json
    )
    .ok();

    // 先按文件顺序解析全部目标；并行阶段只处理，不决定顺序。
    let items: Vec<Result<Target, &'static str>> = {
        let reader = BufReader::new(targets_bytes.as_slice());
        let mut v = Vec::new();
        for line in reader.lines() {
            let line = match line {
                Ok(l) => l,
                Err(_) => continue,
            };
            let t = line.trim();
            if t.is_empty() || t.starts_with('#') {
                continue;
            }
            v.push(parse_target(t));
        }
        v
    };
    let items = Arc::new(items);

    let deadline = if opt.time_limit_ms > 0 {
        Some(Instant::now() + std::time::Duration::from_millis(opt.time_limit_ms))
    } else {
        None
    };
    let next = Arc::new(AtomicUsize::new(0));
    let collected: Arc<Mutex<Vec<(usize, Outcome, u64)>>> =
        Arc::new(Mutex::new(Vec::with_capacity(items.len())));

    let started = Instant::now();
    let mut handles = Vec::with_capacity(jobs);
    for t in 0..jobs {
        let items = Arc::clone(&items);
        let rules = Arc::clone(&rules);
        let next = Arc::clone(&next);
        let collected = Arc::clone(&collected);
        let score_model = Arc::clone(&score_model);
        let budget_tries = opt.budget_tries;
        let handle = thread::Builder::new()
            .name(format!("pwaudit-{t}"))
            .spawn(move || {
                loop {
                    let i = next.fetch_add(1, Ordering::SeqCst);
                    if i >= items.len() {
                        break;
                    }
                    let started_one = Instant::now();
                    let model_ref = score_model.as_ref().as_ref();
                    let outcome = match &items[i] {
                        Err(reason) => Outcome {
                            verdict: Verdict::Unknown,
                            found: None,
                            via: None,
                            tries: 0,
                            budget_hit: None,
                            reason: Some(*reason),
                        },
                        Ok(target) => {
                            audit_target(target, &rules, model_ref, budget_tries, deadline)
                        }
                    };
                    let elapsed_ms = started_one.elapsed().as_millis() as u64;
                    lock_or_recover(&collected).push((i, outcome, elapsed_ms));
                }
            })
            .unwrap_or_else(|e| {
                eprintln!("起不了工作线程 {t}: {e}");
                exit(3);
            });
        handles.push(handle);
    }
    for h in handles {
        h.join().ok();
    }
    let mut rows = {
        let mut g = lock_or_recover(&collected);
        std::mem::take(&mut *g)
    };
    rows.sort_by_key(|(i, _, _)| *i);

    let mut counts = [0u64; 3];
    let mut total_tries = 0u64;
    let mut elapsed_ms_values: Vec<u64> = Vec::with_capacity(rows.len());
    let mut all = Metrics::default();

    for (i, outcome, elapsed_ms) in &rows {
        let parsed = &items[*i];
        elapsed_ms_values.push(*elapsed_ms);
        counts[match outcome.verdict {
            Verdict::Cracked => 0,
            Verdict::NotWithinBudget => 1,
            Verdict::Unknown => 2,
        }] += 1;
        total_tries += outcome.tries;
        all.tries += outcome.tries;
        if let Some(v) = outcome.via {
            all.hits += 1;
            *all.by_rule.entry(v).or_insert(0) += 1;
        }

        let found_json = match &outcome.found {
            Some(p) => format!("\"{}\"", pwaudit::target::hex(&sha256(p.as_bytes()))),
            None => "null".to_string(),
        };
        let len_json = match &outcome.found {
            Some(p) => p.chars().count().to_string(),
            None => "null".to_string(),
        };
        let via_json = match outcome.via {
            Some(v) => format!("\"{}\"", v),
            None => "null".to_string(),
        };
        let reason_json = match outcome.reason {
            Some(r) => format!("\"{}\"", r),
            None => "null".to_string(),
        };

        writeln!(
            out,
            "{{\"schema\":\"pwaudit/1\",\"id\":\"{}\",\"algo\":\"{}\",\"verdict\":\"{}\",\"found_sha256\":{},\"length\":{},\"via\":{},\"tries\":{},\"elapsed_ms\":{},\"budget_hit\":{},\"reason\":{}}}",
            json_escape(parsed.as_ref().map(|t| t.id.as_str()).unwrap_or("(bad-input)")),
            json_escape(parsed.as_ref().map(|t| t.algo_raw.as_str()).unwrap_or("(bad-input)")),
            outcome.verdict.as_str(),
            found_json,
            len_json,
            via_json,
            outcome.tries,
            elapsed_ms,
            match outcome.budget_hit {
                Some(b) => format!("\"{}\"", b),
                None => "null".to_string(),
            },
            reason_json
        )
        .ok();

        println!(
            "{}  {}  tries={}  elapsed={}ms",
            if outcome.verdict == Verdict::Cracked {
                "HIT "
            } else {
                "MISS"
            },
            parsed
                .as_ref()
                .map(|t| t.id.as_str())
                .unwrap_or("(bad-input)"),
            outcome.tries,
            elapsed_ms
        );
    }

    let total_ms = started.elapsed().as_millis() as u64;
    let wall_s = total_ms as f64 / 1000.0;
    let tps = if wall_s > 0.0 {
        total_tries as f64 / wall_s
    } else {
        0.0
    };

    println!();
    println!(
        "汇总：cracked={}  not_within_budget={}  unknown={}",
        counts[0], counts[1], counts[2]
    );
    println!(
        "尝试总数 {}，总耗时 {}ms，吞吐 {:.0} tries/s（{} 线程）",
        total_tries, total_ms, tps, jobs
    );
    println!(
        "单目标耗时 p50={}ms  p90={}ms",
        pwaudit::metrics::percentile(&elapsed_ms_values, 0.5),
        pwaudit::metrics::percentile(&elapsed_ms_values, 0.9)
    );
    if !all.by_rule.is_empty() {
        let top = all.top_rules(6);
        let mut s = String::new();
        for (k, v) in top {
            s.push_str(&format!("{}={} ", k, v));
        }
        println!("命中规则归因：{}", s.trim_end());
    }
    println!("台账：{}", out_path.display());
}

fn parse_target(line: &str) -> Result<Target, &'static str> {
    if line.starts_with('{') {
        let id = json_field(line, "id").unwrap_or_default();
        let algo = json_field(line, "algo").ok_or("missing_algo")?;
        let hash = json_field(line, "hash").ok_or("missing_hash")?;
        Ok(Target {
            id,
            algo_raw: algo,
            hash,
        })
    } else {
        let parts: Vec<&str> = line.split('\t').collect();
        if parts.len() < 3 {
            return Err("tsv_needs_id_algo_hash");
        }
        Ok(Target {
            id: parts[0].to_string(),
            algo_raw: parts[1].to_string(),
            hash: parts[2].to_string(),
        })
    }
}

fn json_field(line: &str, key: &str) -> Option<String> {
    let pat = format!("\"{}\"", key);
    let pos = line.find(&pat)? + pat.len();
    let rest = &line[pos..];
    let colon = rest.find(':')? + 1;
    let rest = &rest[colon..];
    let mut chars = rest.chars().skip_while(|c| c.is_whitespace());
    if chars.next()? != '"' {
        return None;
    }
    let mut out = String::new();
    while let Some(c) = chars.next() {
        match c {
            '"' => return Some(out),
            '\\' => {
                let e = chars.next()?;
                out.push(match e {
                    'n' => '\n',
                    't' => '\t',
                    '"' => '"',
                    '\\' => '\\',
                    other => other,
                });
            }
            _ => out.push(c),
        }
    }
    None
}

fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

fn audit_target(
    target: &Target,
    rules: &Rules,
    model: Option<&ScoreModel>,
    budget_tries: u64,
    deadline: Option<Instant>,
) -> Outcome {
    let algo = match Algo::parse(&target.algo_raw) {
        Some(a) => a,
        None => {
            let reason = if is_slow_kdf(&target.algo_raw) {
                "unsupported_kdf"
            } else {
                "unknown_algo"
            };
            return Outcome {
                verdict: Verdict::Unknown,
                found: None,
                via: None,
                tries: 0,
                budget_hit: None,
                reason: Some(reason),
            };
        }
    };

    let h = target.hash.trim().to_ascii_lowercase();
    if h.len() != algo.hex_len() || !h.chars().all(|c| c.is_ascii_hexdigit()) {
        return Outcome {
            verdict: Verdict::Unknown,
            found: None,
            via: None,
            tries: 0,
            budget_hit: None,
            reason: Some("bad_input"),
        };
    }

    let mut n: u64 = 0;
    let mut found: Option<String> = None;
    let mut via: Option<&'static str> = None;
    let mut budget_hit: Option<&'static str> = None;

    let mut visit = |cand: &str, r: &'static str| -> bool {
        if let Some(dl) = deadline
            && n.is_multiple_of(4096)
            && Instant::now() >= dl
        {
            budget_hit = Some("time");
            return false;
        }
        if n >= budget_tries {
            budget_hit = Some("tries");
            return false;
        }
        n += 1;
        if algo.digest(cand) == h {
            found = Some(cand.to_string());
            via = Some(r);
            return false;
        }
        true
    };
    match model {
        Some(m) => {
            rules.for_each_scored(&mut visit, m);
        }
        None => {
            rules.for_each(&mut visit);
        }
    }

    if let Some(p) = found {
        Outcome {
            verdict: Verdict::Cracked,
            found: Some(p),
            via,
            tries: n,
            budget_hit: None,
            reason: None,
        }
    } else {
        Outcome {
            verdict: Verdict::NotWithinBudget,
            found: None,
            via: None,
            tries: n,
            budget_hit: Some(budget_hit.unwrap_or("space")),
            reason: None,
        }
    }
}

fn is_slow_kdf(s: &str) -> bool {
    let l = s.to_ascii_lowercase();
    l.contains("bcrypt") || l.contains("scrypt") || l.contains("argon") || l.contains("pbkdf")
}
