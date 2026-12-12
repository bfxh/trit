//! ECC 帧封装：把任意字节负载包进 GF(3) 纠错块 + 帧校验。
//!
//! 首个消费方是 `trit-orch` 的 `TraceEventStore`（审计轨迹落盘的可选
//! `--ecc` 语义）：写路径 [`encode_line`]、读路径 [`decode_line`]，行格式
//! `TRE1 <tag> <len> <hex>`（默认关闭时消费方字节零变化）。
//!
//! # 帧结构
//!
//! 负载字节 → 6 trit/字节（little-endian base-3，`3^6 = 729 ≥ 256`）→
//! 追加 6 个帧校验 trit（见下）→ 零 trit 补齐到 k 的倍数 → 按 k 切块
//! 系统编码成 n trit 码字 → tryte 打包（5 trit/字节，复用 [`crate::pack`]）
//! → hex。块码由 [`FrameCode`] 选择：Golay `[11,6,5]`（默认）、扩展
//! Hamming `[14,10,4]` / `[41,36,4]`。
//!
//! # 帧校验（m-序列加权检查）
//!
//! 6 个检查位 `χ_j = Σ_i s(i+j)·d_i (mod 3)`，`s` 是 GF(3) 上本原多项式
//! `f(x) = x^6 + x^5 + 2` 的 m-序列（周期 728）。任意长度 ≥6 的连续窗口上，
//! 6 个泛函的矩阵含 `[s(w+i+j)]_{i,j<6}`——m-序列状态的 Krylov 矩阵，秩 6
//! ⇒ **局限在单块消息窗口内的任何非零损坏必然改变校验**（确定性，非概率）。
//! 只有 ≥2 块同时被"误纠"且 χ 贡献恰好相消才会漏过——残差 3⁻⁶ ≈ 0.13%
//! （固定帧实测 550/435600 ≈ 0.126%，测试钉住上界）。
//!
//! # 消费语义（如实写）
//!
//! - 块内 ≤1 错：Golay/Hamming 都**确定**纠正（d≥3 ⇒ 单错伴随式唯一）；
//! - 块内 2 错：Golay **确定**判双（d=5 ⇒ 双错伴随式不与单错碰撞）→
//!   fail-closed 拒帧；扩展 Hamming 部分当场 Suspect、其余被帧校验拦下；
//! - 块内 ≥3 错：可能伪装成 ≤2 错被"误纠"（完美码/d=4 的固有界限），
//!   但单块损坏被 m-序列校验**确定性**拦截（Krylov 秩论证），只有多块
//!   同时伪装才有 3⁻⁶ 残差——这条界限写进测试注释，不夸大。

use std::fmt;
use std::sync::OnceLock;

use crate::gf3::{ExtendedDecode, ExtendedHamming, digit, from_digit};
use crate::golay::{Golay11, GolayDecode};
use crate::pack::Trytes;
use crate::trit::Trit;

/// 帧行前缀。
const MAGIC: &str = "TRE1";
/// 每负载字节的 trit 数（3^6 = 729 ≥ 256）。
const TRITS_PER_BYTE: usize = 6;
/// 帧校验位数（m-序列移位泛函个数；残差 3⁻⁶）。
const CHECK_TRITS: usize = 6;
/// m-序列周期（GF(3) 上 6 次本原多项式的阶 3⁶−1）。
const SEQ_LEN: usize = 728;

/// GF(3) m-序列：`f(x) = x^6 + x^5 + 2`，`s_t = -(s_{t-1} + 2·s_{t-6})`，
/// 初始状态 `(1,0,0,0,0,0)`。任一相位的 6×6 Hankel 子阵非奇异（Krylov）。
const fn build_seq() -> [u8; SEQ_LEN] {
    let mut s = [0u8; SEQ_LEN];
    s[0] = 1;
    let mut t = 6;
    while t < SEQ_LEN {
        let v = (s[t - 1] + 2 * s[t - 6]) % 3;
        s[t] = (3 - v) % 3;
        t += 1;
    }
    s
}

