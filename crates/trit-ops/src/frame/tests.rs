use super::*;
use crate::gf3::add;

/// 确定 xorshift64*。
struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        let mut x = self.0;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        self.0 = x;
        x.wrapping_mul(0x2545_F491_4F6C_DD1D)
    }
}

fn payload(len: usize) -> Vec<u8> {
    let mut rng = Rng(0x00EA_0001);
    (0..len).map(|_| rng.next() as u8).collect()
}

/// 把一行帧的码字 trit 流上打指定错型，再走完整 decode_line 路径。
fn corrupt(line: &str, payload_len: usize, code: FrameCode, errors: &[(usize, u8)]) -> FrameResult {
    let parts: Vec<&str> = line.split_whitespace().collect();
    let hex = parts[3];
    let bytes = hex_decode(hex).expect("测试帧 hex 合法");
    let (k, n) = match code {
        FrameCode::Golay11 => (6usize, 11usize),
        FrameCode::Hamming13 => (10, 14),
        FrameCode::Hamming41 => (36, 41),
    };
    let total = (payload_len * TRITS_PER_BYTE + CHECK_TRITS).div_ceil(k) * n;
    let mut trits = Trytes::from_codes(bytes, total)
        .expect("测试帧可解包")
        .to_trits();
    for &(pos, mag) in errors {
        trits[pos] = add(trits[pos], from_digit(mag));
    }
    let repacked = Trytes::from_trits(&trits);
    decode_line(&format!(
        "{MAGIC} {} {payload_len} {}",
        code.tag(),
        hex_encode(repacked.codes())
    ))
}

#[test]
fn byte_trit_conversions_roundtrip_all_values() {
    for b in 0..=255u8 {
        let trits = bytes_to_trits(&[b]);
        assert_eq!(trits.len(), TRITS_PER_BYTE);
        assert_eq!(trits_to_bytes(&trits), Some(vec![b]), "byte {b}");
    }
    // 越界 trit 组（>255）必须被拒。
    let big = [
        Trit::POS,
        Trit::POS,
        Trit::POS,
        Trit::POS,
        Trit::POS,
        Trit::POS,
    ];
    assert_eq!(trits_to_bytes(&big), None, "728 > 255");
}

#[test]
fn frames_roundtrip_at_various_lengths_and_codes() {
    for code in [
        FrameCode::Golay11,
        FrameCode::Hamming13,
        FrameCode::Hamming41,
    ] {
        for len in [0usize, 1, 2, 3, 5, 7, 13, 40, 100, 333] {
            let p = payload(len);
            let line = encode_line(code, &p);
            assert!(line.starts_with(MAGIC));
            match decode_line(&line) {
                FrameResult::Clean(back) => assert_eq!(back, p, "{code:?} len {len}"),
                other => panic!("{code:?} len {len}: {other:?}"),
            }
        }
    }
}

#[test]
fn golay_frame_every_single_trit_error_is_deterministically_healed() {
    // 单 trit 错 × 全部位 × 两种幅度 = 2·B·n 例：全部 Healed 且 payload 逐字节一致。
    let code = FrameCode::Golay11;
    let len = 13usize;
    let p = payload(len);
    let line = encode_line(code, &p);
    let total_trits = 14 * 11; // S=84 → 14 块 × 11
    let mut healed = 0u64;
    for pos in 0..total_trits {
        for mag in 1..=2u8 {
            match corrupt(&line, len, code, &[(pos, mag)]) {
                FrameResult::Healed { payload, repairs } => {
                    assert_eq!(payload, p);
                    assert_eq!(repairs, 1);
                }
                other => panic!("位置 {pos} 幅度 {mag}: {other:?}"),
            }
            healed += 1;
        }
    }
    assert_eq!(healed, u64::try_from(total_trits * 2).unwrap());
}

