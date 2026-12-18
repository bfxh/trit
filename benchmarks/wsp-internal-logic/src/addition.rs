//! #11 隐性推理最小实验：三位数十进制加法。
//!
//! 网络是显式的「逐列串行进位」结构：输入每位数用 9 位 unary 编码
//! （`d >= k` 为 `Pos`，否则 `Neg`），隐藏层显式落出 `c1/c2/c3` 三个进位，
//! 输出是四位数的 unary 编码（千位只有 1 位）。声明域上逐对穷举：
//!
//! - `D_out`：全部 `1000 × 1000 = 1,000,000` 对三位数，要求输出逐位等于 `a + b`；
//! - `D_carry`：每位十进制数字取自 `{0,4,5,9}` 的 `4^6 = 4096` 对输入，
//!   用于穷尽读取进位轨迹、强制进位干预与局部修补。
//!
//! 这里的「隐性」不是「黑箱里碰巧有相关性」：中间层里确实存在一个与显式加法
//! 算法一一对应的进位单元，把它强制成 0/1 后尾部网络输出必须等于强制进位后的
//! 参考结果——这就是 L-D 的承重干预判据。

use trit_wspace::{Edit, Layer, Net, Oracle, Patch, RepairOptions, Trit};

pub const INPUT_DIM: usize = 73;
pub const OUTPUT_DIM: usize = 28;
pub const CONST_UNITS: usize = 19;
pub const MAX_VALUE: u16 = 999;

/// 三个隐藏进位单元在其所在层输出向量里的位置。
#[derive(Clone, Copy, Debug)]
pub struct CarryProbe {
    pub name: &'static str,
    /// 该单元所在的层下标（该层输出向量中的行号）。
    pub layer: usize,
    pub unit: usize,
    /// 强制该进位时，它注入到的十进制列（1=十位，2=百位，3=千位）。
    pub column: usize,
}

pub const CARRIES: [CarryProbe; 3] = [
    CarryProbe {
        name: "c1",
        layer: 0,
        unit: 38,
        column: 1,
    },
    CarryProbe {
        name: "c2",
        layer: 1,
        unit: 74,
        column: 2,
    },
    CarryProbe {
        name: "c3",
        layer: 2,
        unit: 65,
        column: 3,
    },
];

fn digit_trits(d: u16) -> [Trit; 9] {
    let mut out = [Trit::Neg; 9];
    for (i, slot) in out.iter_mut().enumerate() {
        if d >= (i as u16) + 1 {
            *slot = Trit::Pos;
        }
    }
    out
}

/// 输入布局：按列（个/十/百）交替放 `a`、`b` 的各位，再附 19 个常量 `Pos`。
pub fn encode(a: u16, b: u16) -> [Trit; INPUT_DIM] {
    assert!(a <= MAX_VALUE && b <= MAX_VALUE, "输入必须是 0..=999");
    let mut out = [Trit::Pos; INPUT_DIM];
    let mut at = 0usize;
    for col in 0..3usize {
        let pa = 10u16.pow(col as u32);
        let da = (a / pa) % 10;
        let db = (b / pa) % 10;
        out[at..at + 9].copy_from_slice(&digit_trits(da));
        out[at + 9..at + 18].copy_from_slice(&digit_trits(db));
        at += 18;
    }
    out
}

/// 4 个十进制数字（个/十/百/千）→ unary 输出向量。
pub fn encode_sum_digits(digits: [u8; 4]) -> [Trit; OUTPUT_DIM] {
    let mut out = [Trit::Neg; OUTPUT_DIM];
    for col in 0..3usize {
        let bits = digit_trits(u16::from(digits[col]));
        out[col * 9..(col + 1) * 9].copy_from_slice(&bits);
    }
    out[27] = if digits[3] >= 1 { Trit::Pos } else { Trit::Neg };
    out
}

/// 参考加法的四个十进制数字。
pub fn reference_digits(a: u16, b: u16) -> [u8; 4] {
    let sum = u32::from(a) + u32::from(b);
    [
        (sum % 10) as u8,
        ((sum / 10) % 10) as u8,
        ((sum / 100) % 10) as u8,
        (sum / 1000) as u8,
    ]
}

