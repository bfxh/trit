import hashlib
import json
import re
from pathlib import Path

base = Path(r"C:/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d")
res = base / "trit-parity-results"
project = base / "trit-separation"
tmp = Path("E:/tmp/trit-parity-tools-20261222")


def norm(s):
    return re.sub(r"\s+", " ", s).strip()


def extract_body(text, name, kind):
    if kind == "const":
        m = re.search(r"^const " + name + r"\b[^\n]*;", text, re.M)
        return norm(m.group(0)) if m else None
    m = re.search(r"\bfn " + name + r"\b[^{]*\{", text, re.S)
    if not m:
        return None
    start = m.end() - 1
    depth = 0
    for j in range(start, len(text)):
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                return norm(text[start : j + 1])
    return None


parity = (project / "crates/trit-mdd/examples/mod3_parity.rs").read_text(encoding="utf-8")
bulk = (project / "crates/trit-core/src/bulk.rs").read_text(encoding="utf-8")
pkg = (tmp / "extract-package/src/lib.rs").read_text(encoding="utf-8")
loc = (tmp / "extract-local/src/lib.rs").read_text(encoding="utf-8")

checks = {}
for name, kind, src, target, label in [
    ("ODD", "const", parity, pkg, "package"),
    ("carry_word", "fn", parity, pkg, "package"),
    ("packed", "fn", parity, pkg, "package"),
    ("carry_word", "fn", parity, loc, "local"),
    ("packed", "fn", parity, loc, "local"),
]:
    b1 = extract_body(src, name, kind)
    b2 = extract_body(target, name, kind)
    checks[f"{name}:{label}"] = bool(b1 and b2 and b1 == b2)

for name in ["len", "ones", "unknowns"]:
    m1 = re.search(r"pub fn " + name + r"\(&self\)[^{]*\{[^}]*\}", bulk)
    m2 = re.search(r"pub fn " + name + r"\(&self\)[^{]*\{[^}]*\}", loc)
    checks[f"TriVec.{name}"] = bool(m1 and m2 and norm(m1.group(0)) == norm(m2.group(0)))
fields = ["len: usize", "ones: Vec<u64>", "unknowns: Option<Vec<u64>>"]
checks["TriVec.fields"] = all(f in bulk and f in loc for f in fields)

llbc_pkg = (tmp / "extract-package/extract_packed.llbc").read_bytes()
llbc_loc = (tmp / "extract-local/extract_local.llbc").read_bytes()
lean_pkg = (res / "compiler-aeneas-package.lean").read_text(encoding="utf-8")
lean_loc = (res / "compiler-aeneas-local.lean").read_text(encoding="utf-8")


def axioms(text):
    return re.findall(r"axiom\s+([^\s:]+)", text)


out = {
    "source_body_checks": checks,
    "all_source_checks_pass": all(checks.values()),
    "source_sha256": {
        "mod3_parity.rs": hashlib.sha256(parity.encode("utf-8")).hexdigest(),
        "bulk.rs": hashlib.sha256(bulk.encode("utf-8")).hexdigest(),
    },
    "package_extraction": {
        "llbc_bytes": len(llbc_pkg),
        "llbc_sha256": hashlib.sha256(llbc_pkg).hexdigest(),
        "lean_sha256": hashlib.sha256(lean_pkg.encode("utf-8")).hexdigest(),
        "opaque_axioms": axioms(lean_pkg),
        "TriVec_is_opaque_axiom": "axiom trit_core.bulk.TriVec : Type" in lean_pkg,
        "packed_loop_present": "def packed_loop.body" in lean_pkg,
    },
    "local_exact_fixture": {
        "llbc_bytes": len(llbc_loc),
        "llbc_sha256": hashlib.sha256(llbc_loc).hexdigest(),
        "lean_sha256": hashlib.sha256(lean_loc.encode("utf-8")).hexdigest(),
        "axioms": axioms(lean_loc),
        "TriVec_is_structure": "structure TriVec where" in lean_loc,
        "vec_fields_present": "alloc.vec.Vec Std.U64" in lean_loc,
        "packed_loop_present": "def packed_loop.body" in lean_loc,
    },
    "still_trusted_or_unproved": [
        "Aeneas functional translation semantics and its Rust-to-Lean refinement theorem are not re-proved here",
        "standard-library iterator, Option, slice indexing and count_ones models/axioms remain external assumptions",
        "Aeneas does not expose a machine-level allocation, capacity, pointer provenance or borrow-stack refinement proof for Vec in these outputs",
        "the local TriVec fixture copies exact field types and getter bodies; derives and the rest of trit-core are omitted",
    ],
}
assert out["all_source_checks_pass"], checks
(res / "compiler-aeneas-extraction-acceptance.json").write_text(
    json.dumps(out, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
)
print(json.dumps(out, indent=2, ensure_ascii=False))
