#!/usr/bin/env python3
"""WSP 补丁/差分/编辑 DSL 的 choice-free 防回归门。
口径：`WSPPatchTx.lean`、`WSPDiff.lean`、`WSPPatchDsl.lean` 的每条 `theorem`/`lemma` 经
`#print axioms` 实测只依赖 `propext` / `Quot.sound`（或无公理），不得出现 `Classical.choice`；
端到端 `BulkRefines.lean` 因 `BitVec.getLsbD` 允许继承 `Classical.choice`，仍禁止
`Lean.ofReduceBool` 与自定义公理；`SimplifyRefines` / `IrEvalRefines` / `PackRowRefines` /
`MaskLutRefines` / `Rail*Refines` / `TrytesRefines` / `BulkApiRefines` / `EvalEntryRefines` /
`PipelineRefines` / `SkeletonRefines` / `ShapeRefines` / `PoolRefines` /
`EncoderRefines` / `SymbolicRefines` / `FrameRefines` / `PoolInternalsRefines` / `BlockCodesRefines` 同样只继承 `Classical.choice`
（因 `IrCert.evalOp`、`Classical.choose`、列表/整数库引理或 if/decide 分支）；`QuantRefines`
与 WSP 三文件严格只许 `{propext, Quot.sound}`。`lean_axioms.py` 只查 sorry/admit/axiom，
这里补的是"证明确实可执行、没偷偷走选择公理"；需先 `lake build` 目标模块。
用法：
  python3 scripts/lean_choice_free.py              # 判定；红 ⇒ rc1
  python3 scripts/lean_choice_free.py --self-test  # 内建正反例自测
"""
from __future__ import annotations
import pathlib, re, subprocess, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parents[1]
STRICT_ALLOWED = {"propext", "Quot.sound"}
TARGETS = {
    "lean/TritFormal/WSPPatchTx.lean": STRICT_ALLOWED,
    "lean/TritFormal/WSPDiff.lean": STRICT_ALLOWED,
    "lean/TritFormal/WSPPatchDsl.lean": STRICT_ALLOWED,
    "lean/TritFormal/BulkRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/BulkOrRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/BulkNotRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/BulkQueryRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/BulkApiRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/EvalEntryRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/EvalEnumRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/AssignmentMetaRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/SimplifyDerivedRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/IrRoundtripRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/CheckerAnchorRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/EmitRefines.lean": STRICT_ALLOWED,
    "lean/TritFormal/SpecCheckerRefines.lean": STRICT_ALLOWED,
    "lean/TritFormal/EnumerateRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/PipelineRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/EvalRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/IrPassRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/SimplifyRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/IrEvalRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/PackRowRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/MaskLutRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/RailRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/TrytesRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/RailBitsRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/RailDotRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/CorePackRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/F3Mod3Refines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/LimitsRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/TriStateRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/SkeletonRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/ShapeRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/QuantRefines.lean": STRICT_ALLOWED,
    "lean/TritFormal/PoolRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/TritRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/QuantScaleRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/SimdScalarRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/BenchRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/IntervalRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/GemvRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/EncoderRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/SymbolicRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/FrameRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/PoolInternalsRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
    "lean/TritFormal/BlockCodesRefines.lean": STRICT_ALLOWED | {"Classical.choice"},
}
ALLOWED = STRICT_ALLOWED
# 与 lean_axioms.py 同口径：剥掉注释与字符串，避免注释里的伪声明被扫到。
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from lean_axioms import strip_comments  # noqa: E402
NAMESPACE = re.compile(r"^[ \t]*namespace[ \t]+([A-Za-z_][A-Za-z0-9_'.]*)")
END_NS = re.compile(r"^[ \t]*end[ \t]+([A-Za-z_][A-Za-z0-9_'.]*)")
DECL = re.compile(
    r"^[ \t]*(?:@\[[^\]]*\][ \t]*)*"
    r"(?:(?:private|protected|noncomputable)[ \t]+)*"
    r"(?:theorem|lemma)[ \t]+([^\s:({\[]+)",
    re.M,
)
PRINT = re.compile(
    r"'([^']+)' (?:does not depend on any axioms|depends on axioms: \[([^\]]*)\])"
)

def full_names(rel: str, text: str) -> list[str]:
    """按文件内 namespace 栈解析每条 theorem/lemma 的完整限定名。"""
    code = strip_comments(text)
    stack: list[str] = []
    out: list[str] = []
    decl_at: dict[int, str] = {}
    for m in DECL.finditer(code):
        decl_at[code.count("\n", 0, m.start())] = m.group(1)
    for no, line in enumerate(code.splitlines()):
        ns = NAMESPACE.match(line)
        if ns:
            stack.append(ns.group(1))
        end = END_NS.match(line)
        if end and stack and stack[-1] == end.group(1):
            stack.pop()
        name = decl_at.get(no)
        if name:
            out.append(".".join([*stack, name]))
    return out

def judge_output(
    output: str,
    expected: list[str],
    allowed_by_name: dict[str, set[str]] | None = None,
) -> list[str]:
    """解析 `#print axioms` 输出；返回违规列表。"""
    seen: dict[str, list[str]] = {}
    for name, axioms in PRINT.findall(output):
        got = [a.strip() for a in axioms.split(",") if a.strip()]
        seen.setdefault(name, []).append(got)
    errors: list[str] = []
    for name in expected:
        rows = seen.get(name)
        if not rows:
            errors.append(f"缺少 `{name}` 的公理读数（未编译/被删除/改名？）")
            continue
        allowed = (allowed_by_name or {}).get(name, ALLOWED)
        for got in rows:
            bad = [a for a in got if a not in allowed]
            if bad:
                errors.append(
                    f"`{name}` 依赖不允许的公理 {bad}（只许 {sorted(allowed)}）"
                )
    return errors


