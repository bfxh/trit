//! 生成 `WspVectors.lean` 的 `RepairSearchVectors` 段：用真实 `repair`/
//! `RepairOptions` 设置构造小网络夹具，逐例对拍 Lean `WSPRepairSearch.repairModel`
//! 的控制流（候选顺序 / scope / same_coord / visited / 半径 1、2 / 束搜索 / keep /
//! 预算耗尽）。Oracle loss 与 energy（含 softplus）在 Rust 侧真跑取表，Lean 只做
//! f32 位模式的 `total_cmp` 排序，见 `WSPRepairSearch.lean` 说明。

use trit_wspace::{Edit, Layer, Net, Oracle, Repair, RepairOptions, Trit, repair};

fn trit_name(trit: Trit) -> &'static str {
    match trit.to_i8() {
        -1 => "Ternary.False",
        0 => "Ternary.Unknown",
        _ => "Ternary.True",
    }
}

fn layer_expr(layer: &Layer) -> String {
    let trits = layer.trits().iter().map(|&t| trit_name(t)).collect::<Vec<_>>().join(", ");
    let bias = layer.bias().iter().map(|&t| trit_name(t)).collect::<Vec<_>>().join(", ");
    let scales = (0..layer.rows())
        .map(|r| layer.scale(r).expect("行号在界").to_bits().to_string())
        .collect::<Vec<_>>()
        .join(", ");
    let bias_f = layer.bias_f32().iter().map(|v| v.to_bits().to_string()).collect::<Vec<_>>().join(", ");
    format!(
        "{{ rows := {}, cols := {}, trits := [{}], bias := [{}], scales := [{}], biasF := [{}], resid := {} }}",
        layer.rows(), layer.cols(), trits, bias, scales, bias_f, layer.is_residual()
    )
}

fn net_expr(net: &Net) -> String {
    let layers = net.layers().iter().map(layer_expr).collect::<Vec<_>>().join(", ");
    format!("[{}]", layers)
}

fn edit_expr(edit: &Edit) -> String {
    match edit {
        Edit::SetTrit { layer, row, col, to } => {
            format!(".setTrit {} {} {} {}", layer, row, col, trit_name(*to))
        }
        Edit::SetBias { layer, row, to } => {
            format!(".setBias {} {} {}", layer, row, trit_name(*to))
        }
        Edit::NegateRow { layer, row } => format!(".negateRow {} {}", layer, row),
        Edit::SwapRows { layer, a, b } => format!(".swapRows {} {} {}", layer, a, b),
        other => panic!("repair 搜索向量不支持该编辑变体: {other:?}"),
    }
}

fn edits_expr(edits: &[Edit]) -> String {
    edits.iter().map(edit_expr).collect::<Vec<_>>().join(", ")
}

fn probe_expr(entries: &[ProbeEntry]) -> String {
    let rows = entries
        .iter()
        .map(|e| format!("{{ key := {}, loss := {}, energy := {} }}", e.key, e.loss, e.energy))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{}]", rows)
}

fn opts_expr(opts: &CaseOpts, keep_table: &Option<Vec<ProbeEntry>>) -> String {
    let scope = match &opts.scope {
        None => "none".to_string(),
        Some(edits) => format!("some [{}]", edits_expr(edits)),
    };
    let keep = match keep_table {
        None => "none".to_string(),
        Some(entries) => format!("some {}", probe_expr(entries)),
    };
    format!(
        "{{ maxEdits := {}, beamWidth := {}, exhaustivePairs := {}, exhaustiveStates := {}, scope := {}, rowOps := {}, keepTable := {} }}",
        opts.max_edits, opts.beam_width, opts.exhaustive_pairs, opts.exhaustive_states,
        scope, opts.row_ops, keep
    )
}

fn repair_expr(r: &Repair) -> String {
    format!(
        "{{ patch := [{}], beforeLoss := {}, afterLoss := {}, evaluated := {} }}",
        edits_expr(r.patch.edits()), r.before_loss, r.after_loss, r.evaluated
    )
}

struct ProbeEntry {
    key: u64,
    loss: usize,
    energy: u32,
}

struct CaseOpts {
    max_edits: usize,
    beam_width: usize,
    exhaustive_pairs: usize,
    exhaustive_states: usize,
    scope: Option<Vec<Edit>>,
    row_ops: bool,
}

impl CaseOpts {
    fn default() -> Self {
        Self {
            max_edits: 8,
            beam_width: 64,
            exhaustive_pairs: 20_000,
            exhaustive_states: 200_000,
            scope: None,
            row_ops: false,
        }
    }
}

