//! 生成 `lean/TritFormal/WSPNetRepairVectors.lean`：把 `net.rs` 的 f32 读数、
//! `net/state.rs` 的无损状态键与 `repair.rs` 小网络 BFS 的 Rust 实跑结果，
//! 变成 Lean 可 `decide` 的向量（由 `scripts/wsp_lean_align.py` 调用）。

use trit_wspace::{Layer, Net, Oracle, RepairOptions, Trit, repair};

fn trit_lit(t: Trit) -> &'static str {
    match t {
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}

fn trit_list(xs: &[Trit]) -> String {
    let body: Vec<&str> = xs.iter().map(|&t| trit_lit(t)).collect();
    format!("[{}]", body.join(", "))
}

fn scale_lit(value: f32) -> String {
    assert!(value.is_finite() && value > 0.0, "scale 必须为正有限数");
    let rounded = value.round();
    assert!(
        (value - rounded).abs() < 1e-6,
        "夹具 scale 只用整数：{value}"
    );
    format!("{}", rounded as i64)
}

fn layer_lean(l: &Layer) -> String {
    let mut rows = Vec::new();
    for r in 0..l.rows() {
        let slice = &l.trits()[r * l.cols()..(r + 1) * l.cols()];
        rows.push(trit_list(slice));
    }
    let scales: Vec<String> = (0..l.rows())
        .map(|r| scale_lit(l.scale(r).unwrap()))
        .collect();
    format!(
        "{{ rows := {}, cols := {}, w := [{}], b := {}, s := [{}] }}",
        l.rows(),
        l.cols(),
        rows.join(", "),
        trit_list(l.bias()),
        scales.join(", ")
    )
}

fn key_layer_lean(l: &Layer) -> String {
    format!(
        "{{ rows := {}, cols := {}, w := {}, b := {}, resid := {} }}",
        l.rows(),
        l.cols(),
        trit_list(l.trits()),
        trit_list(l.bias()),
        if l.is_residual() { "true" } else { "false" }
    )
}

fn key_net_lean(net: &Net) -> String {
    let layers: Vec<String> = net.layers().iter().map(key_layer_lean).collect();
    format!("{{ layers := [{}] }}", layers.join(", "))
}

fn gcd(mut a: u128, mut b: u128) -> u128 {
    while b != 0 {
        let t = a % b;
        a = b;
        b = t;
    }
    a.max(1)
}

/// 把夹具里的 f32 精确转成既约有理数（夹具值都很小，不会溢出 u128）。
fn f32_rat(x: f32) -> (i64, i64) {
    if x == 0.0 {
        return (0, 1);
    }
    let bits = x.to_bits();
    let sign: i128 = if (bits >> 31) != 0 { -1 } else { 1 };
    let exp = ((bits >> 23) & 0xff) as i32;
    let frac = (bits & 0x7f_ffff) as u128;
    let (mut num, exp2): (u128, i32) = if exp == 0 {
        (frac, -149)
    } else {
        ((1u128 << 23) | frac, exp - 127 - 23)
    };
    let mut den: u128 = 1;
    if exp2 >= 0 {
        num = num
            .checked_shl(exp2 as u32)
            .expect("fixture shift overflow");
    } else {
        den = 1u128
            .checked_shl((-exp2) as u32)
            .expect("fixture shift overflow");
    }
    let g = gcd(num, den);
    num /= g;
    den /= g;
    ((sign * num as i128) as i64, den as i64)
}

fn q_list_lean(xs: &[f32]) -> String {
    let body: Vec<String> = xs
        .iter()
        .map(|&x| {
            let (n, d) = f32_rat(x);
            format!("{{ num := {n}, den := {d} }}")
        })
        .collect();
    format!("[{}]", body.join(", "))
}

fn pair_list_lean(xs: &[f32]) -> String {
    let body: Vec<String> = xs
        .iter()
        .map(|&x| {
            let (n, d) = f32_rat(x);
            format!("({n}, {d})")
        })
        .collect();
    format!("[{}]", body.join(", "))
}

fn readout_case(name: &str, net: &Net, input: &[f32]) -> String {
    let layers: Vec<String> = net.layers().iter().map(layer_lean).collect();
    let expected = match net.readout(input) {
        Ok(out) => format!("some {}", pair_list_lean(&out)),
        Err(_) => "none".to_string(),
    };
    format!(
        "  {{ name := \"{name}\", layers := [{}], input := {}, expected := {expected} }}",
        layers.join(", "),
        q_list_lean(input)
    )
}