/// 参考答案的 unary 输出。
pub fn expected(a: u16, b: u16) -> [Trit; OUTPUT_DIM] {
    encode_sum_digits(reference_digits(a, b))
}

/// 把输出向量解成 0..=1998 的整数；同时要求 unary 形状合法。
pub fn decode(out: &[Trit]) -> Option<u16> {
    if out.len() != OUTPUT_DIM {
        return None;
    }
    let mut value = 0u16;
    for col in 0..3usize {
        let bits = &out[col * 9..(col + 1) * 9];
        let mut seen_neg = false;
        let mut count = 0u16;
        for &t in bits {
            match t {
                Trit::Pos if !seen_neg => count += 1,
                Trit::Neg => seen_neg = true,
                _ => return None,
            }
        }
        value += count * 10u16.pow(col as u32);
    }
    let thousands = match out[27] {
        Trit::Pos => 1,
        Trit::Neg => 0,
        Trit::Zero => return None,
    };
    Some(value + thousands * 1000)
}

fn set_row(row: &mut [i8], col: usize, value: i8) {
    row[col] = value;
}

fn offset_on_consts(row: &mut [i8], const_start: usize, offset: i32) {
    let n = offset.unsigned_abs() as usize;
    assert!(n <= CONST_UNITS, "常量偏移超过常量银行");
    let sign = if offset >= 0 { 1i8 } else { -1i8 };
    for i in 0..n {
        set_row(row, const_start + i, sign);
    }
}

fn finish(rows: Vec<Vec<i8>>, biases: Vec<i8>, cols: usize) -> Layer {
    let row_count = rows.len();
    assert_eq!(row_count, biases.len());
    let mut trits = Vec::with_capacity(row_count * cols);
    for row in rows {
        assert_eq!(row.len(), cols);
        trits.extend_from_slice(&row);
    }
    Layer::new(row_count, cols, &trits, &biases).expect("三值层合法")
}

