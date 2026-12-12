use super::*;

fn l(bytes: &[u8]) -> usize {
    instr_len(bytes, 0).expect("应解出")
}

#[test]
fn no_operand_and_common_integer_forms() {
    assert_eq!(l(&[0x90]), 1, "nop");
    assert_eq!(l(&[0xC3]), 1, "ret");
    assert_eq!(l(&[0x48, 0x89, 0xE5]), 3, "mov rbp,rsp（reg,reg 无 disp）");
    assert_eq!(l(&[0x31, 0xC0]), 2, "xor eax,eax");
    assert_eq!(l(&[0x50]), 1, "push rax");
    assert_eq!(l(&[0x5D]), 1, "pop rbp");
    assert_eq!(
        l(&[0x48, 0x83, 0xC4, 0x08]),
        4,
        "add rsp,8（REX+op+modrm+imm8）"
    );
    assert_eq!(
        l(&[0x48, 0x81, 0xEC, 0x00, 0x01, 0x00, 0x00]),
        7,
        "sub rsp,imm32"
    );
    assert_eq!(l(&[0x83, 0xC4, 0x08]), 3, "add eax,imm8");
    assert_eq!(l(&[0xB8, 0x01, 0x00, 0x00, 0x00]), 5, "mov eax,imm32");
    assert_eq!(
        l(&[0x48, 0xC7, 0xC0, 0x01, 0x00, 0x00, 0x00]),
        7,
        "mov rax,imm32（REX.W 不扩 C7 的 imm）"
    );
    assert_eq!(
        l(&[0x48, 0xB8, 0x01, 0, 0, 0, 0, 0, 0, 0, 0]),
        10,
        "movabs rax,imm64"
    );
    assert_eq!(l(&[0x68, 0x01, 0, 0, 0]), 5, "push imm32");
    assert_eq!(l(&[0x6A, 0x10]), 2, "push imm8");
    assert_eq!(l(&[0xB0, 0x10]), 2, "mov al,imm8");
}

#[test]
fn modrm_sib_and_rip_relative() {
    assert_eq!(
        l(&[0x48, 0x8B, 0x05, 1, 2, 3, 4]),
        7,
        "mov rax,[rip+disp32]"
    );
    assert_eq!(l(&[0x48, 0x8D, 0x48, 0x10]), 4, "lea rcx,[rax+disp8]");
    assert_eq!(
        l(&[0x48, 0x8D, 0x80, 1, 2, 3, 4]),
        7,
        "lea rax,[rax+disp32]"
    );
    assert_eq!(
        l(&[0x48, 0x8D, 0x64, 0x24, 0x08]),
        5,
        "lea rsp,[rsp+disp8]（SIB）"
    );
    assert_eq!(
        l(&[0x8B, 0x04, 0x25, 1, 2, 3, 4]),
        7,
        "mov eax,[disp32]（SIB base=101,mod=00）"
    );
    assert_eq!(l(&[0x48, 0x8B, 0x44, 0x24, 0x10]), 5, "mov rax,[rsp+disp8]");
    assert_eq!(l(&[0x8A, 0x00]), 2, "mov al,[rax]");
    assert_eq!(
        l(&[0x66, 0x48, 0x8B, 0x40, 0x10]),
        5,
        "前缀叠加不改 ModRM 长度"
    );
}

#[test]
fn control_flow_lengths() {
    assert_eq!(l(&[0xE8, 0, 0, 0, 0]), 5, "call rel32");
    assert_eq!(l(&[0xE9, 0, 0, 0, 0]), 5, "jmp rel32");
    assert_eq!(l(&[0xEB, 0x10]), 2, "jmp rel8");
    assert_eq!(l(&[0x74, 0x10]), 2, "jcc rel8");
    assert_eq!(l(&[0x0F, 0x84, 0, 0, 0, 0]), 6, "jcc rel32");
    assert_eq!(l(&[0x66, 0xE8, 0, 0]), 4, "call rel16（0x66 前缀缩 rel）");
    assert_eq!(l(&[0xC2, 0x10, 0x00]), 3, "ret imm16");
    assert_eq!(l(&[0xFF, 0x15, 1, 2, 3, 4]), 6, "call [rip+disp32]");
    assert_eq!(l(&[0xFF, 0xE0]), 2, "jmp rax（间接）");
    assert_eq!(l(&[0xFF, 0x14, 0x24]), 3, "call [rsp]（SIB）");
    assert_eq!(l(&[0xE0, 0x10]), 2, "loopne rel8");
    assert_eq!(l(&[0xE3, 0x00]), 2, "jrcxz rel8");
}

#[test]
fn short_jump_and_jcc_decode_rel8_targets() {
    let jmp_fwd = decode(&[0xEB, 0x10], 0x1000, 0x1000).expect("jmp rel8");
    assert_eq!(jmp_fwd.len, 2);
    assert_eq!(jmp_fwd.kind, OpKind::Jump);
    assert_eq!(jmp_fwd.target, Some(0x1012));

    let jcc_back = decode(&[0x75, 0xF8], 0x1010, 0x1010).expect("jne rel8");
    assert_eq!(jcc_back.len, 2);
    assert_eq!(jcc_back.kind, OpKind::JumpCond);
    assert_eq!(jcc_back.target, Some(0x100A));
}