fn state_key_case(name: &str, net: &Net) -> String {
    let bytes: Vec<String> = net.state_key().iter().map(|b| b.to_string()).collect();
    format!(
        "  {{ name := \"{name}\", net := {}, expectedBytes := [{}] }}",
        key_net_lean(net),
        bytes.join(", ")
    )
}

fn repair_case(
    name: &str,
    weights: &[Trit],
    bias: &[Trit],
    inputs: &[&[Trit]],
    targets: &[Trit],
) -> String {
    let layer = Layer::new(1, 2, &trits_i8(weights), &trits_i8(bias)).expect("1x2 layer");
    let net = Net::new(vec![layer]).expect("one-layer net");
    let oracle = Oracle::new(
        inputs.iter().map(|x| x.to_vec()).collect(),
        targets.iter().map(|t| vec![*t]).collect(),
    )
    .expect("oracle");
    let found = repair(&net, &oracle, &RepairOptions::default())
        .expect("repair ok")
        .expect("fixture solvable");
    assert_eq!(found.after_loss, 0);
    let depth = found.patch.edits().len();
    let initial: Vec<Trit> = weights.iter().chain(bias.iter()).copied().collect();
    let ins: Vec<String> = inputs.iter().map(|x| trit_list(x)).collect();
    let fuel = depth + 1;
    format!(
        "  {{ name := \"{name}\",\n    inputs := [{}],\n    targets := {},\n    initial := {},\n    expectedDepth := some {depth},\n    fuel := {fuel} }}",
        ins.join(", "),
        trit_list(targets),
        trit_list(&initial)
    )
}

fn trits_i8(xs: &[Trit]) -> Vec<i8> {
    xs.iter().map(|t| t.to_i8()).collect()
}