struct RepairCase {
    name: &'static str,
    net: Net,
    oracle_table: Vec<ProbeEntry>,
    keep_table: Option<Vec<ProbeEntry>>,
    opts: CaseOpts,
    expected: Option<Repair>,
}

fn softplus(value: f32) -> f32 {
    if value > 20.0 {
        value
    } else {
        softplus_exp(value)
    }
}

fn softplus_exp(value: f32) -> f32 {
    libm::log1pf(libm::expf(value))
}

/// 与 `repair/energy.rs::energy` 同式重算（私有函数，向量生成器内复刻）。
fn energy_replica(net: &Net, oracle: &Oracle, keep: Option<&Oracle>) -> f32 {
    let mut total = 0.0_f32;
    for (input, want) in oracle.inputs().iter().zip(oracle.outputs()) {
        let as_f32: Vec<f32> = input.iter().map(|&v| f32::from(v.to_i8())).collect();
        let raw = net.readout(&as_f32).expect("readout 必须成功");
        for (&value, &target) in raw.iter().zip(want) {
            total += match target {
                Trit::Pos => softplus(-value),
                Trit::Neg => softplus(value),
                Trit::Zero => softplus(value.abs()),
            };
        }
    }
    if let Some(keep) = keep {
        total += 10.0 * keep.loss(net).expect("keep.loss 必须成功") as f32;
    }
    total
}

fn ternary(i: i8) -> Trit {
    Trit::from_i8(i).expect("夹具三值合法")
}

fn all_nets(rows: usize, cols: usize) -> Vec<Net> {
    let params = rows * cols + rows;
    let total = 3usize.pow(params as u32);
    let scales = vec![1.0_f32; rows];
    let mut out = Vec::with_capacity(total);
    for code in 0..total {
        let mut c = code;
        let mut trits = Vec::with_capacity(rows * cols);
        for _ in 0..(rows * cols) {
            trits.push(ternary((c % 3) as i8 - 1));
            c /= 3;
        }
        let mut bias = Vec::with_capacity(rows);
        for _ in 0..rows {
            bias.push(ternary((c % 3) as i8 - 1));
            c /= 3;
        }
        let layer = Layer::with_scales(rows, cols, &trits.iter().map(|t| t.to_i8()).collect::<Vec<_>>(), &bias.iter().map(|t| t.to_i8()).collect::<Vec<_>>(), scales.clone())
            .expect("夹具层必须合法");
        out.push(Net::new(vec![layer]).expect("夹具网络必须合法"));
    }
    out
}

fn make_case(
    name: &'static str,
    net: Net,
    oracle: Oracle,
    opts: CaseOpts,
    keep: Option<Oracle>,
) -> RepairCase {
    let layer = &net.layers()[0];
    assert_eq!(net.layers().len(), 1, "夹具只建单层网络: {name}");
    let states = all_nets(layer.rows(), layer.cols());
    let oracle_table: Vec<ProbeEntry> = states
        .iter()
        .map(|n| ProbeEntry {
            key: n.state_hash(),
            loss: oracle.loss(n).expect("oracle.loss 必须成功"),
            energy: energy_replica(n, &oracle, keep.as_ref()).to_bits(),
        })
        .collect();
    for (i, a) in oracle_table.iter().enumerate() {
        for b in &oracle_table[i + 1..] {
            assert_ne!(a.key, b.key, "夹具状态哈希碰撞: {name}");
        }
    }
    let keep_table = keep.as_ref().map(|k| {
        states
            .iter()
            .map(|n| ProbeEntry {
                key: n.state_hash(),
                loss: k.loss(n).expect("keep.loss 必须成功"),
                energy: 0,
            })
            .collect()
    });
    let rust_opts = RepairOptions {
        max_edits: opts.max_edits,
        beam_width: opts.beam_width,
        exhaustive_pairs: opts.exhaustive_pairs,
        exhaustive_states: opts.exhaustive_states as u64,
        scope: opts.scope.clone(),
        row_ops: opts.row_ops,
        keep: keep.clone(),
    };
    let result = repair(&net, &oracle, &rust_opts).expect("repair 必须不返回 Err");
    if let Some(r) = &result {
        let mut check = net.clone();
        r.patch.apply(&mut check).expect("返回补丁必须可应用");
        assert!(oracle.exact(&check).expect("exact 必须成功"), "返回补丁必须精确: {name}");
        if let Some(k) = &keep {
            assert!(k.exact(&check).expect("keep exact 必须成功"), "返回补丁必须满足 keep: {name}");
        }
    }
    RepairCase { name, net, oracle_table, keep_table, opts, expected: result }
}

