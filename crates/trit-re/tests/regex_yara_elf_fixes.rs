//! 回归测试：regex nocase / 类内否定转义 / for-all Kleene 吸收 / ELF 恶意节偏移。

use trit_core::value::Ternary;
use trit_re::elf;
use trit_re::sigscan::SigScan;
use trit_re::yaraparse::{RuleOutcome, parse_rules};

fn eval_single(rule_src: &str, data: &[u8]) -> Ternary {
    let parsed = parse_rules(rule_src).expect("规则合法");
    let RuleOutcome::Parsed(rule) = parsed.rules.into_iter().next().expect("应有一条规则")
    else {
        panic!("规则不应判 Unsupported");
    };
    SigScan::new(&[rule]).scan(data, false).rules[0].value
}

#[test]
fn regex_nocase_matches_uppercase_literals_and_classes() {
    let lit = r#"rule r { strings: $a = /ABC/ nocase condition: $a }"#;
    assert_eq!(eval_single(lit, b"ABC"), Ternary::True);
    assert_eq!(eval_single(lit, b"abc"), Ternary::True);
    assert_eq!(eval_single(lit, b"aBc"), Ternary::True);
    assert_eq!(eval_single(lit, b"abd"), Ternary::False);
    let cls = r#"rule r { strings: $a = /[A-Z]+/ nocase condition: $a }"#;
    assert_eq!(eval_single(cls, b"hello"), Ternary::True);
    assert_eq!(eval_single(cls, b"12345"), Ternary::False);
    let neg = r#"rule r { strings: $a = /^[^A]$/ nocase condition: $a }"#;
    assert_eq!(eval_single(neg, b"a"), Ternary::False);
    assert_eq!(eval_single(neg, b"A"), Ternary::False);
    assert_eq!(eval_single(neg, b"b"), Ternary::True);
}

#[test]
fn regex_negated_escape_classes_inside_brackets_work() {
    let non_digit = r#"rule r { strings: $a = /^[\D]$/ condition: $a }"#;
    assert_eq!(eval_single(non_digit, b"a"), Ternary::True);
    assert_eq!(eval_single(non_digit, b"5"), Ternary::False);

    let non_word = r#"rule r { strings: $a = /^[\W]$/ condition: $a }"#;
    assert_eq!(eval_single(non_word, b"-"), Ternary::True);
    assert_eq!(eval_single(non_word, b"z"), Ternary::False);

    let non_space = r#"rule r { strings: $a = /^[\S]$/ condition: $a }"#;
    assert_eq!(eval_single(non_space, b"x"), Ternary::True);
    assert_eq!(eval_single(non_space, b" "), Ternary::False);
}

#[test]
fn for_all_kleene_false_absorbs_unknown() {
    let rule = r#"
        rule r {
            strings:
                $a = "miss"
                $b = "hit"
            condition:
                for all of them : ($ and @ > entrypoint)
        }
    "#;
    assert_eq!(eval_single(rule, b"hit"), Ternary::False);
}

#[test]
fn malformed_elf_huge_section_offset_does_not_panic() {
    // 构造 64 位 ELF 头 + 1 个 SHT_NOTE 节（sh_offset = u64::MAX - 8, sh_size = 16）
    let mut buf = vec![0u8; 64 + 64];
    buf[0..4].copy_from_slice(b"\x7fELF");
    buf[4] = 2; // ELFCLASS64
    buf[5] = 1; // ELFDATA2LSB
    buf[6] = 1; // EV_CURRENT
    buf[16..18].copy_from_slice(&2u16.to_le_bytes()); // ET_EXEC
    buf[18..20].copy_from_slice(&62u16.to_le_bytes()); // EM_X86_64
    buf[40..48].copy_from_slice(&64u64.to_le_bytes()); // e_shoff = 64
    buf[58..60].copy_from_slice(&64u16.to_le_bytes()); // e_shentsize = 64
    buf[60..62].copy_from_slice(&1u16.to_le_bytes()); // e_shnum = 1

    // section header 0 at offset 64: sh_type = SHT_NOTE (7)
    buf[64 + 4..64 + 8].copy_from_slice(&7u32.to_le_bytes());
    buf[64 + 24..64 + 32].copy_from_slice(&(u64::MAX - 8).to_le_bytes()); // sh_offset
    buf[64 + 32..64 + 40].copy_from_slice(&16u64.to_le_bytes()); // sh_size

    let info = elf::parse(&buf).expect("可解析 ELF 头且不 panic");
    assert!(info.build_id.is_none());
}