/// 构造 5 层加法网络。
///
/// 层宽：`73 → 75 → 75 → 66 → 56 → 28`（输入→输出）。
///
/// 进位状态 `c1/c2/c3` 各自是**独立副本**：阈值比较 `q*_10` 还要用来算当前位的
/// 十进制数字，若与进位共用同一个单元，强制进位时会顺带改掉已算好的低位输出；
/// 因此把「进位状态」与「当前位比较」分开，保证干预只沿进位链向前传播。
pub fn build() -> Net {
    // Layer 1: 常量直通 + q0(19 个阈值) + 进位 c1 + 剩余十/百位输入。
    let mut r1 = vec![vec![0i8; INPUT_DIM]; 75];
    let b1 = vec![0i8; 75];
    for i in 0..CONST_UNITS {
        r1[i][54 + i] = 1;
    }
    for m in 1..=19i32 {
        let row = &mut r1[18 + m as usize]; // m=1 -> 19
        for col in 0..18 {
            row[col] = 1;
        }
        offset_on_consts(row, 54, 19 - 2 * m);
    }
    // c1：q0_10 的独立副本，只供下一列阈值使用。
    for col in 0..18 {
        r1[38][col] = 1;
    }
    offset_on_consts(&mut r1[38], 54, -1);
    for j in 0..36 {
        r1[39 + j][18 + j] = 1;
    }
    let l1 = finish(r1, b1, INPUT_DIM);

    // Layer 2: 常量 + 百位输入 + q0 高位 + g0 + q1 + 进位 c2。
    let mut r2 = vec![vec![0i8; 75]; 75];
    let mut b2 = vec![0i8; 75];
    for i in 0..CONST_UNITS {
        r2[i][i] = 1;
    }
    for j in 0..18 {
        r2[19 + j][57 + j] = 1;
    }
    for j in 0..9 {
        r2[37 + j][29 + j] = 1;
    }
    for k in 0..9 {
        let row = &mut r2[46 + k];
        row[19 + k] = 1;
        row[28] = -1;
        b2[46 + k] = -1;
    }
    for m in 1..=19i32 {
        let row = &mut r2[54 + m as usize]; // m=1 -> 55
        for col in 39..57 {
            row[col] = 1;
        }
        row[38] = 1; // c1
        offset_on_consts(row, 0, 20 - 2 * m);
    }
    // c2：q1_10 的独立副本。
    for col in 39..57 {
        r2[74][col] = 1;
    }
    r2[74][38] = 1;
    let l2 = finish(r2, b2, 75);

    // Layer 3: 常量 + q1 高位 + g1 + q2 + 输出个位 O0 + 进位 c3。
    let mut r3 = vec![vec![0i8; 75]; 66];
    let mut b3 = vec![0i8; 66];
    for i in 0..CONST_UNITS {
        r3[i][i] = 1;
    }
    for j in 0..9 {
        r3[19 + j][65 + j] = 1;
    }
    for k in 0..9 {
        let row = &mut r3[28 + k];
        row[55 + k] = 1;
        row[64] = -1;
        b3[28 + k] = -1;
    }
    for m in 1..=19i32 {
        let row = &mut r3[36 + m as usize]; // m=1 -> 37
        for col in 19..37 {
            row[col] = 1;
        }
        row[74] = 1; // c2
        offset_on_consts(row, 0, 20 - 2 * m);
    }
    for k in 0..9 {
        let row = &mut r3[56 + k];
        row[46 + k] = 1;
        row[37 + k] = 1;
        b3[56 + k] = 1;
    }
    // c3：q2_10 的独立副本。
    for col in 19..37 {
        r3[65][col] = 1;
    }
    r3[65][74] = 1;
    let l3 = finish(r3, b3, 75);

    // Layer 4: 常量 + q2 高位 + g2 + O0 + O1 + c3。
    let mut r4 = vec![vec![0i8; 66]; 56];
    let mut b4 = vec![0i8; 56];
    for i in 0..CONST_UNITS {
        r4[i][i] = 1;
    }
    for j in 0..9 {
        r4[19 + j][47 + j] = 1;
    }
    for k in 0..9 {
        let row = &mut r4[28 + k];
        row[37 + k] = 1;
        row[46] = -1;
        b4[28 + k] = -1;
    }
    for j in 0..9 {
        r4[37 + j][56 + j] = 1;
    }
    for k in 0..9 {
        let row = &mut r4[46 + k];
        row[28 + k] = 1;
        row[19 + k] = 1;
        b4[46 + k] = 1;
    }
    r4[55][65] = 1;
    let l4 = finish(r4, b4, 66);

    // Layer 5: 输出 O0 + O1 + O2 + 千位。
    let mut r5 = vec![vec![0i8; 56]; OUTPUT_DIM];
    let mut b5 = vec![0i8; OUTPUT_DIM];
    for j in 0..9 {
        r5[j][37 + j] = 1;
        r5[9 + j][46 + j] = 1;
    }
    for k in 0..9 {
        let row = &mut r5[18 + k];
        row[28 + k] = 1;
        row[19 + k] = 1;
        b5[18 + k] = 1;
    }
    r5[27][55] = 1;
    let l5 = finish(r5, b5, 56);

    Net::new(vec![l1, l2, l3, l4, l5]).expect("层形状连续")
}

/// 声明域 `D_out` 的穷举对拍结果。
#[derive(Clone, Debug, Default)]
pub struct DomainReport {
    pub checked: usize,
    pub diff: usize,
    pub first_diff: Option<(u16, u16, Option<u16>, [Trit; OUTPUT_DIM])>,
}

/// 在 `D_out`（全部 0..=999 的 1,000,000 对）上逐对穷举输出。
pub fn verify_output_domain(net: &Net) -> DomainReport {
    let mut report = DomainReport::default();
    for a in 0..=MAX_VALUE {
        for b in 0..=MAX_VALUE {
            let input = encode(a, b);
            report.checked += 1;
            let out = net.forward(&input).expect("输入维度一致");
            let got: Option<[Trit; OUTPUT_DIM]> = out.as_slice().try_into().ok();
            let expected_out = expected(a, b);
            if got != Some(expected_out) {
                report.diff += 1;
                if report.first_diff.is_none() {
                    report.first_diff = Some((a, b, decode(&out), expected_out));
                }
            }
        }
    }
    report
}