fn layer1(rows: usize, cols: usize, trits: &[i8], bias: &[i8]) -> Net {
    let layer = Layer::new(rows, cols, trits, bias).expect("夹具层必须合法");
    Net::new(vec![layer]).expect("夹具网络必须合法")
}

fn single_sample(input: &[Trit], output: Trit) -> Oracle {
    Oracle::new(vec![input.to_vec()], vec![vec![output]]).expect("夹具 oracle 必须合法")
}

fn x0_oracle() -> Oracle {
    Oracle::ternary(2, |x| x[0]).expect("x0 oracle 必须合法")
}

fn cases() -> Vec<RepairCase> {
    let mut out = Vec::with_capacity(18);

    // 1. BFS 半径 1：初态 [-1,0]/[0] 到唯一解 [1,0]/[0] 差一条 SetTrit。
    out.push(make_case(
        "bfs_distance1",
        layer1(1, 2, &[-1, 0], &[0]),
        x0_oracle(),
        CaseOpts::default(),
        None,
    ));

    // 2. BFS 半径 2：初态差两条编辑（SetTrit col0 + SetBias）。
    out.push(make_case(
        "bfs_distance2",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 2, ..CaseOpts::default() },
        None,
    ));

    // 3. BFS 预算耗尽：max_edits=1 不够返回 None。
    out.push(make_case(
        "bfs_budget_exhausted",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 1, ..CaseOpts::default() },
        None,
    ));

    // 4. 初态已精确 + keep 通过：空补丁，evaluated=0。
    out.push(make_case(
        "zero_loss_keep_ok",
        layer1(1, 2, &[1, 0], &[0]),
        x0_oracle(),
        CaseOpts::default(),
        Some(x0_oracle()),
    ));

    // 5. 初态已精确但 keep 拒绝：返回 None。
    out.push(make_case(
        "zero_loss_keep_reject",
        layer1(1, 2, &[1, 0], &[0]),
        x0_oracle(),
        CaseOpts::default(),
        Some(single_sample(&[Trit::Pos, Trit::Neg], Trit::Neg)),
    ));

    // 6. max_edits=0 且初态不精确：返回 None。
    out.push(make_case(
        "max_edits_zero",
        layer1(1, 2, &[-1, 0], &[0]),
        x0_oracle(),
        CaseOpts { max_edits: 0, ..CaseOpts::default() },
        None,
    ));

    // 7. 启发式半径 1：单样本 oracle，初态不精确，候选表第一个修复即可命中。
    out.push(make_case(
        "heuristic_radius1",
        layer1(1, 2, &[-1, -1], &[0]),
        single_sample(&[Trit::Pos, Trit::Neg], Trit::Pos),
        CaseOpts { max_edits: 2, exhaustive_states: 0, ..CaseOpts::default() },
        None,
    ));

    // 8. 启发式半径 2：半径 1 全不中，半径 2 命中唯一解。
    out.push(make_case(
        "heuristic_radius2",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 2, exhaustive_states: 0, ..CaseOpts::default() },
        None,
    ));

    // 9. 启发式 max_edits=1 且半径 1 无解：None。
    out.push(make_case(
        "heuristic_radius1_none",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 1, exhaustive_states: 0, ..CaseOpts::default() },
        None,
    ));

    // 10. exhaustive_pairs=0 跳过半径 2，直接进束搜索（深度 2 命中）。
    out.push(make_case(
        "heuristic_skip_pairs_beam_depth2",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 2, exhaustive_states: 0, exhaustive_pairs: 0, ..CaseOpts::default() },
        None,
    ));

    // 11. 束宽 1 + 深度 3：排序截断后逐层展开（测试 rank 与 visited 去重）。
    out.push(make_case(
        "beam_width_one_depth3",
        layer1(1, 2, &[-1, -1], &[-1]),
        x0_oracle(),
        CaseOpts {
            max_edits: 3,
            beam_width: 1,
            exhaustive_pairs: 0,
            exhaustive_states: 0,
            ..CaseOpts::default()
        },
        None,
    ));

    // 12. 束搜索深度 3：宽束保留路径，命中距离 3 的唯一解。
    out.push(make_case(
        "beam_depth3",
        layer1(1, 2, &[-1, -1], &[-1]),
        x0_oracle(),
        CaseOpts {
            max_edits: 3,
            beam_width: 64,
            exhaustive_pairs: 0,
            exhaustive_states: 0,
            ..CaseOpts::default()
        },
        None,
    ));

    // 13. scope 顺序保留：倒序给 SetBias + SetTrit，半径 2 按 scope 顺序命中。
    out.push(make_case(
        "scope_order_radius2",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts {
            max_edits: 2,
            exhaustive_states: 0,
            scope: Some(vec![
                Edit::SetBias { layer: 0, row: 0, to: Trit::Zero },
                Edit::SetTrit { layer: 0, row: 0, col: 0, to: Trit::Pos },
            ]),
            ..CaseOpts::default()
        },
        None,
    ));

    // 14. scope + row_ops：只在 scope 覆盖的行追加 NegateRow/SwapRows，NegateRow 命中。
    out.push(make_case(
        "scope_row_negate",
        layer1(1, 2, &[-1, 0], &[0]),
        x0_oracle(),
        CaseOpts {
            max_edits: 1,
            exhaustive_states: 0,
            row_ops: true,
            scope: Some(vec![Edit::SetTrit { layer: 0, row: 0, col: 0, to: Trit::Zero }]),
            ..CaseOpts::default()
        },
        None,
    ));

    // 15. scope + row_ops + SwapRows：2 行层，交换两行后才精确。
    let swap_oracle = Oracle::new(
        vec![vec![Trit::Neg], vec![Trit::Zero], vec![Trit::Pos]],
        vec![
            vec![Trit::Neg, Trit::Pos],
            vec![Trit::Zero, Trit::Zero],
            vec![Trit::Pos, Trit::Neg],
        ],
    )
    .expect("2 行交换 oracle 必须合法");
    out.push(make_case(
        "scope_row_swap",
        layer1(2, 1, &[-1, 1], &[0, 0]),
        swap_oracle,
        CaseOpts {
            max_edits: 1,
            exhaustive_states: 0,
            row_ops: true,
            scope: Some(vec![Edit::SetTrit { layer: 0, row: 0, col: 0, to: Trit::Zero }]),
            ..CaseOpts::default()
        },
        None,
    ));

    // 16. 状态空间阈值边界：3^3=27，等于 27 走 BFS。
    out.push(make_case(
        "threshold_bfs_27",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 2, exhaustive_states: 27, ..CaseOpts::default() },
        None,
    ));

    // 17. 状态空间阈值边界：27 > 26 走启发式。
    out.push(make_case(
        "threshold_heuristic_26",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 2, exhaustive_states: 26, ..CaseOpts::default() },
        None,
    ));

    // 18. 空 scope：候选为空，半径 1/2 与束搜索均无解、evaluated=0。
    out.push(make_case(
        "empty_scope_none",
        layer1(1, 2, &[-1, 0], &[-1]),
        x0_oracle(),
        CaseOpts { max_edits: 2, exhaustive_states: 0, scope: Some(vec![]), ..CaseOpts::default() },
        None,
    ));

    out
}