def collect(root: pathlib.Path) -> list[tuple[str, str]]:
    decls: list[tuple[str, str]] = []
    for rel in TARGETS:
        path = root / rel
        if not path.is_file():
            raise FileNotFoundError(rel)
        for name in full_names(rel, path.read_text(encoding="utf-8", errors="replace")):
            decls.append((rel, name))
    return decls


def judge(root: pathlib.Path) -> tuple[int, list[str]]:
    try:
        decls = collect(root)
    except OSError as exc:
        return 1, [f"FAIL lean_choice_free: 读取目标文件失败：{exc}"]
    if not decls:
        return 1, ["FAIL lean_choice_free: 目标文件里没有 theorem/lemma（口径失效）"]
    lines = [
        "import " + rel.removeprefix("lean/").removesuffix(".lean").replace("/", ".")
        for rel in TARGETS
    ]
    for _, name in decls:
        lines.append(f"#print axioms {name}")
    with tempfile.TemporaryDirectory(prefix="lean-choice-free-") as td:
        check = pathlib.Path(td) / "ChoiceFreeCheck.lean"
        check.write_text("\n".join(lines) + "\n", encoding="utf-8")
        proc = subprocess.run(
            ["lake", "env", "lean", str(check)],
            cwd=str(root / "lean"),
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
    output = proc.stdout
    if proc.returncode != 0:
        tail = "\n".join(output.strip().splitlines()[-8:])
        return 1, [f"FAIL lean_choice_free: Lean 检查退出码 {proc.returncode}\n{tail}"]
    allowed_by_name = {name: TARGETS[rel] for rel, name in decls}
    errors = judge_output(output, [name for _, name in decls], allowed_by_name)
    if errors:
        return 1, [f"FAIL {e}" for e in errors] + [
            f"FAIL lean_choice_free: {len(errors)} 条定理未通过 choice-free 门"
        ]
    return 0, [
        f"公理审计：通过（{len(decls)} 条定理，{len(TARGETS)} 个文件；"
        "WSP 补丁三文件严格 propext / Quot.sound，"
        "Bulk*Refines / EvalRefines / IrPassRefines / SimplifyRefines / IrEvalRefines / PackRowRefines / MaskLutRefines 额外只允许继承的 Classical.choice）"
    ]


def self_test() -> int:
    failures: list[str] = []
    total = [0]

    def check(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    sample = """
namespace TritFormal
namespace WSP
namespace Tx
theorem ok : True := trivial
lemma also_ok : True := trivial
namespace Rule
theorem apply_write_get?_ne : True := trivial
end Rule
theorem after_rule : True := trivial
end Tx
end WSP
end TritFormal
"""
    names = full_names("sample.lean", sample)
    check("解析 namespace 与问号标识符", names, [
        "TritFormal.WSP.Tx.ok",
        "TritFormal.WSP.Tx.also_ok",
        "TritFormal.WSP.Tx.Rule.apply_write_get?_ne",
        "TritFormal.WSP.Tx.after_rule",
    ])
    check("注释里的伪 theorem 不算",
          full_names("x.lean", "-- theorem fake\n/- theorem fake2 -/\ntheorem real : True := trivial\n"),
          ["real"])

    clean = (
        "'TritFormal.WSP.Tx.ok' does not depend on any axioms\n"
        "'TritFormal.WSP.Tx.real' depends on axioms: [propext, Quot.sound]\n"
    )
    check("干净读数判绿",
          judge_output(clean, ["TritFormal.WSP.Tx.ok", "TritFormal.WSP.Tx.real"]), [])
    bad = clean + "'TritFormal.WSP.Tx.real2' depends on axioms: [propext, Classical.choice, Quot.sound]\n"
    errs = judge_output(bad, ["TritFormal.WSP.Tx.ok", "TritFormal.WSP.Tx.real2"])
    check("含 Classical.choice 判红", any("Classical.choice" in e for e in errs), True)
    other = "'TritFormal.WSP.Tx.ok' depends on axioms: [Classical.choice]\n"
    check("其他公理也判红", any("Classical.choice" in e for e in judge_output(other, ["TritFormal.WSP.Tx.ok"])), True)
    missing = judge_output(clean, ["TritFormal.WSP.Tx.ok", "TritFormal.WSP.Tx.missing"])
    check("缺读数判红", any("missing" in e for e in missing), True)
    per_name = judge_output(
        other, ["TritFormal.WSP.Tx.ok"], {"TritFormal.WSP.Tx.ok": STRICT_ALLOWED | {"Classical.choice"}}
    )
    check("按文件白名单允许继承公理", per_name, [])
    native_ax = "'TritFormal.WSP.Tx.ok' depends on axioms: [propext, Lean.ofReduceBool]\n"
    check(
        "native_decide 的 Lean.ofReduceBool 判红",
        any("Lean.ofReduceBool" in e for e in judge_output(native_ax, ["TritFormal.WSP.Tx.ok"])),
        True,
    )

    failed = failures
    print(f"self-test: {total[0] - len(failed)}/{total[0]} passed")
    if failed:
        return 1
    return 0


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()
    rc, lines = judge(ROOT)
    for line in lines:
        print(line)
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