#[test]
fn golay_frame_double_errors_certain_outcomes() {
    // 双错：同块 → 确定 Rejected（d=5 语义）；跨块 → 两处单错确定自愈。
    let code = FrameCode::Golay11;
    let len = 13usize;
    let p = payload(len);
    let line = encode_line(code, &p);
    let n = 11usize;
    let mut rejected = 0u64;
    // 同块双错全枚举（块 0 与块 13）。
    for b in [0usize, 13] {
        for i in 0..n {
            for j in (i + 1)..n {
                for (a, d) in [(1u8, 1u8), (1, 2), (2, 1), (2, 2)] {
                    match corrupt(&line, len, code, &[(b * n + i, a), (b * n + j, d)]) {
                        FrameResult::Rejected(FrameReject::DoubleErrorBlock(bb)) => {
                            assert_eq!(bb, b);
                            rejected += 1;
                        }
                        other => panic!("同块双错 ({b},{i},{a})+({j},{d}): {other:?}"),
                    }
                }
            }
        }
    }
    assert_eq!(rejected, 440);
    // 跨块双错抽样：各 1 错，必然双处自愈。
    let mut healed = 0u64;
    for i in 0..n {
        for j in 0..n {
            let (pa, pb) = (i, 13 * n + j);
            match corrupt(&line, len, code, &[(pa, 1), (pb, 2)]) {
                FrameResult::Healed { payload, repairs } => {
                    assert_eq!(payload, p);
                    assert_eq!(repairs, 2);
                    healed += 1;
                }
                other => panic!("跨块双错 ({pa},{pb}): {other:?}"),
            }
        }
    }
    assert_eq!(healed, u64::try_from(n * n).unwrap());
}

#[test]
fn golay_frame_single_block_masquerades_are_deterministically_rejected() {
    // Krylov 秩论证的实测钉死：单块内 ≥3 错的伪装（Corrected1/2 后消息被改）
    // 全部被帧校验确定性拦截——3 错全枚举 18480 + 4 错全枚举 73920，
    // 静默 = 0（与对齐基线一致）。
    let code = FrameCode::Golay11;
    let len = 13usize;
    let p = payload(len);
    let line = encode_line(code, &p);
    let n = 11usize;
    let mut total = 0u64;
    let mut healed_wrong = 0u64;
    let b = 5usize; // 纯负载块（无跨块/校验位混淆）
    for width in [3usize, 4] {
        for combo in combinations(n, width) {
            for mags in 0..(1u32 << width) {
                let errors: Vec<(usize, u8)> = combo
                    .iter()
                    .enumerate()
                    .map(|(k, &pos)| (b * n + pos, if (mags >> k) & 1 == 0 { 1 } else { 2 }))
                    .collect();
                match corrupt(&line, len, code, &errors) {
                    FrameResult::Rejected(_) => {}
                    FrameResult::Healed { payload, .. } | FrameResult::Clean(payload) => {
                        if payload != p {
                            healed_wrong += 1;
                        }
                    }
                }
                total += 1;
            }
        }
    }
    // C(11,3)·8 + C(11,4)·16 = 1320 + 7920 per 块。
    assert_eq!(total, (165 * 8 + 330 * 16) as u64);
    assert_eq!(healed_wrong, 0, "单块伪装必须全部被帧校验拦截");
}

#[test]
fn golay_frame_dual_block_masquerade_residual_is_bounded() {
    // 如实界限：单块伪装被帧校验确定性拦截（上一个测试），只有两块同时
    // 伪装（各 4 错落 1-leader）时 χ 贡献才可能相消——残差 = 3⁻⁶ ≈ 0.13%
    // （对齐基线实测 550/435600）。抽样 45×45 = 2025 对钉住上界。
    let code = FrameCode::Golay11;
    let len = 13usize;
    let p = payload(len);
    let line = encode_line(code, &p);
    let n = 11usize;
    let g = Golay11::new();
    // 取一行帧的码字 trit，枚举块内 4 错型里落 1-leader 的伪装型。
    let masquerades = |block: usize| -> Vec<Vec<(usize, u8)>> {
        let hex = line.split_whitespace().nth(3).expect("帧有 hex");
        let trits = Trytes::from_codes(hex_decode(hex).expect("hex 合法"), 154)
            .expect("可解包")
            .to_trits();
        let base: Vec<Trit> = trits[block * n..(block + 1) * n].to_vec();
        let mut out = Vec::new();
        for combo in combinations(n, 4) {
            for mags in 0..(1u32 << 4) {
                let errors: Vec<(usize, u8)> = combo
                    .iter()
                    .enumerate()
                    .map(|(k, &pos)| (block * n + pos, if (mags >> k) & 1 == 0 { 1 } else { 2 }))
                    .collect();
                let mut bad = base.clone();
                for &(pos, mag) in &errors {
                    bad[pos - block * n] = add(bad[pos - block * n], from_digit(mag));
                }
                if let crate::golay::GolayDecode::Corrected1 { .. } = g.decode(&bad).0 {
                    out.push(errors);
                }
            }
        }
        out
    };
    let m0 = masquerades(0);
    let m2 = masquerades(2);
    assert_eq!(m0.len(), 660, "块 0 的 1-leader 伪装型数（对齐基线）");
    assert_eq!(m2.len(), 660);
    let mut silent = 0u64;
    let mut caught = 0u64;
    for e1 in m0.iter().take(45) {
        for e2 in m2.iter().take(45) {
            let mut errors = e1.clone();
            errors.extend_from_slice(e2);
            match corrupt(&line, len, code, &errors) {
                FrameResult::Healed { payload, .. } => {
                    assert_ne!(payload, p, "两块都伪装还自愈成功 = 静默损坏");
                    silent += 1;
                }
                FrameResult::Rejected(_) => caught += 1,
                FrameResult::Clean(_) => panic!("两块伪装不可能判干净"),
            }
        }
    }
    assert_eq!(silent + caught, 2025);
    let ratio_bp = silent * 10_000 / (silent + caught);
    assert!(
        ratio_bp <= 200,
        "双块伪装静默率 {ratio_bp}bp，应 ≤ 2%（实测 ~0.13%）"
    );
}