/// `D_carry`：每位十进制数字取自 `{0,4,5,9}` 的 4096 对输入。
pub fn carry_domain() -> Vec<(u16, u16)> {
    const DIGITS: [u16; 4] = [0, 4, 5, 9];
    let mut nums = Vec::with_capacity(64);
    for a2 in DIGITS {
        for a1 in DIGITS {
            for a0 in DIGITS {
                nums.push(a2 * 100 + a1 * 10 + a0);
            }
        }
    }
    let mut pairs = Vec::with_capacity(nums.len() * nums.len());
    for &a in &nums {
        for &b in &nums {
            pairs.push((a, b));
        }
    }
    pairs
}

/// 读取三个隐藏进位单元（在给定输入上的三值激活）。
pub fn read_carries(net: &Net, input: &[Trit]) -> [Trit; 3] {
    let pre = net.pre_activations(input).expect("输入维度一致");
    let mut out = [Trit::Zero; 3];
    for (i, probe) in CARRIES.iter().enumerate() {
        out[i] = Trit::sign_of(pre[probe.layer][probe.unit]);
    }
    out
}

/// 强制某个进位后的参考四位数数字。
pub fn reference_digits_forced(a: u16, b: u16, column: usize, forced: bool) -> [u8; 4] {
    let mut ad = [0u16; 3];
    let mut bd = [0u16; 3];
    for col in 0..3usize {
        let p = 10u16.pow(col as u32);
        ad[col] = (a / p) % 10;
        bd[col] = (b / p) % 10;
    }
    let mut digits = [0u8; 4];
    let mut carry = 0u16;
    for col in 0..3usize {
        if col == column {
            carry = u16::from(forced);
        }
        let s = ad[col] + bd[col] + carry;
        digits[col] = (s % 10) as u8;
        carry = s / 10;
    }
    if column == 3 {
        carry = u16::from(forced);
    }
    digits[3] = carry as u8;
    digits
}

/// 声明域 `D_carry` 上的隐藏进位读数与强制干预结果。
#[derive(Clone, Debug, Default)]
pub struct CarryReport {
    pub checked: usize,
    pub carry_read_diff: usize,
    pub intervention_diff: usize,
    pub intervention_checked: usize,
}

/// `D_carry` 上穷尽：隐藏进位读数 = 参考进位；强制 c1/c2/c3 后尾部输出 = 参考强制结果。
pub fn verify_carry_domain(net: &Net) -> CarryReport {
    let pairs = carry_domain();
    let mut report = CarryReport {
        checked: pairs.len(),
        ..CarryReport::default()
    };
    let tails: Vec<Net> = CARRIES
        .iter()
        .map(|probe| Net::new(net.layers()[probe.layer + 1..].to_vec()).expect("尾部网络维度连续"))
        .collect();

    for &(a, b) in &pairs {
        let input = encode(a, b);
        let pre = net.pre_activations(&input).expect("同宽度");
        let carries = read_carries(net, &input);
        let mut ad = [0u16; 3];
        let mut bd = [0u16; 3];
        for col in 0..3usize {
            let p = 10u16.pow(col as u32);
            ad[col] = (a / p) % 10;
            bd[col] = (b / p) % 10;
        }
        let mut carry = 0u16;
        let mut expected_carries = [0u16; 3];
        for col in 0..3usize {
            let s = ad[col] + bd[col] + carry;
            carry = s / 10;
            expected_carries[col] = carry;
        }
        for col in 0..3usize {
            let want = if expected_carries[col] == 1 {
                Trit::Pos
            } else {
                Trit::Neg
            };
            if carries[col] != want {
                report.carry_read_diff += 1;
            }
        }

        for (pi, probe) in CARRIES.iter().enumerate() {
            let hidden: Vec<Trit> = pre[probe.layer].iter().map(|v| Trit::sign_of(*v)).collect();
            for forced in [false, true] {
                let mut h = hidden.clone();
                h[probe.unit] = if forced { Trit::Pos } else { Trit::Neg };
                let tail_out = tails[pi].forward(&h).expect("尾部维度一致");
                let expected_digits = reference_digits_forced(a, b, probe.column, forced);
                let expected_out = encode_sum_digits(expected_digits);
                report.intervention_checked += 1;
                if tail_out.as_slice() != expected_out {
                    report.intervention_diff += 1;
                }
            }
        }
    }
    report
}