fn main() {
    let single = Layer::with_scales(
        2,
        3,
        &trits_i8(&[
            Trit::Pos,
            Trit::Neg,
            Trit::Zero,
            Trit::Zero,
            Trit::Pos,
            Trit::Pos,
        ]),
        &trits_i8(&[Trit::Neg, Trit::Zero]),
        vec![2.0, 1.0],
    )
    .expect("single layer");
    let single_net = Net::new(vec![single]).expect("single net");

    let l1 = Layer::with_scales(
        2,
        3,
        &trits_i8(&[
            Trit::Pos,
            Trit::Zero,
            Trit::Neg,
            Trit::Neg,
            Trit::Pos,
            Trit::Zero,
        ]),
        &trits_i8(&[Trit::Zero, Trit::Pos]),
        vec![2.0, 3.0],
    )
    .expect("l1");
    let l2 = Layer::with_scales(
        1,
        2,
        &trits_i8(&[Trit::Pos, Trit::Neg]),
        &trits_i8(&[Trit::Zero]),
        vec![4.0],
    )
    .expect("l2");
    let two_net = Net::new(vec![l1, l2]).expect("two-layer net");

    let readout_cases = [
        readout_case("readout_single", &single_net, &[1.0, -2.0, 0.5]),
        readout_case("readout_two_layers", &two_net, &[1.0, -2.0, 0.5]),
        readout_case("readout_bad_len", &single_net, &[1.0]),
    ];

    let key_base = Layer::new(
        2,
        2,
        &trits_i8(&[Trit::Pos, Trit::Zero, Trit::Neg, Trit::Pos]),
        &trits_i8(&[Trit::Zero, Trit::Neg]),
    )
    .expect("key base");
    let key_scaled = Layer::with_scales(
        2,
        2,
        &trits_i8(&[Trit::Pos, Trit::Zero, Trit::Neg, Trit::Pos]),
        &trits_i8(&[Trit::Zero, Trit::Neg]),
        vec![3.0, 7.0],
    )
    .expect("key scaled");
    let key_net_a = Net::new(vec![key_base]).expect("key net a");
    let key_net_b = Net::new(vec![key_scaled]).expect("key net b");
    let key_resid = Net::new(vec![
        Layer::new(
            2,
            2,
            &trits_i8(&[Trit::Pos, Trit::Zero, Trit::Neg, Trit::Pos]),
            &trits_i8(&[Trit::Zero, Trit::Neg]),
        )
        .expect("resid base")
        .residual(),
    ])
    .expect("key resid net");
    assert_eq!(key_net_a.state_key(), key_net_b.state_key());
    let key_cases = [
        state_key_case("state_key_base", &key_net_a),
        state_key_case("state_key_scale_same", &key_net_b),
        state_key_case("state_key_residual", &key_resid),
    ];

    let repair_cases = [
        repair_case(
            "repair_zero_edits",
            &[Trit::Pos, Trit::Pos],
            &[Trit::Zero],
            &[&[Trit::Pos, Trit::Zero]],
            &[Trit::Pos],
        ),
        repair_case(
            "repair_one_edit",
            &[Trit::Pos, Trit::Zero],
            &[Trit::Zero],
            &[&[Trit::Pos, Trit::Pos]],
            &[Trit::Neg],
        ),
        repair_case(
            "repair_two_edits",
            &[Trit::Pos, Trit::Zero],
            &[Trit::Zero],
            &[&[Trit::Pos, Trit::Zero], &[Trit::Zero, Trit::Pos]],
            &[Trit::Neg, Trit::Neg],
        ),
    ];

    let mut out = String::new();
    out.push_str(
        "/-\n自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`\n\
         来源：`crates/trit-wspace/examples/net_repair_vectors.rs`（真跑 `Net::readout` / `Net::state_key` / `repair`）\n-/\n\
         import TritFormal.WSPNetReadout\n\
         import TritFormal.WSPNetStateKey\n\
         import TritFormal.WSPRepair\n\
         import TritFormal.WSPRepairDedup\n\
         import TritFormal.WSP\n\n\
         namespace WspNetRepairVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.NetReadout\n\
         open TritFormal.WSP.NetStateKey\n\
         open TritFormal.WSP.Repair\n\
         open TritFormal.WSP.RepairDedup\n\
         open TritFormal.WSP.Tx\n\n\
         /-- 读数用例：`Q` 精确有理数交叉相乘，比较 Rust f32 读数的精确有理值。 -/\n\
         structure ReadoutCase where\n  name : String\n  layers : List Layer\n  input : List Q\n  expected : Option (List (Int × Nat))\n\n\
         def ReadoutCase.agree (c : ReadoutCase) : Bool :=\n  match readout c.layers c.input, c.expected with\n  | some actual, some exp =>\n      actual.length == exp.length &&\n      (List.zipWith (fun q (n, d) => q.num * (d : Int) == n * (q.den : Int)) actual exp).all id\n  | none, none => true\n  | _, _ => false\n\n\
         def readoutCases : List ReadoutCase := [\n",
    );
    out.push_str(&readout_cases.join(",\n"));
    out.push_str(
        "\n]\n\n/-- 读数与 Rust 一致：单层 raw、两层 raw→sign→raw_trit、长度不对 none。 -/\n\
         theorem readout_agree : readoutCases.all ReadoutCase.agree = true := by decide\n\n\
         /-- 状态键用例：与 Rust `Net::state_key()` 的字节逐位一致。 -/\n\
         structure StateKeyCase where\n  name : String\n  net : KeyNet\n  expectedBytes : List Nat\n\n\
         def StateKeyCase.agree (c : StateKeyCase) : Bool :=\n  keyNetBytes c.net == c.expectedBytes\n\n\
         def stateKeyCases : List StateKeyCase := [\n",
    );
    out.push_str(&key_cases.join(",\n"));
    out.push_str(
        "\n]\n\n/-- 无损状态键与 Rust 字节布局逐位一致（scale 变化不改变字节键）。 -/\n\
         theorem state_key_agree : stateKeyCases.all StateKeyCase.agree = true := by decide\n\n\
         /-- 小网络修补用例：1 层 1×2 的三值权重 + 偏置共 3 个参数。 -/\n\
         structure RepairCase where\n  name : String\n  inputs : List (List Trit)\n  targets : List Trit\n  initial : State\n  expectedDepth : Option Nat\n  fuel : Nat\n\n\
         def RepairCase.evalFlat (s : State) (x : List Trit) : Trit :=\n  signOf ((s.getD 2 .Unknown).toInt\n    + (s.getD 0 .Unknown).toInt * (x.getD 0 .Unknown).toInt\n    + (s.getD 1 .Unknown).toInt * (x.getD 1 .Unknown).toInt)\n\n\
         def RepairCase.goal (c : RepairCase) : State → Bool :=\n  fun s => (List.zipWith (fun x t => RepairCase.evalFlat s x == t) c.inputs c.targets).all id\n\n\
         def RepairCase.agree (c : RepairCase) : Bool :=\n  search (allCands 3) c.goal c.fuel 0 (layerAt (allCands 3) 0 c.initial) == c.expectedDepth\n\n\
         def repairCases : List RepairCase := [\n",
    );
    out.push_str(&repair_cases.join(",\n"));
    out.push_str(
        "\n]\n\n/-- 小网络 BFS 首次命中深度与 Rust `repair` 的最短补丁长度一致。 -/\n\
         theorem repair_agree : repairCases.all RepairCase.agree = true := by decide\n\n\
         end WspNetRepairVectors\n",
    );
    print!("{out}");
}