static SEQ: [u8; SEQ_LEN] = build_seq();

/// 帧用的块码选择。默认 Golay `[11,6,5]`：单错自愈与双错拒绝都是**确定**语义。
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Hash)]
pub enum FrameCode {
    /// 三元 Golay `[11,6,5]`（d=5）：纠 1、拒 2，帧校验兜底 ≥3 错。
    #[default]
    Golay11,
    /// 扩展 Hamming `[14,10,4]`（d=4）：纠 1 + 一致性检查，码率更高、语义弱一档。
    Hamming13,
    /// 扩展 Hamming `[41,36,4]`（d=4）：同上，长块低开销档。
    Hamming41,
}

impl FrameCode {
    /// 码在编解码器静态表里的下标。
    fn index(self) -> usize {
        match self {
            FrameCode::Golay11 => 0,
            FrameCode::Hamming13 => 1,
            FrameCode::Hamming41 => 2,
        }
    }

    /// 帧行里的码 tag（`G11` / `H13` / `H41`）。
    pub fn tag(self) -> &'static str {
        match self {
            FrameCode::Golay11 => "G11",
            FrameCode::Hamming13 => "H13",
            FrameCode::Hamming41 => "H41",
        }
    }

    /// 从帧行 tag 解析码；未知 tag 返回 `None`。
    pub fn from_tag(tag: &str) -> Option<Self> {
        match tag {
            "G11" => Some(FrameCode::Golay11),
            "H13" => Some(FrameCode::Hamming13),
            "H41" => Some(FrameCode::Hamming41),
            _ => None,
        }
    }
}

/// 拒帧原因（机器可读，进 `Error::TraceEcc` 的 reason）。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FrameReject {
    /// 前缀 / tag / 长度 / hex 任一不合法。
    Malformed,
    /// 第 `b` 块判定为确定双错（Golay d=5 语义）——fail-closed。
    DoubleErrorBlock(usize),
    /// 第 `b` 块一致性检查失败（扩展 Hamming Suspect）——fail-closed。
    MultiErrorBlock(usize),
    /// 块译码都"成功"但帧校验不符（≥2 块同时伪装的残差路径）。
    Checksum,
    /// 帧校验侥幸通过但负载 trit 流还原不出字节（同一残差路径的伴随形态）。
    ByteRange,
}

impl fmt::Display for FrameReject {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            FrameReject::Malformed => write!(f, "malformed frame"),
            FrameReject::DoubleErrorBlock(b) => write!(f, "double-error in block {b}"),
            FrameReject::MultiErrorBlock(b) => write!(f, "multi-error suspect in block {b}"),
            FrameReject::Checksum => write!(f, "frame checksum mismatch"),
            FrameReject::ByteRange => write!(f, "payload trits out of byte range"),
        }
    }
}

/// 帧解码结果。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FrameResult {
    /// 干净帧。
    Clean(Vec<u8>),
    /// 自愈帧：payload 与写入时逐字节一致（块级单错被确定纠正）。
    Healed { payload: Vec<u8>, repairs: u32 },
    /// fail-closed 拒帧。
    Rejected(FrameReject),
}

/// 组装好块码的帧编解码器（块码查表只建一次，进程内复用）。
pub struct FrameCodec {
    code: FrameCode,
    k: usize,
    n: usize,
    inner: Inner,
}

enum Inner {
    Golay(Box<Golay11>),
    Hamming(ExtendedHamming),
}

static CODECS: OnceLock<[FrameCodec; 3]> = OnceLock::new();

fn codecs() -> &'static [FrameCodec; 3] {
    CODECS.get_or_init(|| {
        [
            FrameCodec::new(FrameCode::Golay11),
            FrameCodec::new(FrameCode::Hamming13),
            FrameCodec::new(FrameCode::Hamming41),
        ]
    })
}