#[test]
fn sse_prefix_and_endbr() {
    assert_eq!(l(&[0xF3, 0x0F, 0x1E, 0xFA]), 4, "endbr64");
    assert_eq!(l(&[0x66, 0x0F, 0x6E, 0xC0]), 4, "movd xmm0,eax");
    assert_eq!(l(&[0xF3, 0x0F, 0x7F, 0x00]), 4, "movdqu [rax],xmm0");
    assert_eq!(
        l(&[0x0F, 0x28, 0x44, 0x24, 0x10]),
        5,
        "movaps xmm0,[rsp+disp8]"
    );
    assert_eq!(
        l(&[0x0F, 0x1F, 0x00]),
        3,
        "nop r/m（无 F3 的 0F1F 是 ModRM 形态）"
    );
    assert_eq!(l(&[0x0F, 0xAF, 0xC1]), 3, "imul eax,ecx");
    assert_eq!(
        l(&[0x0F, 0xB6, 0x44, 0x24, 0x10]),
        5,
        "movzx eax,[rsp+disp8]"
    );
    assert_eq!(l(&[0x0F, 0xBA, 0xE0, 0x10]), 4, "bt r/m,imm8");
}

#[test]
fn fail_closed_on_unsupported_and_invalid() {
    assert_eq!(
        instr_len(&[0xC4, 0xE2, 0x7D, 0x00], 0),
        None,
        "VEX 三字节 → 停走"
    );
    assert_eq!(instr_len(&[0xC5, 0xF8, 0x10], 0), None, "VEX 两字节 → 停走");
    assert_eq!(instr_len(&[0x62, 0xF1], 0), None, "EVEX → 停走");
    assert_eq!(instr_len(&[0x0F, 0x38, 0x00], 0), None, "三字节逃逸 → 停走");
    assert_eq!(instr_len(&[0x0F, 0x3A, 0x00], 0), None, "三字节逃逸 → 停走");
    assert_eq!(instr_len(&[0x60], 0), None, "pusha 在 64 位非法 → 停走");
    assert_eq!(instr_len(&[0xD4, 0x0A], 0), None, "aam 在 64 位非法 → 停走");
    assert_eq!(
        instr_len(&[0xEA, 0, 0, 0, 0, 0, 0], 0),
        None,
        "远跳 64 位非法 → 停走"
    );
    assert_eq!(
        instr_len(&[0x0F, 0xA0], 0),
        None,
        "push fs 在 64 位非法 → 停走"
    );
    assert_eq!(
        instr_len(&[0xA0, 1, 2, 3, 4, 5, 6, 7, 8], 0),
        None,
        "moffs → 停走"
    );
    assert_eq!(instr_len(&[0x48], 0), None, "截断在 opcode → 停走");
    assert_eq!(instr_len(&[0x48, 0x8B], 0), None, "截断在 ModRM → 停走");
    assert_eq!(
        instr_len(&[0x48, 0x8B, 0x80, 1, 2], 0),
        None,
        "截断在 disp32 → 停走"
    );
    assert_eq!(instr_len(&[], 0), None, "空流 → 停走");
}

#[test]
fn f7_group_imm_only_for_reg_0_and_1() {
    assert_eq!(
        l(&[0xF7, 0xC0, 1, 2, 3, 4]),
        6,
        "test rax,imm32（reg=0 带 imm）"
    );
    assert_eq!(l(&[0xF7, 0xE0]), 2, "mul rax（reg=4 无 imm）");
    assert_eq!(l(&[0xF7, 0xE8]), 2, "imul rax（reg=5 无 imm）");
    assert_eq!(l(&[0xF6, 0xC8, 0x7F]), 3, "test r/m8,imm8（reg=1 带 imm8）");
}

#[test]
fn length_capped_at_fifteen() {
    // 14 个段前缀 + modrm disp32 = 20 > 15 → 停走而不是给假长度
    let mut bytes = vec![0x2Eu8; 14];
    bytes.extend([0x8B, 0x05, 1, 2, 3, 4]);
    assert_eq!(instr_len(&bytes, 0), None, "超过 15 字节上限 → 停走");
}

#[test]
fn decode_from_offset_positions() {
    let bytes = [0x50, 0xC3, 0x48, 0x89, 0xE5, 0xC3];
    assert_eq!(instr_len(&bytes, 0), Some(1));
    assert_eq!(instr_len(&bytes, 2), Some(3), "从中间位置解");
    assert_eq!(instr_len(&bytes, 5), Some(1));
}

#[test]
fn addr_taken_only_for_lea_rip_relative() {
    // lea rax,[rip+0x20] @0x1000：len=7，target = 0x1000+7+0x20
    let bytes = [0x48, 0x8D, 0x05, 0x20, 0x00, 0x00, 0x00, 0xC3];
    let d = decode(&bytes, 0x1000, 0x1000).expect("解出");
    assert_eq!(d.len, 7);
    assert_eq!(
        d.addr_taken,
        Some(0x1027),
        "lea [rip+disp] 的落点 = 取址信号"
    );
    // mov rax,[rip+disp]：加载不取址
    let mov = [0x48, 0x8B, 0x05, 0x20, 0x00, 0x00, 0x00, 0xC3];
    let d = decode(&mov, 0x1000, 0x1000).expect("解出");
    assert_eq!(d.addr_taken, None, "mov 是加载不是取址");
    // lea rcx,[rax+disp8]：非 rip 相对
    let nonrel = [0x48, 0x8D, 0x48, 0x10, 0xC3];
    let d = decode(&nonrel, 0x1000, 0x1000).expect("解出");
    assert_eq!(d.addr_taken, None);
    // lea rax,[rax+disp32]：mod=10 非取址形态
    let disp = [0x48, 0x8D, 0x80, 1, 2, 3, 4, 0xC3];
    let d = decode(&disp, 0x1000, 0x1000).expect("解出");
    assert_eq!(d.addr_taken, None);
    // 控制流指令的 addr_taken 恒空
    let call = [0xE8, 0x10, 0x00, 0x00, 0x00, 0xC3];
    let d = decode(&call, 0x1000, 0x1000).expect("解出");
    assert_eq!(d.addr_taken, None);
}
