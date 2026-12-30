import pathlib
import sys
import json

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import mir_alloc_proto as pm

sys.stdout.reconfigure(encoding="utf-8")


def tup(o):
    if isinstance(o, list):
        return tuple(tup(x) for x in o)
    return o


spj = json.loads((pm.DATA_DIR / "special_const_tokens.json").read_text(encoding="utf-8"))
pm.SPECIAL_CONSTS = [
    (tup(spj["ALIGN8_FULL"]), ("constAlign8",)),
    (spj and tup(spj["ZRV_FULL"]), ("prod3", ("ptrConst", pm.DANGLING_U64_PTR), ("constN", 0), ("constUnit",))),
    (tup(spj["ZTR_FULL"]), ("prod1", ("en0", 0))),
]


def lean_list_str(xs):
    return "[" + ", ".join(xs) + "]"


def ser_pstep(st):
    if st[0] == "deref":
        return "PStep.deref"
    if st[0] == "field":
        return f"(PStep.field {st[1]})"
    if st[0] == "variant":
        return f"(PStep.variant {st[1]})"
    if st[0] == "indexLocal":
        return f"(PStep.indexLocal {st[1]})"
    raise ValueError(st)


def ser_place(p):
    return f"(PPlace.mk {p[0]} {lean_list_str([ser_pstep(s) for s in p[1]])})"


def ser_rv(e):
    k = e[0]
    if k == "constN":
        return f"(RV.constN {e[1]})"
    if k == "constMax":
        return "RV.constMax"
    if k == "constUnit":
        return "RV.constUnit"
    if k == "constAlign8":
        return "RV.constAlign8"
    if k == "constOptNone":
        return "RV.constOptNone"
    if k == "ptrConst":
        return f"(RV.ptrConst {e[1]})"
    if k == "constB":
        return f"(RV.constB {'true' if e[1] else 'false'})"
    if k == "readP":
        return f"(RV.readP {ser_place(e[1])})"
    if k == "addrP":
        return f"(RV.addrP {ser_place(e[1])})"
    if k == "disc":
        return f"(RV.disc {ser_place(e[1])})"
    if k == "optSome":
        return f"(RV.optSome {ser_rv(e[1])})"
    if k == "en0":
        return f"(RV.en0 {e[1]})"
    if k == "en1":
        return f"(RV.en1 {e[1]} {ser_rv(e[2])})"
    if k == "en2":
        return f"(RV.en2 {e[1]} {ser_rv(e[2])} {ser_rv(e[3])})"
    if k == "prod1":
        return f"(RV.prod1 {ser_rv(e[1])})"
    if k == "prod2":
        return f"(RV.prod2 {ser_rv(e[1])} {ser_rv(e[2])})"
    if k == "prod3":
        return f"(RV.prod3 {ser_rv(e[1])} {ser_rv(e[2])} {ser_rv(e[3])})"
    if k == "cast":
        return f"(RV.cast CastK.{e[1]} {ser_rv(e[2])})"
    if k == "bin":
        return f"(RV.bin BOp.{e[1]} {ser_rv(e[2])} {ser_rv(e[3])})"
    if k == "bitNot":
        return f"(RV.bitNot {ser_rv(e[1])})"
    if k == "notBool":
        return f"(RV.notBool {ser_rv(e[1])})"
    if k == "rawSlice":
        return f"(RV.rawSlice {ser_rv(e[1])} {ser_rv(e[2])})"
    raise ValueError(e)


def ser_uw(u):
    if u[0] in ("uContinue", "uUnreachable", "uTerminate"):
        return f"UTarget.{u[0]}"
    if u[0] == "uBlock":
        return f"(UTarget.uBlock {u[1]})"
    raise ValueError(u)


def ser_st(s):
    if s[0] == "assignP":
        return f"(St.assignP {ser_place(s[1])} {ser_rv(s[2])})"
    if s[0] == "assume":
        return f"(St.assume {ser_rv(s[1])})"
    if s[0] == "dropS":
        return f"(St.dropS DropKind.{s[1]} {ser_place(s[2])})"
    raise ValueError(s)


def ser_tm(t):
    k = t[0]
    if k == "ret":
        return "Tm.ret"
    if k == "goto":
        return f"(Tm.goto {t[1]})"
    if k == "switchInt":
        cs = "[" + ", ".join(f"({c}, {b})" for (c, b) in t[2]) + "]"
        return f"(Tm.switchInt {ser_rv(t[1])} {cs} {t[3]})"
    if k == "unreach":
        return "Tm.unreachable"
    if k == "resume":
        return "Tm.resume"
    if k == "assertTerm":
        return f"(Tm.assertTerm {ser_rv(t[1])} {t[2]} {ser_uw(t[3])})"
    if k == "dropT":
        return f"(Tm.dropT DropKind.{t[1]} {ser_place(t[2])} {t[3]} {ser_uw(t[4])})"
    if k == "callA":
        ck = t[1]
        cks = f"(CallKindA.ctFuncA {ck[1]})" if ck[0] == "ctFuncA" else f"CallKindA.{ck[0]}"
        args = lean_list_str([ser_rv(a) for a in t[2]])
        tg = "none" if t[4][0] == "none" else f"(some {t[4][1]})"
        return f"(Tm.callA {cks} {args} {t[3]} {tg} {ser_uw(t[5])})"
    raise ValueError(t)


def ser_blk(b):
    stmts = lean_list_str([ser_st(s) for s in b[2]])
    return f"(Blk.mk {b[0]} {'true' if b[1] else 'false'} {stmts} {ser_tm(b[3])})"


def ser_fn(f):
    blks = ",\n    ".join(ser_blk(b) for b in f[3])
    ps = "[" + ", ".join(str(p) for p in f[1]) + "]"
    return f"def {f[4]} : Func :=\n  (Func.mk {f[0]} {ps} {f[2]} [\n    {blks}\n  ])"


def main():
    out = [
        "import MirAllocParser",
        "",
        "set_option linter.unusedVariables false",
        "set_option maxRecDepth 200000",
        "set_option maxHeartbeats 200000000",
        "",
        "namespace MirAlloc",
        "",
    ]
    fns = []
    for nm, fid, defname in [("and", pm.FID_AND, "AND_FN"), ("or", pm.FID_OR, "OR_FN"), ("repl", pm.FID_REPL, "REPL_FN")]:
        raw = (pm.DATA_DIR / f"{nm}.mir").read_text(encoding="utf-8")
        lines_codes = [pm.trim_n([ord(c) for c in s]) for s in raw.split("\n")]
        # raw ends with trailing newline -> last element is [] (trim of "") -> matches splitCodesNL of whole text!
        assert lines_codes[-1] == []
        f = pm.parse_mir_alloc_codes(fid, lines_codes)
        f_named = f + (defname,)
        out.append(ser_fn(f_named))
        out.append("")
        fns.append(f)

    out.append("def PROG : List Func := [AND_FN, OR_FN, REPL_FN]")
    out.append("")
    out.append("end MirAlloc")
    text = "\n".join(out)
    (pathlib.Path(r"D:/tmp/trit-parity-tools-20261222/r29-alloc-build") / "MirAllocAst.lean").write_text(text, encoding="utf-8", newline="\n")
    print("Wrote MirAllocAst.lean bytes:", len(text.encode("utf-8")))


if __name__ == "__main__":
    main()