fn codec_for(code: FrameCode) -> &'static FrameCodec {
    &codecs()[code.index()]
}

/// 把帧编码成一行（写路径）。
pub fn encode_line(code: FrameCode, payload: &[u8]) -> String {
    codec_for(code).encode(payload)
}

/// 解一行帧（读路径）；非 `TRE1` 行由调用方按原格式处理。
pub fn decode_line(line: &str) -> FrameResult {
    let mut parts = line.split_whitespace();
    let parsed = match (
        parts.next(),
        parts.next(),
        parts.next(),
        parts.next(),
        parts.next(),
    ) {
        (Some(MAGIC), Some(tag), Some(len), Some(hex), None) => {
            FrameCode::from_tag(tag).and_then(|code| {
                len.parse::<usize>()
                    .ok()
                    .map(|payload_len| (code, payload_len, hex))
            })
        }
        _ => None,
    };
    match parsed {
        Some((code, payload_len, hex)) => codec_for(code).decode(payload_len, hex),
        None => FrameResult::Rejected(FrameReject::Malformed),
    }
}

/// 帧校验：6 个 m-序列移位加权和（标准位域 mod 3）。
fn checksum(trits: &[Trit]) -> [u8; CHECK_TRITS] {
    let mut out = [0u8; CHECK_TRITS];
    for (i, &t) in trits.iter().enumerate() {
        let d = digit(t) as usize;
        if d == 0 {
            continue;
        }
        for (j, slot) in out.iter_mut().enumerate() {
            *slot = ((*slot as usize + SEQ[(i + j) % SEQ_LEN] as usize * d) % 3) as u8;
        }
    }
    out
}

/// 字节 → trit 流（每字节 6 trit，little-endian base-3）。
fn bytes_to_trits(payload: &[u8]) -> Vec<Trit> {
    let mut out = Vec::with_capacity(payload.len() * TRITS_PER_BYTE);
    for &b in payload {
        let mut v = b as usize;
        for _ in 0..TRITS_PER_BYTE {
            out.push(from_digit((v % 3) as u8));
            v /= 3;
        }
    }
    out
}

/// trit 流 → 字节；某 6 trit 组超过 255 说明负载确被改过（校验残差路径）。
fn trits_to_bytes(trits: &[Trit]) -> Option<Vec<u8>> {
    let mut out = Vec::with_capacity(trits.len() / TRITS_PER_BYTE);
    for chunk in trits.chunks(TRITS_PER_BYTE) {
        let mut v = 0usize;
        for &t in chunk.iter().rev() {
            v = v * 3 + usize::from(digit(t));
        }
        if v > 255 {
            return None;
        }
        out.push(v as u8);
    }
    Some(out)
}

fn hex_encode(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        s.push_str(&format!("{b:02x}"));
    }
    s
}

fn hex_decode(hex: &str) -> Option<Vec<u8>> {
    if !hex.is_ascii() || !hex.len().is_multiple_of(2) {
        return None;
    }
    (0..hex.len() / 2)
        .map(|i| u8::from_str_radix(&hex[2 * i..2 * i + 2], 16).ok())
        .collect()
}

impl FrameCodec {
    /// 构建指定块码的编解码器。
    pub fn new(code: FrameCode) -> Self {
        match code {
            FrameCode::Golay11 => {
                let g = Golay11::new();
                Self {
                    code,
                    k: g.k(),
                    n: g.n(),
                    inner: Inner::Golay(Box::new(g)),
                }
            }
            FrameCode::Hamming13 => Self::hamming(code, 3),
            FrameCode::Hamming41 => Self::hamming(code, 4),
        }
    }

    fn hamming(code: FrameCode, r: u32) -> Self {
        let h = ExtendedHamming::new(crate::gf3::HammingCode::new(r).expect("r=3/4 必然可构造"));
        Self {
            code,
            k: h.k(),
            n: h.n(),
            inner: Inner::Hamming(h),
        }
    }