pub fn render() -> String {
    let all = cases();
    let mut out = String::from(
        "\nsection RepairSearchVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.NetF32\n\
         open TritFormal.WSP.RepairSearch\n\n\
         structure RepairSearchCase where\n\
           name : String\n\
           net : List LayerF\n\
           oracle : List ProbeEntry\n\
           opts : ROpts\n\
           expected : Option RRepair\n\
           deriving DecidableEq\n\n\
         def RepairSearchCase.agree (c : RepairSearchCase) : Bool :=\n\
           repairModel c.net c.oracle c.opts == c.expected\n\n\
         /-- Rust `repair` 搜索控制流（候选 / scope / 剪枝 / 半径 1、2 / 束搜索 / keep）用例；\n\
         Oracle loss 与 energy 由 Rust 真跑取表，Lean 做 f32 位 `total_cmp` 排序。 -/\n\
         def repairSearchCases : List RepairSearchCase := [\n",
    );
    for (i, c) in all.iter().enumerate() {
        if i > 0 {
            out.push_str(",\n");
        }
        let expected = match &c.expected {
            None => "none".to_string(),
            Some(r) => format!("some {}", repair_expr(r)),
        };
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    net := {},\n    oracle := {},\n    opts := {},\n    expected := {} }}",
            c.name,
            net_expr(&c.net),
            probe_expr(&c.oracle_table),
            opts_expr(&c.opts, &c.keep_table),
            expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 200000 in\n\
         theorem repair_search_agree : repairSearchCases.all RepairSearchCase.agree = true := by decide\n\n\
         end RepairSearchVectors\n",
    );
    out
}