/// 在 `q1_10` 行（Layer 2 第 64 行）注入故障：
/// 把来自 `c1` 的输入权重从 +1 改成 0——十位进位门忽略个位进位。
pub fn inject_carry_fault(net: &Net) -> Net {
    let mut faulty = net.clone();
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 1,
        row: 64,
        col: 38,
        to: Trit::Zero,
    }]);
    patch.apply(&mut faulty).expect("注入故障");
    faulty
}

/// 针对故障行（Layer 2 第 64 行）做小样本局部 `repair` 修补。
///
/// 验证样本先用 `repair_samples()` 的前 `sample_count` 对（CLI 取 256 对）；
/// 修补作用域限定在故障行的全部权重/偏置（点编辑），不碰其他层。
pub fn repair_carry_fault(faulty: &Net, sample_count: usize) -> Option<(Patch, usize)> {
    let pairs = repair_samples();
    let take = sample_count.min(pairs.len());
    let mut inputs = Vec::with_capacity(take);
    let mut outputs = Vec::with_capacity(take);
    for &(a, b) in &pairs[..take] {
        inputs.push(encode(a, b).to_vec());
        outputs.push(expected(a, b).to_vec());
    }
    let oracle = Oracle::new(inputs, outputs).expect("样本数在 Oracle 上限内");

    // 作用域：Layer 2（index 1）第 64 行的全部 trit 位置的另外两个取值 + 偏置。
    let layer = faulty.layer(1).expect("有 L2");
    let cols = layer.row(0).map_or(0, |r| r.len());
    let mut scope = Vec::new();
    for col in 0..cols {
        let current = layer.trit(64, col).expect("行/列合法");
        for &to in &Trit::ALL {
            if to != current {
                scope.push(Edit::SetTrit {
                    layer: 1,
                    row: 64,
                    col,
                    to,
                });
            }
        }
    }
    let current_bias = layer.bias_trit(64).expect("偏置存在");
    for &to in &Trit::ALL {
        if to != current_bias {
            scope.push(Edit::SetBias {
                layer: 1,
                row: 64,
                to,
            });
        }
    }
    let options = RepairOptions {
        max_edits: 2,
        beam_width: 16,
        exhaustive_pairs: 20_000,
        exhaustive_states: 200_000,
        scope: Some(scope),
        row_ops: false,
        keep: None,
    };
    let repair = trit_wspace::repair(faulty, &oracle, &options).expect("修补不报错")?;
    Some((repair.patch, repair.evaluated))
}

/// 修补样本：`D_carry` 里按步长 5 选出的 16 个三位数两两配对（256 对）。
///
/// 选出的每个十进制列都覆盖 `{0,4,5,9}`，且同时包含个位有进位/无进位、
/// 十位和 9/10/11 等边界；作用域又只允许改故障行，所以修补器不能靠
/// 固定其它位上的常量偏置来“蒙混”这组样本。
pub fn repair_samples() -> Vec<(u16, u16)> {
    let mut nums = Vec::with_capacity(64);
    for a2 in [0u16, 4, 5, 9] {
        for a1 in [0u16, 4, 5, 9] {
            for a0 in [0u16, 4, 5, 9] {
                nums.push(a2 * 100 + a1 * 10 + a0);
            }
        }
    }
    let picked: Vec<u16> = (0..16).map(|i| nums[(i * 5) % nums.len()]).collect();
    let mut out = Vec::with_capacity(picked.len() * picked.len());
    for &a in &picked {
        for &b in &picked {
            out.push((a, b));
        }
    }
    out
}