    fn encode(&self, payload: &[u8]) -> String {
        let mut stream = bytes_to_trits(payload);
        for d in checksum(&stream) {
            stream.push(from_digit(d));
        }
        let blocks = stream.len().div_ceil(self.k);
        stream.resize(blocks * self.k, Trit::ZERO);
        let mut packed = Vec::with_capacity(blocks * self.n);
        let mut buf = vec![Trit::ZERO; self.n];
        for block in stream.chunks(self.k) {
            match &self.inner {
                Inner::Golay(g) => g.encode_into(block, &mut buf),
                Inner::Hamming(h) => h.encode_into(block, &mut buf),
            }
            packed.extend_from_slice(&buf);
        }
        let trytes = Trytes::from_trits(&packed);
        format!(
            "{MAGIC} {} {} {}",
            self.code.tag(),
            payload.len(),
            hex_encode(trytes.codes())
        )
    }

    fn decode(&self, payload_len: usize, hex: &str) -> FrameResult {
        let Some(payload_trits_len) = payload_len.checked_mul(TRITS_PER_BYTE) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let Some(stream_len) = payload_trits_len.checked_add(CHECK_TRITS) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let blocks = stream_len.div_ceil(self.k);
        let Some(total_trits) = blocks.checked_mul(self.n) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let expected_bytes = total_trits.div_ceil(crate::pack::TRITS_PER_BYTE);
        let Some(expected_hex_len) = expected_bytes.checked_mul(2) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        if hex.len() != expected_hex_len {
            return FrameResult::Rejected(FrameReject::Malformed);
        }
        let Some(codes) = hex_decode(hex) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let Some(trytes) = Trytes::from_codes(codes, total_trits) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let word = trytes.to_trits();
        let mut repairs = 0u32;
        let Some(padded_len) = blocks.checked_mul(self.k) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let mut stream = Vec::with_capacity(padded_len);
        let mut fixed = vec![Trit::ZERO; self.n];
        for (b, block) in word.chunks(self.n).enumerate() {
            let rejected = match &self.inner {
                Inner::Golay(g) => match g.decode_into(block, &mut fixed) {
                    GolayDecode::Clean => None,
                    GolayDecode::Corrected1 { .. } => {
                        repairs += 1;
                        None
                    }
                    GolayDecode::Corrected2 { .. } => Some(FrameReject::DoubleErrorBlock(b)),
                },
                Inner::Hamming(h) => match h.decode_into(block, &mut fixed) {
                    ExtendedDecode::Clean => None,
                    ExtendedDecode::Corrected { .. } => {
                        repairs += 1;
                        None
                    }
                    ExtendedDecode::Suspect => Some(FrameReject::MultiErrorBlock(b)),
                },
            };
            if let Some(reason) = rejected {
                return FrameResult::Rejected(reason);
            }
            stream.extend_from_slice(&fixed[..self.k]);
        }
        // 去 padding，拆负载与帧校验。
        let Some(payload_trits) = stream.get(..payload_trits_len) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let Some(check_trits) = stream.get(payload_trits_len..stream_len) else {
            return FrameResult::Rejected(FrameReject::Malformed);
        };
        let recomputed = checksum(payload_trits);
        let checks_match = check_trits
            .iter()
            .enumerate()
            .all(|(i, &t)| digit(t) == recomputed[i]);
        if !checks_match {
            return FrameResult::Rejected(FrameReject::Checksum);
        }
        let Some(payload) = trits_to_bytes(payload_trits) else {
            return FrameResult::Rejected(FrameReject::ByteRange);
        };
        if repairs == 0 {
            FrameResult::Clean(payload)
        } else {
            FrameResult::Healed { payload, repairs }
        }
    }
}

#[cfg(test)]
mod tests;