#[test]
fn hamming_frames_never_silently_corrupt_on_same_block_doubles() {
    // 扩展 Hamming 帧的同块双错：Suspect 拒 / 误纠后帧校验拦 / 载荷不变的自愈，
    // 三者之外不存在的（静默改载荷 ≤ 2% 上界，实测更低）。
    for (code, n, blocks) in [(FrameCode::Hamming13, 14usize, 9usize)] {
        let len = 13usize;
        let p = payload(len);
        let line = encode_line(code, &p);
        let mut rejected = 0u64;
        let mut healed_equal = 0u64;
        let mut healed_wrong = 0u64;
        for b in 0..blocks {
            for i in 0..n {
                for j in (i + 1)..n {
                    for (a, d) in [(1u8, 1u8), (1, 2), (2, 1), (2, 2)] {
                        match corrupt(&line, len, code, &[(b * n + i, a), (b * n + j, d)]) {
                            FrameResult::Rejected(_) => rejected += 1,
                            FrameResult::Healed { payload, .. } => {
                                if payload == p {
                                    healed_equal += 1
                                } else {
                                    healed_wrong += 1
                                }
                            }
                            FrameResult::Clean(_) => healed_equal += 1,
                        }
                    }
                }
            }
        }
        let total = rejected + healed_equal + healed_wrong;
        assert_eq!(total, u64::try_from(blocks * n * (n - 1) / 2 * 4).unwrap());
        let bp = healed_wrong * 10_000 / total;
        assert!(bp <= 200, "Hamming 帧双错静默率 {bp}bp 应 ≤ 2%");
    }
}

#[test]
fn malformed_lines_are_rejected() {
    let good = encode_line(FrameCode::Golay11, b"hi");
    for bad in [
        "TRE2 G11 2 ab",
        "TRE1 X99 2 ab",
        "TRE1 G11 not-a-len ab",
        "TRE1 G11 2",
        "TRE1 G11 2 abc",
        "",
        "plain json line",
    ] {
        assert!(
            matches!(
                decode_line(bad),
                FrameResult::Rejected(FrameReject::Malformed)
            ),
            "{bad}"
        );
    }
    // 长度与 hex 不匹配（真实长度 2 字节 → Golay 1 块 → 11 trit → 3 字节 → 6 hex）。
    let parts: Vec<&str> = good.split_whitespace().collect();
    let wrong_len = format!("TRE1 G11 999 {}", parts[3]);
    assert!(matches!(
        decode_line(&wrong_len),
        FrameResult::Rejected(FrameReject::Malformed)
    ));
}

/// C(n, w) 组合（小 n 直接枚举，字典序）。
fn combinations(n: usize, w: usize) -> Vec<Vec<usize>> {
    let mut out = Vec::new();
    let mut cur = Vec::new();
    fn rec(start: usize, n: usize, w: usize, cur: &mut Vec<usize>, out: &mut Vec<Vec<usize>>) {
        if cur.len() == w {
            out.push(cur.clone());
            return;
        }
        for v in start..n {
            cur.push(v);
            rec(v + 1, n, w, cur, out);
            cur.pop();
        }
    }
    rec(0, n, w, &mut cur, &mut out);
    out
}