/// 修补前后 `net` 在 `D_carry` 上的输出差异条数。
pub fn carry_domain_diff(before: &Net, after: &Net) -> usize {
    let pairs = carry_domain();
    let mut diff = 0;
    for (a, b) in pairs {
        let input = encode(a, b);
        let x = before.forward(&input).expect("维度一致");
        let y = after.forward(&input).expect("维度一致");
        if x != y {
            diff += 1;
        }
    }
    diff
}

/// `--addition` 的完整演示读数。
pub fn demo() {
    let net = build();
    let arch = net.arch();
    let params = net.trit_count();
    let report = verify_output_domain(&net);
    println!(
        "addition: domain=D_out(000..999 x 000..999) arch={arch:?} trits={params} checked={} diff={} first_diff={:?}",
        report.checked, report.diff, report.first_diff
    );
    let carry = verify_carry_domain(&net);
    let probes: Vec<String> = CARRIES
        .iter()
        .map(|p| format!("{}@L{}.{}", p.name, p.layer, p.unit))
        .collect();
    println!(
        "carries: probes={} domain=D_carry checked={} read_diff={} intervention_checked={} intervention_diff={}",
        probes.join(","),
        carry.checked,
        carry.carry_read_diff,
        carry.intervention_checked,
        carry.intervention_diff
    );
    let faulty = inject_carry_fault(&net);
    let bad = carry_domain_diff(&net, &faulty);
    match repair_carry_fault(&faulty, 256) {
        Some((patch, evaluated)) => {
            let mut fixed = faulty.clone();
            patch.apply(&mut fixed).expect("应用补丁");
            let diff = carry_domain_diff(&net, &fixed);
            let full_after = verify_output_domain(&fixed);
            let carry_after = verify_carry_domain(&fixed);
            println!(
                "repair: faulty_surface_diff={bad} edits={} evaluated={} restored_D_out_diff={} restored_D_carry_diff={} carry_read_diff={} intervention_diff={} patch={:?}",
                patch.len(),
                evaluated,
                full_after.diff,
                diff,
                carry_after.carry_read_diff,
                carry_after.intervention_diff,
                patch
            );
        }
        None => println!("repair: none (faulty_surface_diff={bad})"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn addition_spot_matches_reference() {
        let net = build();
        let pairs = [
            (0u16, 0u16),
            (0, 999),
            (999, 0),
            (999, 999),
            (500, 500),
            (495, 505),
            (123, 877),
            (456, 789),
        ];
        for (a, b) in pairs {
            let input = encode(a, b);
            let out = net.forward(&input).expect("维度一致");
            assert_eq!(decode(&out), Some(a + b), "{a}+{b}: {out:?}");
            assert_eq!(out.as_slice(), expected(a, b));
        }
    }
    #[test]
    fn addition_domains_cover_expected_shapes() {
        let net = build();
        assert_eq!(net.input_dim(), INPUT_DIM);
        assert_eq!(net.output_dim(), OUTPUT_DIM);
        assert_eq!(carry_domain().len(), 4096);
        assert_eq!(repair_samples().len(), 256);
        let mut seen = [false; 3];
        for (a, b) in carry_domain() {
            let input = encode(a, b);
            let carries = read_carries(&net, &input);
            for (i, c) in carries.iter().enumerate() {
                if *c == Trit::Pos {
                    seen[i] = true;
                }
            }
        }
        assert_eq!(seen, [true, true, true]);
    }
    #[test]
    fn forced_reference_handles_each_carry() {
        assert_eq!(reference_digits_forced(0, 4, 1, true), [4, 1, 0, 0]);
        assert_eq!(reference_digits_forced(495, 505, 1, false), [0, 9, 9, 0]);
        assert_eq!(reference_digits_forced(495, 505, 2, false), [0, 0, 9, 0]);
        assert_eq!(reference_digits_forced(495, 505, 2, true), [0, 0, 0, 1]);
        assert_eq!(reference_digits_forced(495, 505, 3, false), [0, 0, 0, 0]);
        assert_eq!(reference_digits_forced(999, 999, 3, false), [8, 9, 9, 0]);
    }
}
