//! 干跑分配方案：balanced = 清单顺序，其余 = 主轨在前。

use serde_json::{Value, json};

use super::{JobSpec, Prefer, Track};

/// 干跑：只给分配方案（不执行）。balanced = 清单顺序，其余 = 主轨在前。
pub(crate) fn dry_run_plan(jobs: &[JobSpec], prefer: Prefer) -> Value {
    let order: Vec<usize> = if prefer == Prefer::Balanced {
        (0..jobs.len()).collect()
    } else {
        let (primary, secondary) = match prefer {
            Prefer::Binary => (Track::Binary, Track::Ternary),
            _ => (Track::Ternary, Track::Binary),
        };
        let mut out: Vec<usize> = (0..jobs.len())
            .filter(|&i| jobs[i].track == primary)
            .collect();
        out.extend((0..jobs.len()).filter(|&i| jobs[i].track == secondary));
        out
    };
    json!({
        "mode": "dry-run",
        "prefer": format!("{prefer:?}").to_lowercase(),
        "plan": order
            .iter()
            .map(|&i| json!({
                "name": jobs[i].name,
                "track": match jobs[i].track { Track::Ternary => "ternary", Track::Binary => "binary" },
                "owner": match jobs[i].track { Track::Ternary => "ternary-track", Track::Binary => "binary-track" },
            }))
            .collect::<Vec<_>>(),
    })
}
