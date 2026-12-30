import pathlib
import re
import random
import sys
import json
import hashlib

sys.stdout.reconfigure(encoding="utf-8")
sys.setrecursionlimit(200000)

DATA_DIR = pathlib.Path(r"D:/tmp/trit-parity-tools-20261222/r29-miralloc")
MASK = (1 << 64) - 1
ISIZE_MAX = 9223372036854775807
MAX_LAYOUT_SZ = 9223372036854775800
HEAP_LO = 4294967296
DANGLING_U64_PTR = 8

UB_UNREACH = 900001
UB_ASSUME = 900002
UB_BADVAL = 900003
UB_ALLOC_LAYOUT = 900020
UB_FREE_INVALID = 900021
UB_DROP_BADVAL = 900022
UB_UNWIND_UNREACH_BASE = 950000
PC_ASSERT_BASE = 7000
PC_ALLOC_ABORT = 700100
PC_CAP_OVERFLOW = 700101
PC_TERM_BASE = 700200

FID_AND = 6000
FID_OR = 6001
FID_REPL = 6002

KW_MAP = {
    "copy": "kwCopy", "move": "kwMove", "const": "kwConst", "Le": "kwLe", "Lt": "kwLt", "Gt": "kwGt",
    "Eq": "kwEq", "Add": "kwAdd", "AddWithOverflow": "kwAddWithOverflow", "AddUnchecked": "kwAddUnchecked",
    "Sub": "kwSub", "Rem": "kwRem", "Div": "kwDiv", "Shl": "kwShl", "BitOr": "kwBitOr", "BitAnd": "kwBitAnd",
    "Offset": "kwOffset", "Not": "kwNotOp", "from": "kwFrom", "as": "kwAs", "Some": "kwSome",
    "Transmute": "kwTransmute", "PtrToPtr": "kwPtrToPtr", "IntToInt": "kwIntToInt",
    "discriminant": "kwDiscriminant", "switchInt": "kwSwitchInt", "otherwise": "kwOtherwise",
    "goto": "kwGoto", "return": "kwReturn", "unreachable": "kwUnreachable", "assume": "kwAssume",
    "assert": "kwAssert", "success": "kwSuccess", "unwind": "kwUnwind", "continue": "kwContinue",
    "resume": "kwResume", "drop": "kwDrop", "true": "kwTrue", "false": "kwFalse", "mut": "kwMut",
    "raw": "kwRaw", "u64": "kwU64", "MAX": "kwMax", "PhantomData": "kwPhantomData", "cleanup": "kwCleanup",
    "MulWithOverflow": "kwMulWithOverflow", "Ok": "kwOk", "Err": "kwErr", "Break": "kwBreak",
    "None": "kwNone", "NonNull": "kwNonNull", "Option": "kwOption", "terminate": "kwTerminate",
    "replace_unknowns": "kwReplaceUnknowns", "__rust_alloc": "kwRustAlloc",
    "__rust_no_alloc_shim_is_unstable_v2": "kwNoAllocShim", "grow_one": "kwGrowOne",
    "handle_error": "kwHandleError", "cold_path": "kwColdPath", "AllocError": "kwAllocError",
}


def is_space_n(c):
    return c == 32 or c == 9 or c == 13


def is_digit_n(c):
    return 48 <= c <= 57


def is_alpha_n(c):
    return (65 <= c <= 90) or (97 <= c <= 122) or c == 95


def is_word_n(c):
    return is_alpha_n(c) or is_digit_n(c)


def kw_of_word(w):
    return KW_MAP.get(w, "kwOther")


def kw_of_codes_ref(w):
    mapping = {
        "copy": "kwCopy", "move": "kwMove", "const": "kwConst", "Le": "kwLe", "Lt": "kwLt", "Gt": "kwGt",
        "Eq": "kwEq", "Add": "kwAdd", "AddWithOverflow": "kwAddWithOverflow",
        "AddUnchecked": "kwAddUnchecked", "Sub": "kwSub", "Rem": "kwRem", "Div": "kwDiv", "Shl": "kwShl",
        "BitOr": "kwBitOr", "BitAnd": "kwBitAnd", "Offset": "kwOffset", "Not": "kwNotOp",
        "from": "kwFrom", "as": "kwAs", "Some": "kwSome", "Transmute": "kwTransmute",
        "PtrToPtr": "kwPtrToPtr", "IntToInt": "kwIntToInt", "discriminant": "kwDiscriminant",
        "switchInt": "kwSwitchInt", "otherwise": "kwOtherwise", "goto": "kwGoto", "return": "kwReturn",
        "unreachable": "kwUnreachable", "assume": "kwAssume", "assert": "kwAssert",
        "success": "kwSuccess", "unwind": "kwUnwind", "continue": "kwContinue", "resume": "kwResume",
        "drop": "kwDrop", "true": "kwTrue", "false": "kwFalse", "mut": "kwMut", "raw": "kwRaw",
        "u64": "kwU64", "MAX": "kwMax", "PhantomData": "kwPhantomData", "cleanup": "kwCleanup",
        "MulWithOverflow": "kwMulWithOverflow", "Ok": "kwOk", "Err": "kwErr", "Break": "kwBreak",
        "None": "kwNone", "NonNull": "kwNonNull", "Option": "kwOption", "terminate": "kwTerminate",
        "replace_unknowns": "kwReplaceUnknowns", "__rust_alloc": "kwRustAlloc",
        "__rust_no_alloc_shim_is_unstable_v2": "kwNoAllocShim", "grow_one": "kwGrowOne",
        "handle_error": "kwHandleError", "cold_path": "kwColdPath", "AllocError": "kwAllocError",
    }
    return mapping.get("".join(chr(c) for c in w), "kwOther")


def trim_left_n(cs):
    i = 0
    while i < len(cs) and is_space_n(cs[i]):
        i += 1
    return cs[i:]


def trim_n(cs):
    return trim_left_n(list(reversed(trim_left_n(list(reversed(cs))))))


def starts_with_codes(pre, cs):
    return len(cs) >= len(pre) and cs[:len(pre)] == pre


def ends_brace_n(s):
    return len(s) > 0 and s[-1] == 123


def is_single_n(s, code):
    return len(s) == 1 and s[0] == code


def is_skip_n(s):
    if not s:
        return True
    return (
        starts_with_codes([108, 101, 116, 32], s)
        or starts_with_codes([100, 101, 98, 117, 103, 32], s)
        or starts_with_codes([83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40], s)
        or starts_with_codes([83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40], s)
        or starts_with_codes([47, 47], s)
        or starts_with_codes([97, 108, 108, 111, 99], s)
    )


def read_digits_n(acc, cs):
    i = 0
    while i < len(cs) and is_digit_n(cs[i]):
        acc = acc * 10 + (cs[i] - 48)
        i += 1
    return acc, cs[i:]


def skip_word_n(xs):
    i = 0
    while i < len(xs) and is_word_n(xs[i]):
        i += 1
    return xs[i:]


def skip_suffix_n(cs):
    if len(cs) >= 2 and cs[0] == 95 and is_alpha_n(cs[1]):
        return skip_word_n(cs[1:])
    return cs


def read_word_n_aux(cs, acc):
    i = 0
    while i < len(cs) and is_word_n(cs[i]):
        i += 1
    return list(acc) + cs[:i], cs[i:]


def parse_bb_word_n(w):
    if len(w) >= 3 and w[0] == 98 and w[1] == 98 and all(is_digit_n(c) for c in w[2:]):
        n, _ = read_digits_n(0, w[2:])
        return n
    return None


def skip_string_n(cs):
    i = 0
    while i < len(cs):
        c = cs[i]
        if c == 34:
            return cs[i + 1:]
        if c == 92:
            i += 2
        else:
            i += 1
    return []


T_LP = ("tLP",)
T_RP = ("tRP",)
T_LB = ("tLB",)
T_RB = ("tRB",)
T_LC = ("tLC",)
T_RC = ("tRC",)
T_COMMA = ("tComma",)
T_SEMI = ("tSemi",)
T_DOT = ("tDot",)
T_STAR = ("tStar",)
T_AMP = ("tAmp",)
T_BANG = ("tBang",)
T_EQS = ("tEqS",)
T_COLON = ("tColon",)
T_LTS = ("tLtS",)
T_GTS = ("tGtS",)
T_ARROW = ("tArrow",)
T_STR = ("tStr",)
T_BAD = ("tBad",)


def tkw(k):
    return ("tKw", k)


def tloc(n):
    return ("tLoc", n)


def tnum(n):
    return ("tNum", n)


def tbb(n):
    return ("tBB", n)


def lex_aux_n(fuel, cs, acc):
    i = 0
    n = len(cs)
    while True:
        if fuel <= 0:
            return acc + [T_BAD]
        if i >= n:
            return acc
        c = cs[i]
        if is_space_n(c):
            i += 1
            fuel -= 1
            continue
        if c == 45:
            if i + 1 < n and cs[i + 1] == 62:
                acc.append(T_ARROW)
                i += 2
                fuel -= 1
                continue
            return acc + [T_BAD]
        if c == 34:
            i += 1
            # skip string
            while i < n and cs[i] != 34:
                if cs[i] == 92:
                    i += 2
                else:
                    i += 1
            i = i + 1 if i < n else i
            acc.append(T_STR)
            fuel -= 1
            continue
        if c == 39:
            if i + 1 < n and is_alpha_n(cs[i + 1]):
                _, after = read_word_n_aux(cs[i + 1:], [cs[i + 1]])
                i = n - len(after)
                acc.append(tkw("kwOther"))
                fuel -= 1
                continue
            return acc + [T_BAD]
        if c == 95:
            if i + 1 < n and is_digit_n(cs[i + 1]):
                num, after = read_digits_n(0, cs[i + 1:])
                i = n - len(after)
                acc.append(tloc(num))
                fuel -= 1
                continue
            w, after = read_word_n_aux(cs[i:], [])
            i = n - len(after)
            acc.append(tkw(kw_of_codes_ref(w)))
            fuel -= 1
            continue
        if is_digit_n(c):
            num, after_d = read_digits_n(0, cs[i:])
            after_s = skip_suffix_n(after_d)
            i = n - len(after_s)
            acc.append(tnum(num))
            fuel -= 1
            continue
        if is_alpha_n(c):
            w, after = read_word_n_aux(cs[i:], [])
            i = n - len(after)
            bn = parse_bb_word_n(w)
            if bn is not None:
                acc.append(tbb(bn))
            else:
                acc.append(tkw(kw_of_codes_ref(w)))
            fuel -= 1
            continue
        sym_map = {40: T_LP, 41: T_RP, 91: T_LB, 93: T_RB, 123: T_LC, 125: T_RC, 44: T_COMMA,
                   59: T_SEMI, 46: T_DOT, 42: T_STAR, 38: T_AMP, 33: T_BANG, 61: T_EQS, 58: T_COLON,
                   60: T_LTS, 62: T_GTS}
        if c in sym_map:
            acc.append(sym_map[c])
            i += 1
            fuel -= 1
            continue
        return acc + [T_BAD]


def lex_line_n(s):
    return lex_aux_n(len(s) + 16, s, [])


# ---------- Parser (pure Option-style: returns (val, rest_toks) or None) ----------

def elem_tok(t, l):
    return t in l


def elem_kw(k, l):
    return k in l


def skip_type_aux(fuel, da, dp, db, dc, stops, toks):
    i = 0
    while fuel > 0 and i < len(toks):
        t = toks[i]
        if da == 0 and dp == 0 and db == 0 and dc == 0 and elem_tok(t, stops):
            return toks[i:]
        if t == T_LTS:
            da += 1
        elif t == T_GTS:
            da = max(0, da - 1)
        elif t == T_LP:
            dp += 1
        elif t == T_RP:
            dp = max(0, dp - 1)
        elif t == T_LB:
            db += 1
        elif t == T_RB:
            db = max(0, db - 1)
        elif t == T_LC:
            dc += 1
        elif t == T_RC:
            dc = max(0, dc - 1)
        i += 1
        fuel -= 1
    return toks[i:]


def skip_type(stops, toks):
    return skip_type_aux(len(toks) + 1, 0, 0, 0, 0, stops, toks)


def skip_opt_colon_type(stops, toks):
    if toks and toks[0] == T_COLON:
        return skip_type(stops, toks[1:])
    return toks


def parse_suffixes(base, steps, toks):
    i = 0
    steps = list(steps)
    while i < len(toks):
        if i + 1 < len(toks) and toks[i] == T_DOT and toks[i + 1][0] == "tNum":
            steps = steps + [("field", toks[i + 1][1])]
            i += 2
        elif i + 2 < len(toks) and toks[i] == T_LB and toks[i + 1][0] == "tLoc" and toks[i + 2] == T_RB:
            steps = steps + [("indexLocal", toks[i + 1][1])]
            i += 3
        else:
            break
    return ((base, steps), toks[i:])


def variant_tag_of_kw(k):
    if k == "kwSome":
        return 1
    if k == "kwNone":
        return 0
    if k == "kwOk":
        return 0
    if k == "kwErr":
        return 1
    if k == "kwBreak":
        return 1
    return None


def parse_place_gen(fuel, mode, toks):
    if fuel <= 0:
        return None
    k = fuel - 1
    if mode == 1:
        if toks and toks[0][0] == "tLoc":
            return ((toks[0][1], []), toks[1:])
        if toks and toks[0] == T_LP:
            r = parse_place_gen(k, 2, toks[1:])
            if r is not None and r[1] and r[1][0] == T_RP:
                return (r[0], r[1][1:])
            return None
        return None
    if mode == 2:
        r = parse_place_gen(k, 0, toks)
        if r is None:
            return None
        p, r1 = r
        if len(r1) >= 2 and r1[0] == tkw("kwAs") and r1[1][0] == "tKw":
            vt = variant_tag_of_kw(r1[1][1])
            if vt is not None:
                p = (p[0], p[1] + [("variant", vt)])
                r1 = r1[2:]
        return (p, skip_opt_colon_type([T_RP], r1))
    if toks:
        t = toks[0]
        if t[0] == "tLoc":
            return parse_suffixes(t[1], [], toks[1:])
        if t == T_STAR:
            r = parse_place_gen(k, 1, toks[1:])
            if r is None:
                return None
            inner, r1 = r
            p0_steps = [("deref",)] + inner[1]
            return parse_suffixes(inner[0], p0_steps, r1)
        if t == T_LP:
            r = parse_place_gen(k, 2, toks[1:])
            if r is not None and r[1] and r[1][0] == T_RP:
                return parse_suffixes(r[0][0], r[0][1], r[1][1:])
            return None
    return None


def cast_k_of_kw(k):
    return {"kwTransmute": "transmute", "kwPtrToPtr": "ptrToPtr", "kwIntToInt": "intToInt"}.get(k)


def cast_type_target_info(ctype_toks):
    has_star = any(t == T_STAR for t in ctype_toks)
    has_nonnull = any(t == tkw("kwNonNull") for t in ctype_toks)
    return has_star or has_nonnull


def parse_cast_after_as(k, ra, p):
    # find LP at angle depth 0; also collect type tokens before it
    da = 0
    idx = 0
    while idx < len(ra):
        tk = ra[idx]
        if tk == T_LTS:
            da += 1
        elif tk == T_GTS:
            da = max(0, da - 1)
        elif tk == T_LP and da == 0:
            break
        idx += 1
    ctype_toks = ra[:idx]
    rest = ra[idx:]
    if len(rest) >= 3 and rest[0] == T_LP and rest[1][0] == "tKw" and rest[2] == T_RP:
        base_ck = cast_k_of_kw(rest[1][1])
        if base_ck is None:
            return None
        if base_ck == "transmute":
            ck = "transmutePtr" if cast_type_target_info(ctype_toks) else "transmuteInt"
        else:
            ck = base_ck
        return (("cast", ck, ("readP", p)), rest[3:])
    return None


def find_cast_lp(da, toks):
    if not toks:
        return []
    t, rest = toks[0], toks[1:]
    if t == T_LP:
        return toks if da == 0 else find_cast_lp(da, rest)
    if t == T_LTS:
        return find_cast_lp(da + 1, rest)
    if t == T_GTS:
        return find_cast_lp(da - 1, rest)
    return find_cast_lp(da, rest)


def skip_to_from(toks):
    for i, t in enumerate(toks):
        if t == tkw("kwFrom"):
            return toks[i:]
    return []


def find_kw_lp(kw, da, prev_is_kw, toks):
    if not toks:
        return None
    t, rest = toks[0], toks[1:]
    if t == T_LTS:
        return find_kw_lp(kw, da + 1, False, rest)
    if t == T_GTS:
        return find_kw_lp(kw, max(0, da - 1), False, rest)
    if t == T_LP:
        if da == 0:
            return toks if prev_is_kw else None
        return find_kw_lp(kw, da, False, rest)
    return find_kw_lp(kw, da, t == tkw(kw), rest)


def find_kw_lp_idx(kw, toks):
    da = 0
    prev = False
    for idx, t in enumerate(toks):
        if t == T_LTS:
            da += 1
            prev = False
        elif t == T_GTS:
            da = max(0, da - 1)
            prev = False
        elif t == T_LP:
            if da == 0:
                return idx if prev else None
            prev = False
        else:
            prev = (t == tkw(kw))
    return None


def top_lc_aux(da, ts):
    for t in ts:
        if t == T_LTS:
            da += 1
        elif t == T_GTS:
            da = max(0, da - 1)
        elif t == T_LC:
            if da == 0:
                return True
        elif t == T_LP:
            if da == 0:
                return False
    return False


def top_lc_first(toks):
    return top_lc_aux(0, toks)


def find_top_lc_idx(da, ts):
    for i, t in enumerate(ts):
        if t == T_LTS:
            da += 1
        elif t == T_GTS:
            da = max(0, da - 1)
        elif t == T_LC and da == 0:
            return i
    return None


def bop_k_of_kw(k):
    return {
        "kwLe": "le", "kwLt": "lt", "kwGt": "gt", "kwEq": "eq", "kwAdd": "add",
        "kwAddWithOverflow": "addWithOverflow", "kwAddUnchecked": "addUnchecked",
        "kwMulWithOverflow": "mulWithOverflow", "kwSub": "sub", "kwRem": "rem", "kwDiv": "div",
        "kwShl": "shl", "kwBitOr": "bitOr", "kwBitAnd": "bitAnd", "kwOffset": "offset",
    }.get(k)


def parse_rval_list(fuel, toks):
    # parses comma-separated list of RVs inside parentheses; returns (list_rv, tokens after closing RP)
    if toks and toks[0] == T_RP:
        return ([], toks[1:])
    r = parse_rval(fuel, toks)
    if r is None:
        return None
    e, r1 = r
    if r1 and r1[0] == T_RP:
        return ([e], r1[1:])
    if r1 and r1[0] == T_COMMA:
        rr = parse_rval_list(fuel - 1, r1[1:])
        if rr is None:
            return None
        es, rest = rr
        return ([e] + es, rest)
    return None


def parse_struct_fields_go(fuel, acc, toks):
    if fuel <= 0:
        return None
    k = fuel - 1
    if len(toks) >= 2 and toks[0][0] == "tKw" and toks[1] == T_COLON:
        r = parse_rval(k, toks[2:])
        if r is None:
            return None
        e, r2 = r
        if r2 and r2[0] == T_COMMA:
            rest2 = r2[1:]
            if rest2 and rest2[0] == T_RC:
                return (list(reversed([e] + acc)), rest2[1:])
            return parse_struct_fields_go(k, [e] + acc, rest2)
        if r2 and r2[0] == T_RC:
            return (list(reversed([e] + acc)), r2[1:])
        return None
    return None


def has_kw_before_lc(kw, ts):
    da = 0
    for t in ts:
        if t == T_LTS:
            da += 1
        elif t == T_GTS:
            da = max(0, da - 1)
        elif t == T_LC and da == 0:
            return False
        if t == tkw(kw):
            return True
    return False


def starts_with_toks(pre, ts):
    return len(ts) >= len(pre) and list(ts[:len(pre)]) == list(pre)


SPECIAL_CONSTS = []  # list of (tok_prefix, rval)


def try_special_const(toks):
    for pref, rv in SPECIAL_CONSTS:
        if starts_with_toks(pref, toks):
            return (rv, toks[len(pref):])
    return None


def find_kw_none_rest(toks):
    # consume path tokens until kwNone; fail if tLP/tSemi/tLC encountered first
    for i, t in enumerate(toks):
        if t == tkw("kwNone"):
            return toks[i + 1:]
        if t in (T_LP, T_SEMI, T_LC, T_EQS):
            return None
    return None


def fields_to_rval_py(fs):
    if len(fs) == 1:
        return ("prod1", fs[0])
    if len(fs) == 2:
        return ("prod2", fs[0], fs[1])
    if len(fs) == 3:
        return ("prod3", fs[0], fs[1], fs[2])
    return None


def parse_rval(fuel, toks):
    if fuel <= 0 or not toks:
        return None
    k = fuel - 1
    sc = try_special_const(toks)
    if sc is not None:
        return sc
    t = toks[0]
    if t in (tkw("kwCopy"), tkw("kwMove")):
        r = parse_place_gen(k, 0, toks[1:])
        if r is None:
            return None
        p, r1 = r
        r2 = skip_opt_colon_type([T_RP, T_COMMA, T_SEMI], r1)
        if r2 and r2[0] == tkw("kwAs"):
            return parse_cast_after_as(k, r2[1:], p)
        return (("readP", p), r2)
    if t == tkw("kwConst"):
        if len(toks) < 2:
            return None
        t1 = toks[1]
        if t1[0] == "tNum":
            return (("constN", t1[1]), toks[2:])
        if t1 == tkw("kwTrue"):
            return (("constB", True), toks[2:])
        if t1 == tkw("kwFalse"):
            return (("constB", False), toks[2:])
        if t1 == tkw("kwU64") and len(toks) >= 5 and toks[2] == T_COLON and toks[3] == T_COLON and toks[4] == tkw("kwMax"):
            return (("constMax",), toks[5:])
        if t1 == T_LP and len(toks) >= 3 and toks[2] == T_RP:
            return (("constUnit",), toks[3:])
        if t1 == tkw("kwPhantomData"):
            return (("constUnit",), skip_type([T_COMMA, T_RC, T_SEMI, T_RP], toks[2:]))
        if t1 == tkw("kwOther"):
            # bare unit ZST const path such as `const std::alloc::Global` (stop at delimiter, no LP/LC)
            rest = skip_type([T_COMMA, T_RC, T_SEMI, T_RP], toks[2:])
            # verify no unbalanced braces/parens were skipped: skip_type stops at first delimiter at depth 0
            # ensure tokens skipped contain no tLC and no top-level LP
            skipped = toks[2:len(toks) - len(rest)]
            if skipped and all(not (x == T_LP or x == T_LC) for x in skipped):
                return (("constUnit",), rest)
        return None
    if t == tkw("kwDiscriminant"):
        if len(toks) >= 2 and toks[1] == T_LP:
            r = parse_place_gen(k, 0, toks[2:])
            if r is not None:
                p, r1 = r
                r2 = skip_opt_colon_type([T_RP], r1)
                if r2 and r2[0] == T_RP:
                    return (("disc", p), r2[1:])
        return None
    if t == T_BANG:
        r = parse_rval(k, toks[1:])
        if r is None:
            return None
        return (("notBool", r[0]), r[1])
    if t == T_AMP:
        r_amp = toks[1:]
        if len(r_amp) >= 2 and r_amp[0] == tkw("kwRaw") and r_amp[1] == tkw("kwMut"):
            r_amp = r_amp[2:]
        elif len(r_amp) >= 2 and r_amp[0] == tkw("kwRaw") and r_amp[1] == tkw("kwConst"):
            r_amp = r_amp[2:]
        elif r_amp and r_amp[0] == tkw("kwMut"):
            r_amp = r_amp[1:]
        r = parse_place_gen(k, 0, r_amp)
        if r is None:
            return None
        return (("addrP", r[0]), skip_opt_colon_type([T_RP, T_COMMA, T_SEMI], r[1]))
    if t == tkw("kwNotOp"):
        if len(toks) >= 2 and toks[1] == T_LP:
            r = parse_rval(k, toks[2:])
            if r is not None and r[1] and r[1][0] == T_RP:
                return (("bitNot", r[0]), r[1][1:])
        return None
    if t == T_STAR:
        st = skip_to_from(toks[1:])
        if not (len(st) >= 2 and st[0] == tkw("kwFrom") and st[1] == T_LP):
            return None
        r1 = st[2:]
        ra = parse_rval(k, r1)
        if ra is None or not ra[1] or ra[1][0] != T_COMMA:
            return None
        rb = parse_rval(k, ra[1][1:])
        if rb is not None and rb[1] and rb[1][0] == T_RP:
            return (("rawSlice", ra[0], rb[0]), rb[1][1:])
        return None
    if t == T_LP:
        ra = parse_rval(k, toks[1:])
        if ra is None:
            return None
        a, r1 = ra
        if r1 and r1[0] == T_COMMA:
            rb = parse_rval(k, r1[1:])
            if rb is not None and rb[1] and rb[1][0] == T_RP:
                return (("prod2", a, rb[0]), rb[1][1:])
            return None
        if r1 and r1[0] == T_RP:
            return (a, r1[1:])
        return None
    if t[0] == "tKw":
        bop = bop_k_of_kw(t[1])
        if bop is not None:
            if len(toks) >= 2 and toks[1] == T_LP:
                ra = parse_rval(k, toks[2:])
                if ra is not None and ra[1] and ra[1][0] == T_COMMA:
                    rb = parse_rval(k, ra[1][1:])
                    if rb is not None and rb[1] and rb[1][0] == T_RP:
                        return (("bin", bop, ra[0], rb[0]), rb[1][1:])
            return None
        if top_lc_first(toks):
            lci = find_top_lc_idx(0, toks)
            if lci is None:
                return None
            rsf = parse_struct_fields_go(k, [], toks[lci + 1:])
            if rsf is None:
                return None
            fs, r_out = rsf
            if has_kw_before_lc("kwAllocError", toks[:lci]) and len(fs) == 2:
                return (("en2", 1, fs[0], fs[1]), r_out)
            if has_kw_before_lc("kwAllocError", toks[:lci]):
                return None
            rvf = fields_to_rval_py(fs)
            if rvf is None:
                return None
            return (rvf, r_out)
        for kw, tag in [("kwSome", None), ("kwOk", 0), ("kwErr", 1), ("kwBreak", 1)]:
            lp_i = find_kw_lp_idx(kw, toks)
            if lp_i is not None:
                r = parse_rval(k, toks[lp_i + 1:])
                if r is None or not r[1] or r[1][0] != T_RP:
                    return None
                e, rest = r[0], r[1][1:]
                if tag is None:
                    return (("optSome", e), rest)
                return (("en1", tag, e), rest)
        none_rest = find_kw_none_rest(toks)
        if none_rest is not None:
            return (("constOptNone",), none_rest)
        return None
    return None


def parse_place_wrap(toks):
    r = parse_place_gen(len(toks) + 1, 0, toks)
    if r is None:
        return None
    return (r[0], skip_opt_colon_type([T_RP, T_COMMA, T_SEMI], r[1]))


def parse_cases_aux(acc, toks):
    i = 0
    acc = list(acc)
    while i < len(toks):
        if i + 3 < len(toks) and toks[i] == tkw("kwOtherwise") and toks[i + 1] == T_COLON and toks[i + 2][0] == "tBB" and toks[i + 3] == T_RB:
            return (acc, toks[i + 2][1], toks[i + 4:])
        if i + 3 < len(toks) and toks[i][0] == "tNum" and toks[i + 1] == T_COLON and toks[i + 2][0] == "tBB" and toks[i + 3] == T_COMMA:
            acc.append((toks[i][1], toks[i + 2][1]))
            i += 4
            continue
        return None
    return None


def parse_unwind(toks):
    if toks and toks[0] == tkw("kwContinue"):
        return (("uContinue",), toks[1:])
    if toks and toks[0] == tkw("kwUnreachable"):
        return (("uUnreachable",), toks[1:])
    if toks and toks[0] == tkw("kwTerminate"):
        if len(toks) >= 4 and toks[1] == T_LP and toks[2] == tkw("kwCleanup") and toks[3] == T_RP:
            return (("uTerminate",), toks[4:])
        return None
    if len(toks) >= 3 and toks[0] == T_COLON and toks[1][0] == "tBB":
        return (("uBlock", toks[1][1]), toks[2:])
    return None


def skip_assert_payload(dp, toks):
    for i, t in enumerate(toks):
        if t == T_LP:
            dp += 1
        elif t == T_RP:
            if dp == 1:
                return toks[i:]
            dp -= 1
    return []


def parse_assert_after_cond(toks_after_cond):
    if toks_after_cond and toks_after_cond[0] == T_COMMA:
        r = skip_assert_payload(1, toks_after_cond[1:])
        if r and r[0] == T_RP:
            return r[1:]
        return None
    if toks_after_cond and toks_after_cond[0] == T_RP:
        return toks_after_cond[1:]
    return None


CALLEE_KWS = [
    ("kwReplaceUnknowns", ("ctFuncA", FID_REPL)),
    ("kwRustAlloc", ("ctRustAlloc",)),
    ("kwNoAllocShim", ("ctNoAllocShim",)),
    ("kwGrowOne", ("ctGrowOne",)),
    ("kwHandleError", ("ctHandleError",)),
    ("kwColdPath", ("ctColdPath",)),
]


def classify_callee(callee_toks):
    found = []
    for kw, ck in CALLEE_KWS:
        if tkw(kw) in callee_toks:
            found.append(ck)
    if len(found) == 1:
        return found[0]
    return None


def drop_kind_of_place_toks(place_toks):
    if tkw("kwOption") in place_toks:
        return "dkOptVec"
    return "dkVec"


def parse_body_line(toks):
    if not toks:
        return None
    t0 = toks[0]
    if t0[0] == "tBB":
        rest = toks[1:]
        if rest == [T_COLON, T_LC]:
            return ("liBlock", t0[1], False)
        if len(rest) == 5 and rest[0] == T_LP and rest[1] == tkw("kwCleanup") and rest[2] == T_RP and rest[3] == T_COLON and rest[4] == T_LC:
            return ("liBlock", t0[1], True)
        return None
    if t0 == tkw("kwReturn"):
        return ("liTerm", ("ret",)) if toks[1:] == [T_SEMI] else None
    if t0 == tkw("kwGoto"):
        if len(toks) == 5 and toks[1] == T_ARROW and toks[2][0] == "tBB" and toks[3] == T_SEMI:
            # len 5 means extra? tLoc pattern: kwGoto, arrow, tBB, semi = 4 tokens!
            pass
        if len(toks) == 4 and toks[1] == T_ARROW and toks[2][0] == "tBB" and toks[3] == T_SEMI:
            return ("liTerm", ("goto", toks[2][1]))
        return None
    if t0 == tkw("kwUnreachable"):
        return ("liTerm", ("unreach",)) if toks[1:] == [T_SEMI] else None
    if t0 == tkw("kwResume"):
        return ("liTerm", ("resume",)) if toks[1:] == [T_SEMI] else None
    if t0 == tkw("kwSwitchInt"):
        if len(toks) >= 2 and toks[1] == T_LP:
            r = parse_rval(len(toks) + 1, toks[2:])
            if r is None:
                return None
            e, r1 = r
            if len(r1) >= 3 and r1[0] == T_RP and r1[1] == T_ARROW and r1[2] == T_LB:
                pc = parse_cases_aux([], r1[3:])
                if pc is not None and pc[2] == [T_SEMI]:
                    return ("liTerm", ("switchInt", e, pc[0], pc[1]))
        return None
    if t0 == tkw("kwAssert"):
        if len(toks) >= 2 and toks[1] == T_LP:
            r = parse_rval(len(toks) + 1, toks[2:])
            if r is None:
                return None
            r1 = parse_assert_after_cond(r[1])
            if r1 is None or len(r1) < 9:
                return None
            if (r1[0] == T_ARROW and r1[1] == T_LB and r1[2] == tkw("kwSuccess") and r1[3] == T_COLON
                    and r1[4][0] == "tBB" and r1[5] == T_COMMA and r1[6] == tkw("kwUnwind")):
                uw = parse_unwind(r1[7:])
                if uw is not None and uw[1] == [T_RB, T_SEMI]:
                    return ("liTerm", ("assertTerm", r[0], r1[4][1], uw[0]))
        return None
    if t0 == tkw("kwAssume"):
        if len(toks) >= 2 and toks[1] == T_LP:
            r = parse_rval(len(toks) + 1, toks[2:])
            if r is not None and r[1] == [T_RP, T_SEMI]:
                return ("liStmt", ("assume", r[0]))
        return None
    if t0 == tkw("kwDrop"):
        if len(toks) < 2 or toks[1] != T_LP:
            return None
        r = parse_place_wrap(toks[2:])
        if r is None:
            return None
        p, r1 = r
        inner_close = r1[1] if len(r1) >= 2 and r1[0] == T_RP else None
        # find dk from tokens between kwDrop LP and first closing RP matching: use slice toks[2:...] up to place token span
        consumed = len(toks[2:]) - len(r1)
        place_toks = toks[2:2 + consumed]
        dk = drop_kind_of_place_toks(place_toks)
        if r1 == [T_RP, T_SEMI]:
            return ("liStmt", ("dropS", dk, p))
        if len(r1) >= 8 and r1[0] == T_RP and r1[1] == T_ARROW and r1[2] == T_LB and r1[3] == tkw("kwReturn") and r1[4] == T_COLON and r1[5][0] == "tBB" and r1[6] == T_COMMA and r1[7] == tkw("kwUnwind"):
            uw = parse_unwind(r1[8:])
            if uw is not None and uw[1] == [T_RB, T_SEMI]:
                return ("liTerm", ("dropT", dk, p, r1[5][1], uw[0]))
        return None
    # Call terminator with `dest = callee(args) -> ...`
    if t0[0] == "tLoc":
        rest_eq = toks[1:]
        if rest_eq and rest_eq[0] == T_EQS:
            r_rhs = rest_eq[1:]
            # find top-level LP of call args
            lp_i = find_kw_lp_idx("__nonexistent_kw__", r_rhs)
            # simpler scan for LP at da==0
            da = 0
            lp_i = None
            for i, tk in enumerate(r_rhs):
                if tk == T_LTS:
                    da += 1
                elif tk == T_GTS:
                    da = max(0, da - 1)
                elif tk == T_LP and da == 0:
                    lp_i = i
                    break
            if lp_i is not None:
                ck = classify_callee(r_rhs[:lp_i])
                if ck is not None:
                    al = parse_rval_list(len(toks) + 1, r_rhs[lp_i + 1:])
                    if al is not None:
                        args, ra = al
                        if ra and ra[0] == T_ARROW:
                            after_arr = ra[1:]
                            if len(after_arr) >= 2 and after_arr[0] == T_LB and after_arr[1] == tkw("kwReturn"):
                                # -> [return: bbT, unwind ...];
                                rr = after_arr[2:]
                                if len(rr) >= 5 and rr[0] == T_COLON and rr[1][0] == "tBB" and rr[2] == T_COMMA and rr[3] == tkw("kwUnwind"):
                                    target_lbl = rr[1][1]
                                    uw = parse_unwind(rr[4:])
                                    if uw is not None and uw[1] == [T_RB, T_SEMI]:
                                        return ("liTerm", ("callA", ck, args, t0[1], ("some", target_lbl), uw[0]))
                            elif after_arr and after_arr[0] == tkw("kwUnwind"):
                                uw = parse_unwind(after_arr[1:])
                                if uw is not None and uw[1] == [T_SEMI]:
                                    return ("liTerm", ("callA", ck, args, t0[1], ("none",), uw[0]))
                    return None
    # Place assignment fallback
    r = parse_place_wrap(toks)
    if r is not None:
        p, r1 = r
        if r1 and r1[0] == T_EQS:
            rv = parse_rval(len(toks) + 1, r1[1:])
            if rv is not None and rv[1] == [T_SEMI]:
                return ("liStmt", ("assignP", p, rv[0]))
    return None


# Block-closing and fold logic matching MirStore stepLineN exactly (with acceptCall=True).
def apply_item(st, item):
    scope_depth, blocks_rev, cur, params, started, fn_done = st
    if item[0] == "liBlock":
        if cur is not None:
            return None
        return (scope_depth, blocks_rev, (item[1], item[2], [], None), params, started, fn_done)
    if item[0] == "liStmt":
        if cur is None or cur[3] is not None:
            return None
        ncur = (cur[0], cur[1], cur[2] + [item[1]], None)
        return (scope_depth, blocks_rev, ncur, params, started, fn_done)
    if item[0] == "liTerm":
        if cur is None or cur[3] is not None:
            return None
        ncur = (cur[0], cur[1], cur[2], item[1])
        return (scope_depth, blocks_rev, ncur, params, started, fn_done)
    return None


def close_cur_block(st):
    scope_depth, blocks_rev, cur, params, started, fn_done = st
    if cur is None:
        return (scope_depth, blocks_rev, cur, params, started, True)
    if cur[3] is None:
        return None
    blk = (cur[0], cur[1], cur[2], cur[3])
    return (scope_depth, [blk] + blocks_rev, None, params, started, fn_done)


def drop_until_n(code, cs):
    for i, c in enumerate(cs):
        if c == code:
            return cs[i:]
    return []


def take_until_n(code, cs):
    out = []
    for c in cs:
        if c == code:
            return out
        out.append(c)
    return out


def scan_param_nums_n(fuel, cs):
    out = []
    i = 0
    while i < len(cs) and fuel > 0:
        c = cs[i]
        if c == 95 and i + 1 < len(cs) and is_digit_n(cs[i + 1]):
            n, after_d = read_digits_n(0, cs[i + 1:])
            tr = trim_left_n(after_d)
            if tr and tr[0] == 58:
                out.append(n)
                cs = tr[1:]
                i = 0
                fuel -= 1
                continue
            else:
                cs = after_d
                i = 0
                fuel -= 1
                continue
        i += 1
        fuel -= 1
    return out


def extract_params_n(s):
    d = drop_until_n(40, s)
    if not d:
        return []
    inside = d[1:]
    take = take_until_n(41, inside)
    return scan_param_nums_n(len(take) + 1, take)


def step_line_n(st, line):
    scope_depth, blocks_rev, cur, params, started, fn_done = st
    s = trim_n(line)
    if not started:
        if starts_with_codes([102, 110, 32], s):
            return (scope_depth, blocks_rev, cur, extract_params_n(s), True, fn_done)
        return st
    if is_skip_n(s):
        return st
    if starts_with_codes([115, 99, 111, 112, 101, 32], s):
        if ends_brace_n(s):
            return (scope_depth + 1, blocks_rev, cur, params, started, fn_done)
        return None
    if is_single_n(s, 125) and scope_depth != 0:
        return (scope_depth - 1, blocks_rev, cur, params, started, fn_done)
    if is_single_n(s, 123):
        return st
    if is_single_n(s, 125):
        return close_cur_block(st)
    if fn_done:
        return None
    item = parse_body_line(lex_line_n(s))
    if item is None:
        return None
    return apply_item(st, item)


def parse_mir_alloc_codes(fid, lines_codes):
    st = (0, [], None, [], False, False)
    for l in lines_codes:
        st = step_line_n(st, l)
        if st is None:
            return None
    scope_depth, blocks_rev, cur, params, started, fn_done = st
    if cur is not None or scope_depth != 0:
        return None
    blocks = list(reversed(blocks_rev))
    entry = blocks[0][0] if blocks else 0
    return (fid, params, entry, blocks)


# ---------------- Semantics (MirAlloc) ----------------

def nth_opt(l, j):
    return l[j] if 0 <= j < len(l) else None


def set_local(l, k, v):
    return [(k, v)] + l


def lookup_l(l, k):
    for (j, v) in l:
        if j == k:
            return v
    return None


def set_nth(l, i, x):
    if i < 0 or i >= len(l):
        return None
    return l[:i] + [x] + l[i + 1:]


def get_field(v, idx):
    if v is not None and v[0] == "prod":
        return nth_opt(v[1], idx)
    return None


def proj_variant(tag, v):
    if v is None:
        return None
    if v[0] == "opt" and v[1] is not None and tag == 1:
        return ("prod", [v[1]])
    if v[0] == "en" and v[1] == tag:
        return ("prod", v[2])
    return None


def heap_word_in_live(live, addr):
    for (b, sz) in live:
        if b <= addr and addr + 8 <= b + sz:
            return True
    return False


def heap_addr_ok(live, addr):
    return addr < HEAP_LO or heap_word_in_live(live, addr)


def read_pure_path(v, path):
    cur = v
    for st in path:
        if st[0] == "field":
            cur = get_field(cur, st[1])
        elif st[0] == "variant":
            cur = proj_variant(st[1], cur)
        else:
            return None
        if cur is None:
            return None
    return cur


def read_at_ref(s, locs, r):
    # r = (baseAddr, path, localRoot)
    ba, path, lroot = r
    if lroot:
        bv = lookup_l(locs, ba)
        if bv is None:
            return None
        return read_pure_path(bv, path)
    if not heap_addr_ok(s[0], s[2], ba):  # placeholder replaced below (live passed explicitly)
        pass
    return None


# Use clean signatures: s is dict-like tuple (mem, live, nextPtr, allocLog, freeLog) indices:
# MState = (mem, live, nextPtr, allocLog, freeLog)
S_MEM = 0
S_LIVE = 1
S_NEXT = 2
S_ALOG = 3
S_FLOG = 4


def read_at_ref_m(s, locs, r):
    ba, path, lroot = r
    if lroot:
        bv = lookup_l(locs, ba)
        if bv is None:
            return None
        return read_pure_path(bv, path)
    if not heap_addr_ok(s[S_LIVE], ba):
        return None
    bv = lookup_l(s[S_MEM], ba)
    if bv is None:
        return None
    return read_pure_path(bv, path)


def add_path(cur_p, st):
    if cur_p is None:
        return None
    return (cur_p[0], cur_p[1] + [st], cur_p[2])


def go_place(s, locs, cur_p, sb, cur_val, steps):
    if not steps:
        return (cur_p, cur_val)
    st, rest = steps[0], steps[1:]
    tag = st[0]
    if tag == "field":
        nv = get_field(cur_val, st[1])
        if nv is None:
            return None
        return go_place(s, locs, add_path(cur_p, st), sb, nv, rest)
    if tag == "variant":
        nv = proj_variant(st[1], cur_val)
        if nv is None:
            return None
        return go_place(s, locs, add_path(cur_p, st), sb, nv, rest)
    if tag == "deref":
        if cur_val[0] == "ptr":
            r = cur_val[1]
            nv = read_at_ref_m(s, locs, r)
            if nv is None:
                return None
            return go_place(s, locs, r, None, nv, rest)
        if cur_val[0] == "fat":
            sb2 = cur_val[1]
            return go_place(s, locs, (sb2, [], False), sb2, cur_val, rest)
        return None
    if tag == "indexLocal":
        if sb is None:
            return None
        iv = lookup_l(locs, st[1])
        if iv is None or iv[0] != "u":
            return None
        na = sb + 8 * iv[1]
        if not heap_addr_ok(s[S_LIVE], na):
            return None
        nv = lookup_l(s[S_MEM], na)
        if nv is None:
            return None
        return go_place(s, locs, (na, [], False), sb, nv, rest)
    return None


def read_place(s, locs, p):
    v0 = lookup_l(locs, p[0])
    if v0 is None:
        return None
    res = go_place(s, locs, (p[0], [], True), None, v0, p[1])
    if res is None:
        return None
    return res[1]


def addr_of_place(s, locs, p):
    v0 = lookup_l(locs, p[0])
    if v0 is None:
        return None
    res = go_place(s, locs, (p[0], [], True), None, v0, p[1])
    if res is None:
        return None
    cp, val = res
    if val[0] == "fat":
        return val
    if cp is None:
        return None
    return ("ptr", cp)


def update_mval_path(v, path, nv):
    if not path:
        return nv
    st, rest = path[0], path[1:]
    if st[0] == "field":
        if v[0] != "prod":
            return None
        idx = st[1]
        fv = nth_opt(v[1], idx)
        if fv is None:
            return None
        nfv = update_mval_path(fv, rest, nv)
        if nfv is None:
            return None
        nlist = set_nth(v[1], idx, nfv)
        return None if nlist is None else ("prod", nlist)
    if st[0] == "variant":
        tag = st[1]
        if v[0] == "opt" and v[1] is not None and tag == 1:
            r = update_mval_path(("prod", [v[1]]), rest, nv)
            if r is None or r[0] != "prod" or len(r[1]) != 1:
                return None
            return ("opt", r[1][0])
        if v[0] == "en" and v[1] == tag:
            r = update_mval_path(("prod", v[2]), rest, nv)
            if r is None or r[0] != "prod":
                return None
            return ("en", v[1], r[1])
        return None
    return None


# go_wtarget returns ('lLoc', slot, path) or ('lMem', r)
def wt_add_step(t, st):
    if t[0] == "lLoc":
        return ("lLoc", t[1], t[2] + [st])
    r = t[1]
    return ("lMem", (r[0], r[1] + [st], r[2]))


def go_wtarget(s, locs, cur_t, sb, cur_val, steps):
    if not steps:
        return cur_t
    st, rest = steps[0], steps[1:]
    if st[0] == "field":
        nv = get_field(cur_val, st[1])
        if nv is None:
            return None
        return go_wtarget(s, locs, wt_add_step(cur_t, st), sb, nv, rest)
    if st[0] == "variant":
        nv = proj_variant(st[1], cur_val)
        if nv is None:
            return None
        return go_wtarget(s, locs, wt_add_step(cur_t, st), sb, nv, rest)
    if st[0] == "deref":
        if cur_val[0] == "ptr":
            r = cur_val[1]
            nv = read_at_ref_m(s, locs, r)
            if nv is None:
                return None
            return go_wtarget(s, locs, ("lMem", r), None, nv, rest)
        if cur_val[0] == "fat":
            sb2 = cur_val[1]
            return go_wtarget(s, locs, ("lMem", (sb2, [], False)), sb2, cur_val, rest)
        return None
    if st[0] == "indexLocal":
        if sb is None:
            return None
        iv = lookup_l(locs, st[1])
        if iv is None or iv[0] != "u":
            return None
        na = sb + 8 * iv[1]
        if not heap_addr_ok(s[S_LIVE], na):
            return None
        nv = lookup_l(s[S_MEM], na)
        if nv is None:
            return None
        return go_wtarget(s, locs, ("lMem", (na, [], False)), sb, nv, rest)
    return None


def store_at_ref(s, locs, r, nv):
    # returns (locs', s')
    ba, path, lroot = r
    if lroot:
        lv = lookup_l(locs, ba)
        if lv is None:
            return None
        nlv = update_mval_path(lv, path, nv)
        if nlv is None:
            return None
        return (set_local(locs, ba, nlv), s)
    if not heap_addr_ok(s[S_LIVE], ba):
        return None
    bv = lookup_l(s[S_MEM], ba)
    if bv is None:
        return None
    nbv = update_mval_path(bv, path, nv)
    if nbv is None:
        return None
    return (locs, (set_local(s[S_MEM], ba, nbv), s[S_LIVE], s[S_NEXT], s[S_ALOG], s[S_FLOG]))


def apply_store(s, locs, p, nv):
    if not p[1]:
        return (set_local(locs, p[0], nv), s)
    v0 = lookup_l(locs, p[0])
    if v0 is None:
        return None
    wt = go_wtarget(s, locs, ("lLoc", p[0], []), None, v0, p[1])
    if wt is None:
        return None
    if wt[0] == "lLoc":
        slot, path = wt[1], wt[2]
        lv = lookup_l(locs, slot)
        if lv is None:
            return None
        nlv = update_mval_path(lv, path, nv)
        if nlv is None:
            return None
        return (set_local(locs, slot, nlv), s)
    r = wt[1]
    return store_at_ref(s, locs, r, nv)


def bop_eval(bop, va, vb):
    if va is None or vb is None:
        return None
    if bop in ("add", "addUnchecked"):
        return ("u", (va[1] + vb[1]) & MASK) if va[0] == "u" and vb[0] == "u" else None
    if bop == "sub":
        return ("u", (va[1] - vb[1]) & MASK) if va[0] == "u" and vb[0] == "u" else None
    if bop == "addWithOverflow":
        if va[0] == "u" and vb[0] == "u":
            s = va[1] + vb[1]
            return ("prod", [("u", s & MASK), ("b", s >= (1 << 64))])
        return None
    if bop == "mulWithOverflow":
        if va[0] == "u" and vb[0] == "u":
            s = va[1] * vb[1]
            return ("prod", [("u", s & MASK), ("b", s >= (1 << 64))])
        return None
    if bop == "rem":
        if va[0] == "u" and vb[0] == "u" and vb[1] != 0:
            return ("u", va[1] % vb[1])
        return None
    if bop == "div":
        if va[0] == "u" and vb[0] == "u" and vb[1] != 0:
            return ("u", va[1] // vb[1])
        return None
    if bop == "shl":
        if va[0] == "u" and vb[0] == "u":
            return ("u", (va[1] << vb[1]) & MASK if vb[1] < 64 else 0)
        return None
    if bop == "bitOr":
        return ("u", va[1] | vb[1]) if va[0] == "u" and vb[0] == "u" else None
    if bop == "bitAnd":
        return ("u", va[1] & vb[1]) if va[0] == "u" and vb[0] == "u" else None
    if bop == "eq":
        if va[0] == "u" and vb[0] == "u":
            return ("b", va[1] == vb[1])
        if va[0] == "ptr" and vb[0] == "ptr":
            return ("b", va[1] == vb[1])
        return None
    if bop == "lt":
        return ("b", va[1] < vb[1]) if va[0] == "u" and vb[0] == "u" else None
    if bop == "le":
        return ("b", va[1] <= vb[1]) if va[0] == "u" and vb[0] == "u" else None
    if bop == "gt":
        return ("b", va[1] > vb[1]) if va[0] == "u" and vb[0] == "u" else None
    if bop == "offset":
        if va[0] == "ptr" and vb[0] == "u":
            r = va[1]
            return ("ptr", (r[0] + 8 * vb[1], r[1], r[2]))
        return None
    return None


def eval_r_list(s, locs, es):
    out = []
    for e in es:
        v = eval_r(s, locs, e)
        if v is None:
            return None
        out.append(v)
    return out


def eval_r(s, locs, e):
    k = e[0]
    if k == "constN":
        return ("u", e[1] & MASK)
    if k == "constMax":
        return ("u", MASK)
    if k == "constUnit":
        return ("prod", [])
    if k == "constAlign8":
        return ("u", 8)
    if k == "constOptNone":
        return ("opt", None)
    if k == "ptrConst":
        return ("ptr", (e[1], [], False))
    if k == "constB":
        return ("b", e[1])
    if k == "readP":
        return read_place(s, locs, e[1])
    if k == "addrP":
        return addr_of_place(s, locs, e[1])
    if k == "disc":
        v = read_place(s, locs, e[1])
        if v is None:
            return None
        if v[0] == "opt":
            return ("u", 1 if v[1] is not None else 0)
        if v[0] == "en":
            return ("u", v[1] & MASK)
        return None
    if k == "optSome":
        v = eval_r(s, locs, e[1])
        return None if v is None else ("opt", v)
    if k == "en0":
        return ("en", e[1], [])
    if k == "en1":
        v = eval_r(s, locs, e[2])
        return None if v is None else ("en", e[1], [v])
    if k == "en2":
        a = eval_r(s, locs, e[2]); b = eval_r(s, locs, e[3])
        return None if (a is None or b is None) else ("en", e[1], [a, b])
    if k == "prod1":
        v = eval_r(s, locs, e[1])
        return None if v is None else ("prod", [v])
    if k == "prod2":
        a = eval_r(s, locs, e[1]); b = eval_r(s, locs, e[2])
        return None if (a is None or b is None) else ("prod", [a, b])
    if k == "prod3":
        a = eval_r(s, locs, e[1]); b = eval_r(s, locs, e[2]); c = eval_r(s, locs, e[3])
        return None if (a is None or b is None or c is None) else ("prod", [a, b, c])
    if k == "cast":
        ck = e[1]
        v = eval_r(s, locs, e[2])
        if v is None:
            return None
        if ck == "transmutePtr":
            return v if v[0] in ("ptr", "fat") else None
        if ck == "transmuteInt":
            if v[0] == "u":
                return v
            if v[0] == "u32":
                return ("u", v[1] & 0xFFFFFFFF)
            if v[0] == "ptr":
                return ("u", v[1][0] & MASK)
            return None
        if ck == "ptrToPtr":
            if v[0] == "ptr":
                return v
            if v[0] == "fat":
                return ("ptr", (v[1], [], False))
            return None
        if ck == "intToInt":
            if v[0] == "u32":
                return ("u", v[1] & 0xFFFFFFFF)
            if v[0] == "u":
                return v
            return None
        return None
    if k == "bin":
        return bop_eval(e[1], eval_r(s, locs, e[2]), eval_r(s, locs, e[3]))
    if k == "bitNot":
        v = eval_r(s, locs, e[1])
        if v is None:
            return None
        if v[0] == "u":
            return ("u", (~v[1]) & MASK)
        if v[0] == "b":
            return ("b", not v[1])
        return None
    if k == "notBool":
        v = eval_r(s, locs, e[1])
        return ("b", not v[1]) if v is not None and v[0] == "b" else None
    if k == "rawSlice":
        a = eval_r(s, locs, e[1])
        b = eval_r(s, locs, e[2])
        if a is not None and b is not None and a[0] == "ptr" and b[0] == "u":
            return ("fat", a[1][0], b[1])
        return None
    return None


# ---------------- Heap allocator & Drop glue ----------------

def uninit_words_from(cur, n):
    return [(cur + 8 * j, ("undef",)) for j in range(n)]


def align_up(a, al):
    if al == 0:
        return a
    return ((a + al - 1) // al) * al


def pair_mem(pair, l):
    return pair in l


def pair_in_live(live, base, byte_size):
    for (b, sz) in live:
        if b == base and sz == byte_size:
            return True
    return False


def free_block(s, base, byte_size):
    # returns new s or None (invalid free/double free/size mismatch)
    if byte_size == 0:
        return s
    if not pair_in_live(s[S_LIVE], base, byte_size):
        return None
    new_live = [p for p in s[S_LIVE] if p[0] != base]
    undefs = uninit_words_from(base, byte_size // 8)
    return (undefs + s[S_MEM], new_live, s[S_NEXT], s[S_ALOG], s[S_FLOG] + [(base, byte_size)])


def malloc_block(s, byte_size, al):
    b = align_up(s[S_NEXT], al)
    new_live = [(b, byte_size)] + s[S_LIVE]
    undefs = uninit_words_from(b, byte_size // 8)
    return b, (undefs + s[S_MEM], new_live, b + byte_size, s[S_ALOG] + [(b, byte_size)], s[S_FLOG])


def vec_ptr_cap(v):
    if v is None or v[0] != "prod" or len(v[1]) != 2:
        return None
    buf = v[1][0]
    if buf[0] != "prod" or len(buf[1]) != 2:
        return None
    inner = buf[1][0]
    if inner[0] != "prod" or len(inner[1]) != 3:
        return None
    ptrv, capv, _ = inner[1]
    if ptrv[0] != "ptr" or capv[0] != "u":
        return None
    return (ptrv[1][0], capv[1])


def free_vec_val(s, v):
    pc = vec_ptr_cap(v)
    if pc is None:
        return None
    base, cap = pc
    if cap == 0:
        return s
    return free_block(s, base, cap * 8)


# DropRes: ('dok', locs, s) | ('dub', code, s)
def do_drop(s, locs, dk, p):
    v = read_place(s, locs, p)
    if v is None:
        return ("dub", UB_DROP_BADVAL, s)
    if dk == "dkOptVec":
        if v[0] != "opt":
            return ("dub", UB_DROP_BADVAL, s)
        if v[1] is None:
            ar = apply_store(s, locs, p, ("undef",))
            if ar is None:
                return ("dub", UB_DROP_BADVAL, s)
            return ("dok", ar[0], ar[1])
        target_v = v[1]
    else:
        target_v = v
    if vec_ptr_cap(target_v) is None:
        return ("dub", UB_DROP_BADVAL, s)
    s1 = free_vec_val(s, target_v)
    if s1 is None:
        return ("dub", UB_FREE_INVALID, s)
    ar = apply_store(s1, locs, p, ("undef",))
    if ar is None:
        return ("dub", UB_DROP_BADVAL, s1)
    return ("dok", ar[0], ar[1])


def copy_words_mem(src_mem, dst_base, src_base, n):
    if n == 0:
        return []
    v = lookup_l(src_mem, src_base)
    if v is None:
        return None
    rest = copy_words_mem(src_mem, dst_base + 8, src_base + 8, n - 1)
    if rest is None:
        return None
    return [(dst_base, v)] + rest


# CallRes: ('cok', retVal, locsAfter, s) | ('cpan', code, cbs, drops, s) | ('cub', code, s) | ('cterm', code, s)
def grow_one_call(dest, locs, s, r):
    rv = read_at_ref_m(s, locs, r)
    if rv is None or rv[0] != "prod" or len(rv[1]) != 2:
        return ("cub", UB_BADVAL, s)
    inner = rv[1][0]
    if inner[0] != "prod" or len(inner[1]) != 3:
        return ("cub", UB_BADVAL, s)
    ptrv, capv, _ = inner[1]
    if ptrv[0] != "ptr" or capv[0] != "u":
        return ("cub", UB_BADVAL, s)
    old_base = ptrv[1][0]
    cap = capv[1]
    new_cap = max(max(2 * cap, cap + 1), 4)
    if new_cap > 1152921504606846975:
        return ("cpan", PC_CAP_OVERFLOW, [], [], s)
    new_size = new_cap * 8
    new_base, sa = malloc_block(s, new_size, 8)
    cp = copy_words_mem(s[S_MEM], new_base, old_base, cap)
    if cp is None:
        return ("cub", UB_BADVAL, s)
    sb = (cp + sa[S_MEM], sa[S_LIVE], sa[S_NEXT], sa[S_ALOG], sa[S_FLOG])
    if cap > 0:
        sc = free_block(sb, old_base, cap * 8)
        if sc is None:
            return ("cub", UB_FREE_INVALID, sb)
    else:
        sc = sb
    nv1 = update_mval_path(rv, [("field", 0), ("field", 0)], ("ptr", (new_base, [], False)))
    if nv1 is None:
        return ("cub", UB_BADVAL, sc)
    nv2 = update_mval_path(nv1, [("field", 0), ("field", 1)], ("u", new_cap))
    if nv2 is None:
        return ("cub", UB_BADVAL, sc)
    sr = store_at_ref(sc, locs, r, nv2)
    if sr is None:
        return ("cub", UB_BADVAL, sc)
    locs2, s2 = sr
    return ("cok", ("prod", []), locs2, s2)


def eval_nonfn_call(ck, vals, dest, locs, s):
    kind = ck[0]
    if kind == "ctRustAlloc":
        if len(vals) != 2 or vals[0][0] != "u" or vals[1][0] != "u":
            return ("cub", UB_ALLOC_LAYOUT, s)
        sz, al = vals[0][1], vals[1][1]
        if sz <= 0 or al <= 0 or sz % al != 0 or (al & (al - 1)) != 0 or sz > MAX_LAYOUT_SZ:
            return ("cub", UB_ALLOC_LAYOUT, s)
        b = align_up(s[S_NEXT], al)
        if b + sz >= (1 << 64):
            return ("cub", UB_ALLOC_LAYOUT, s)
        b2, s2 = malloc_block(s, sz, al)
        assert b2 == b
        return ("cok", ("ptr", (b, [], False)), locs, s2)
    if kind == "ctNoAllocShim":
        return ("cok", ("prod", []), locs, s)
    if kind == "ctColdPath":
        return ("cok", ("prod", []), locs, s)
    if kind == "ctGrowOne":
        if len(vals) != 1 or vals[0][0] != "ptr":
            return ("cub", UB_BADVAL, s)
        return grow_one_call(dest, locs, s, vals[0][1])
    if kind == "ctHandleError":
        if len(vals) == 1 and vals[0][0] == "prod" and len(vals[0][1]) == 1:
            kindv = vals[0][1][0]
            if kindv[0] == "en" and kindv[1] == 0:
                return ("cpan", PC_CAP_OVERFLOW, [], [], s)
            if kindv[0] == "en" and kindv[1] == 1:
                return ("cterm", PC_ALLOC_ABORT, s)
        return ("cub", UB_BADVAL, s)
    return ("cub", UB_BADVAL, s)


def find_mblock(lbl, bs):
    for b in bs:
        if b[0] == lbl:
            return b
    return None


def find_mfunc(fid, prog):
    for f in prog:
        if f[0] == fid:
            return f
    return None


def switch_tag_of(v):
    if v is None:
        return None
    if v[0] == "u":
        return v[1]
    if v[0] == "b":
        return 1 if v[1] else 0
    return None


def switch_target(tag, cases, oth):
    for (c, b) in cases:
        if c == tag:
            return b
    return oth


def bind_params(ps, vs):
    if not ps and not vs:
        return []
    if ps and vs:
        r = bind_params(ps[1:], vs[1:])
        if r is None:
            return None
        return [(ps[0], vs[0])] + r
    return None


def init_uw():
    return (0, [], [])


def eval_stmts(stmts, locs, s, uw):
    locs_c, s_c, uw_c = locs, s, uw
    for st in stmts:
        if st[0] == "assignP":
            v = eval_r(s_c, locs_c, st[2])
            if v is None:
                return ("sub", UB_BADVAL, s_c)
            r = apply_store(s_c, locs_c, st[1], v)
            if r is None:
                return ("sub", UB_BADVAL, s_c)
            locs_c, s_c = r
        elif st[0] == "assume":
            v = eval_r(s_c, locs_c, st[1])
            if v is None or v[0] != "b":
                return ("sub", UB_BADVAL, s_c)
            if not v[1]:
                return ("sub", UB_ASSUME, s_c)
        elif st[0] == "dropS":
            dr = do_drop(s_c, locs_c, st[1], st[2])
            if dr[0] == "dub":
                return ("sub", dr[1], dr[2])
            locs_c, s_c = dr[1], dr[2]
            uw_c = (uw_c[0], uw_c[1], uw_c[2] + [st[2][0]])
    return ("sok", locs_c, s_c, uw_c)


def handle_unwind_to_target(fuel_k, prog, fn, locs, s, uw1, uwT, pc, cbs, drops):
    if uwT[0] == "uContinue":
        return ("panicked", pc, cbs, drops, s)
    if uwT[0] == "uUnreachable":
        return ("ub", UB_UNWIND_UNREACH_BASE + pc, s)
    if uwT[0] == "uTerminate":
        return ("terminated", PC_TERM_BASE + pc, s)
    lbl = uwT[1]
    return eval_blocks(fuel_k, prog, fn, locs, s, lbl, (pc, cbs + [lbl], drops))


def eval_blocks(fuel, prog, fn, locs, s, cur, uw):
    if fuel <= 0:
        return ("outOfBudget", s)
    blk = find_mblock(cur, fn[3])
    if blk is None:
        return ("ub", UB_BADVAL, s)
    rs = eval_stmts(blk[2], locs, s, uw)
    if rs[0] == "sub":
        return ("ub", rs[1], rs[2])
    l1, s1, uw1 = rs[1], rs[2], rs[3]
    t = blk[3]
    k = fuel - 1
    tk = t[0]
    if tk == "ret":
        v = lookup_l(l1, 0)
        if v is None:
            return ("ub", UB_BADVAL, s1)
        return ("ok", v, s1)
    if tk == "goto":
        return eval_blocks(k, prog, fn, l1, s1, t[1], uw1)
    if tk == "unreach":
        return ("ub", UB_UNREACH, s1)
    if tk == "resume":
        return ("panicked", uw1[0], uw1[1], uw1[2], s1)
    if tk == "switchInt":
        tg = switch_tag_of(eval_r(s1, l1, t[1]))
        if tg is None:
            return ("ub", UB_BADVAL, s1)
        return eval_blocks(k, prog, fn, l1, s1, switch_target(tg, t[2], t[3]), uw1)
    if tk == "assertTerm":
        v = eval_r(s1, l1, t[1])
        if v is None or v[0] != "b":
            return ("ub", UB_BADVAL, s1)
        if v[1]:
            return eval_blocks(k, prog, fn, l1, s1, t[2], uw1)
        pc = PC_ASSERT_BASE + cur
        return handle_unwind_to_target(k, prog, fn, l1, s1, uw1, t[3], pc, uw1[1], uw1[2])
    if tk == "dropT":
        dr = do_drop(s1, l1, t[1], t[2])
        if dr[0] == "dub":
            return ("ub", dr[1], dr[2])
        uw2 = (uw1[0], uw1[1], uw1[2] + [t[2][0]])
        return eval_blocks(k, prog, fn, dr[1], dr[2], t[3], uw2)
    if tk == "callA":
        ck, args, dest, target_opt, uwT = t[1], t[2], t[3], t[4], t[5]
        vals = eval_r_list(s1, l1, args)
        if vals is None:
            return ("ub", UB_BADVAL, s1)
        if ck[0] == "ctFuncA":
            cfid = ck[1]
            cfn = find_mfunc(cfid, prog)
            if cfn is None:
                return ("ub", UB_BADVAL, s1)
            clocs = bind_params(cfn[1], vals)
            if clocs is None:
                return ("ub", UB_BADVAL, s1)
            cr = eval_blocks(k, prog, cfn, clocs, s1, cfn[2], init_uw())
            if cr[0] == "ok":
                if target_opt[0] != "some":
                    return ("ub", UB_BADVAL, cr[2])
                return eval_blocks(k, prog, fn, set_local(l1, dest, cr[1]), cr[2], target_opt[1], uw1)
            if cr[0] == "ub":
                return ("ub", cr[1], cr[2])
            if cr[0] == "outOfBudget":
                return ("outOfBudget", cr[1])
            if cr[0] == "terminated":
                return ("terminated", cr[1], cr[2])
            # panicked: ('panicked', pc, cb, ds, s2)
            _, pc, cb, ds, s2 = cr
            # pass cbs/drops to handle_unwind_to_target, but uContinue should preserve cb/ds
            if uwT[0] == "uContinue":
                return ("panicked", pc, cb, ds, s2)
            return handle_unwind_to_target(k, prog, fn, l1, s2, uw1, uwT, pc, cb, ds)
        cr = eval_nonfn_call(ck, vals, dest, l1, s1)
        if cr[0] == "cok":
            _, rv, locs2, s2 = cr
            if target_opt[0] != "some":
                return ("ub", UB_BADVAL, s2)
            return eval_blocks(k, prog, fn, set_local(locs2, dest, rv), s2, target_opt[1], uw1)
        if cr[0] == "cub":
            return ("ub", cr[1], cr[2])
        if cr[0] == "cterm":
            return ("terminated", cr[1], cr[2])
        # cpan: ('cpan', code, cbs, drops, s)
        _, pc, cbs, drops, s2 = cr
        return handle_unwind_to_target(k, prog, fn, l1, s2, uw1, uwT, pc, cbs, drops)
    raise RuntimeError(f"unknown term {tk}")


def init_locals(fn, vals):
    return bind_params(fn[1], vals)


def eval_fn(prog, fuel, fid, s, args):
    fn = find_mfunc(fid, prog)
    if fn is None:
        return ("ub", UB_BADVAL, s)
    l0 = init_locals(fn, args)
    if l0 is None:
        return ("ub", UB_BADVAL, s)
    return eval_blocks(fuel, prog, fn, l0, s, fn[2], init_uw())


# ---------------- Initial environment builders & reference spec ----------------

def words_at(base, xs):
    return [(base + 8 * j, ("u", w & MASK)) for j, w in enumerate(xs)]


def undef_words_at(base, n_from, n_to):
    return [(base + 8 * j, ("undef",)) for j in range(n_from, n_to)]


def vec_val_a(base, cap, xs_len):
    inner = ("prod", [("ptr", (base, [], False)), ("u", cap & MASK), ("prod", [])])
    rawvec = ("prod", [inner, ("prod", [])])
    return ("prod", [rawvec, ("u", xs_len & MASK)])


def tri_val_a(bit_len, ones_base, ones_cap, ones_len, unk_opt_triple):
    # unk_opt_triple: None or (base, cap, len)
    uv = ("opt", None if unk_opt_triple is None else vec_val_a(*unk_opt_triple))
    return ("prod", [("u", bit_len & MASK), vec_val_a(ones_base, ones_cap, ones_len), uv])


def build_side_entries(bit_len, tri_addr, ones_base, ones_words, ones_cap, unk_base, unk_words_or_none, unk_cap):
    uo_tri = None if unk_words_or_none is None else (unk_base, unk_cap, len(unk_words_or_none))
    tri = tri_val_a(bit_len, ones_base, ones_cap, len(ones_words), uo_tri)
    live = []
    mem = [(tri_addr, tri)]
    if ones_cap > 0:
        live.append((ones_base, ones_cap * 8))
        mem += words_at(ones_base, ones_words)
        mem += undef_words_at(ones_base, len(ones_words), ones_cap)
    if unk_words_or_none is not None and unk_cap > 0:
        live.append((unk_base, unk_cap * 8))
        mem += words_at(unk_base, unk_words_or_none)
        mem += undef_words_at(unk_base, len(unk_words_or_none), unk_cap)
    return tri, live, mem


def make_init_s_and_args(bit_len_self, ones_self, unk_self, cap_self_unk, bit_len_other, ones_other, unk_other, cap_other_unk, alg_tag):
    # fixed layout addresses (all < HEAP_LO and mutually disjoint)
    T_SELF = 0x10000
    T_OTHER = 0x20000
    DO_SELF = 0x100000      # up to 0x100000 bytes below next
    DU_SELF = 0x400000
    DO_OTHER = 0x700000
    DU_OTHER = 0xA00000
    # verify disjointness by bounds (buffers sized generously within 0x300000 spacing = 393216 words!)
    assert 8 * max(len(ones_self), 1) < (DU_SELF - DO_SELF)
    assert 8 * max(len(ones_other), 1) < (DU_OTHER - DO_OTHER)
    # Vec cap for ones can be exact len (or len when 0 -> 0)
    cap_ones_self = len(ones_self)
    cap_ones_other = len(ones_other)
    cap_unk_self = (len(unk_self) if unk_self is not None else 0) if cap_self_unk is None else cap_self_unk
    cap_unk_other = (len(unk_other) if unk_other is not None else 0) if cap_other_unk is None else cap_other_unk

    _, live1, mem1 = build_side_entries(bit_len_self, T_SELF, DO_SELF, ones_self, cap_ones_self, DU_SELF, unk_self, cap_unk_self)
    _, live2, mem2 = build_side_entries(bit_len_other, T_OTHER, DO_OTHER, ones_other, cap_ones_other, DU_OTHER, unk_other, cap_unk_other)
    s0 = (mem1 + mem2, live1 + live2, HEAP_LO, [], [])
    args = [("ptr", (T_SELF, [], False)), ("ptr", (T_OTHER, [], False)), ("en", alg_tag, [])]
    meta = {
        "T_SELF": T_SELF, "T_OTHER": T_OTHER, "DO_SELF": DO_SELF, "DU_SELF": DU_SELF,
        "DO_OTHER": DO_OTHER, "DU_OTHER": DU_OTHER,
        "init_live": live1 + live2,
        "ones_self_base": DO_SELF, "unk_self_base": DU_SELF if unk_self is not None else None,
        "ones_other_base": DO_OTHER, "unk_other_base": DU_OTHER if unk_other is not None else None,
        "cap_self_unk": cap_unk_self, "cap_ones_self": cap_ones_self,
    }
    return s0, args, meta


def spec_last_mask(bit_len):
    r = bit_len % 64
    return MASK if r == 0 else ((1 << r) - 1)


def spec_mask_of(w_idx, bit_len, last_m):
    words = (bit_len + 63) // 64
    return last_m if (w_idx + 1 == words) else MASK


def spec_word_and(o1, o2, x1, x2, m, alg_tag):
    # alg_tag: 0=Kleene, 1=Lukasiewicz, 2=Bochvar (from algebra.rs declaration order)
    if alg_tag == 2:
        x_out = (x1 | x2) & m & MASK
        o_out = (o1 & o2) & (~x_out & MASK) & m & MASK
        return o_out, x_out
    f1 = (~o1) & (~x1) & MASK
    f2 = (~o2) & (~x2) & MASK
    o_out = (o1 & o2) & m & MASK
    f_out = (f1 | f2) & m & MASK
    x_out = (~(o_out | f_out)) & m & MASK
    return o_out, x_out


def spec_word_or(o1, o2, x1, x2, m, alg_tag):
    if alg_tag == 2:
        x_out = (x1 | x2) & m & MASK
        o_out = (o1 | o2) & (~x_out & MASK) & m & MASK
        return o_out, x_out
    f1 = (~o1) & (~x1) & MASK
    f2 = (~o2) & (~x2) & MASK
    o_out = (o1 | o2) & m & MASK
    f_out = (f1 & f2) & m & MASK
    x_out = (~(o_out | f_out)) & m & MASK
    return o_out, x_out


def ref_assign(is_or, ones1, unk1, ones2, unk2, bit_len1, bit_len2, alg_tag):
    # returns dict describing expected result:
    # ('shape_err', bit_len1, bit_len2) or ('ok', new_ones_words, out_unknowns_words_or_None, pushed_x_words)
    if bit_len1 != bit_len2:
        return ("shape_err", bit_len1, bit_len2)
    ones_len = len(ones1)
    mask = spec_last_mask(bit_len1)
    both_bin = unk1 is None and unk2 is None
    pushed = []
    new_ones = []
    for w in range(ones_len):
        o1 = ones1[w]
        o2 = ones2[w]
        x1 = 0 if unk1 is None else unk1[w]
        x2 = 0 if unk2 is None else unk2[w]
        m = spec_mask_of(w, bit_len1, mask)
        o, x = (spec_word_or if is_or else spec_word_and)(o1, o2, x1, x2, m, alg_tag)
        new_ones.append(o)
        if not both_bin:
            pushed.append(x)
    if both_bin:
        out_unk = None
    else:
        out_unk = None if all(x == 0 for x in pushed) else pushed
    return ("ok", new_ones, out_unk, pushed)


# ---------------- Run parser & interpreter on slices ----------------

def main():
    raws = {k: (DATA_DIR / f"{k}.mir").read_text(encoding="utf-8") for k in ("and", "or", "repl")}
    lines = {k: [trim_n([ord(c) for c in s]) for s in raws[k].split("\n")] for k in raws}

    global SPECIAL_CONSTS

    # Cleaner: use exact token start positions from a lexer variant that returns positions
    def lex_with_pos(s):
        # wrap lex_line_n by recording start char offset per token using same rules
        cs = [ord(c) for c in s]
        res = []
        i, n = 0, len(cs)
        fuel = len(cs) + 16
        # produce tokens with start index by simulating lex_aux_n loop step by step
        acc = []
        starts = []
        while True:
            if fuel <= 0:
                toks = acc + [T_BAD]
                st = starts + [-1]
                return list(zip(st, toks))
            if i >= n:
                toks = acc
                st = starts
                return list(zip(st, toks))
            c = cs[i]
            start_i = i
            if is_space_n(c):
                i += 1; fuel -= 1; continue
            if c == 45:
                if i + 1 < n and cs[i + 1] == 62:
                    acc.append(T_ARROW); starts.append(start_i); i += 2; fuel -= 1; continue
                return [(-1, T_BAD)]
            if c == 34:
                i += 1
                while i < n and cs[i] != 34:
                    i += 2 if cs[i] == 92 else 1
                i = i + 1 if i < n else i
                acc.append(T_STR); starts.append(start_i); fuel -= 1; continue
            if c == 39:
                if i + 1 < n and is_alpha_n(cs[i + 1]):
                    _, after = read_word_n_aux(cs[i + 1:], [cs[i + 1]])
                    i = n - len(after)
                    acc.append(tkw("kwOther")); starts.append(start_i); fuel -= 1; continue
                return [(-1, T_BAD)]
            if c == 95:
                if i + 1 < n and is_digit_n(cs[i + 1]):
                    num, after = read_digits_n(0, cs[i + 1:])
                    i = n - len(after)
                    acc.append(tloc(num)); starts.append(start_i); fuel -= 1; continue
                w, after = read_word_n_aux(cs[i:], [])
                i = n - len(after)
                acc.append(tkw(kw_of_codes_ref(w))); starts.append(start_i); fuel -= 1; continue
            if is_digit_n(c):
                num, after_d = read_digits_n(0, cs[i:])
                after_s = skip_suffix_n(after_d)
                i = n - len(after_s)
                acc.append(tnum(num)); starts.append(start_i); fuel -= 1; continue
            if is_alpha_n(c):
                w, after = read_word_n_aux(cs[i:], [])
                i = n - len(after)
                bn = parse_bb_word_n(w)
                acc.append(tbb(bn) if bn is not None else tkw(kw_of_codes_ref(w)))
                starts.append(start_i); fuel -= 1; continue
            sym_map = {40: T_LP, 41: T_RP, 91: T_LB, 93: T_RB, 123: T_LC, 125: T_RC, 44: T_COMMA,
                       59: T_SEMI, 46: T_DOT, 42: T_STAR, 38: T_AMP, 33: T_BANG, 61: T_EQS, 58: T_COLON,
                       60: T_LTS, 62: T_GTS}
            if c in sym_map:
                acc.append(sym_map[c]); starts.append(start_i); i += 1; fuel -= 1; continue
            return [(-1, T_BAD)]

    def span_for_anchor(line_s, anchor, end_marker, trim_end=0):
        toks_pos = lex_with_pos(line_s)
        ai = None
        for idx, (pos, t) in enumerate(toks_pos):
            if line_s.startswith(anchor, pos):
                ai = idx
                break
        assert ai is not None, (anchor, line_s)
        pref_tokens = [t for _, t in toks_pos[ai:]]
        # find first end_marker sequence in pref_tokens
        for j in range(len(pref_tokens) - len(end_marker) + 1):
            if pref_tokens[j:j + len(end_marker)] == list(end_marker):
                return tuple(pref_tokens[:j + len(end_marker) - trim_end])
        raise AssertionError("end marker not found")

    align_tuples = set()
    zrv_tuples = set()
    ztr_tuples = set()
    for k in ("and", "or", "repl"):
        for s_line in raws[k].split("\n"):
            if "const std::mem::Alignment {{" in s_line:
                align_tuples.add(span_for_anchor(s_line, "const std::mem::Alignment {{", [T_RC, T_RC]))
            if "const alloc::raw_vec::RawVecInner {{" in s_line:
                zrv_tuples.add(span_for_anchor(s_line, "const alloc::raw_vec::RawVecInner {{", [T_RC, T_RC, T_RP], trim_end=1))
            if "const TryReserveError {{ kind: CapacityOverflow }}" in s_line:
                ztr_tuples.add(span_for_anchor(s_line, "const TryReserveError {{ kind: CapacityOverflow }}", [T_RC, T_RC]))

    assert len(align_tuples) == 1 and len(zrv_tuples) == 1 and len(ztr_tuples) == 1, (len(align_tuples), len(zrv_tuples), len(ztr_tuples))
    ALIGN8_FULL = list(next(iter(align_tuples)))
    ZRV_FULL = list(next(iter(zrv_tuples)))
    ZTR_FULL = list(next(iter(ztr_tuples)))
    SPECIAL_CONSTS = [
        (ALIGN8_FULL, ("constAlign8",)),
        (ZRV_FULL, ("prod3", ("ptrConst", DANGLING_U64_PTR), ("constN", 0), ("constUnit",))),
        (ZTR_FULL, ("prod1", ("en0", 0))),
    ]

    # Save special const token lists for Lean generation
    (DATA_DIR / "special_const_tokens.json").write_text(json.dumps({
        "ALIGN8_FULL": ALIGN8_FULL,
        "ZRV_FULL": ZRV_FULL,
        "ZTR_FULL": ZTR_FULL,
    }, indent=2), encoding="utf-8", newline="\n")

    funcs = {}
    for k, fid in [("and", FID_AND), ("or", FID_OR), ("repl", FID_REPL)]:
        f = parse_mir_alloc_codes(fid, lines[k])
        assert f is not None, f"parse failed for {k}"
        funcs[k] = f
        print(f"Parsed {k}: fid={f[0]} params={f[1]} entry={f[2]} blocks={len(f[3])} stmts={sum(len(b[2]) for b in f[3])}")

    prog = [funcs["and"], funcs["or"], funcs["repl"]]

    # Test shape errors symbolically over many lengths/lists
    rng = random.Random(20261225)
    shape_err_cases = 0
    for (l1, l2) in [(0, 1), (1, 0), (63, 64), (64, 63), (100, 200), (129, 1), (5, 7)]:
        for alg in (0, 1, 2):
            o1 = [rng.getrandbits(64) for _ in range((l1 + 63) // 64)]
            o2 = [rng.getrandbits(64) for _ in range((l2 + 63) // 64)]
            u1 = None if rng.random() < 0.5 else [rng.getrandbits(64) for _ in range(len(o1))]
            u2 = None if rng.random() < 0.5 else [rng.getrandbits(64) for _ in range(len(o2))]
            for fname, fid in [("and", FID_AND), ("or", FID_OR)]:
                s0, args, meta = make_init_s_and_args(l1, o1, u1, None, l2, o2, u2, None, alg)
                res = eval_fn(prog, 200, fid, s0, args)
                assert res[0] == "ok", (fname, l1, l2, res)
                exp = ("en", 1, [("prod", [("u", l1 & MASK), ("u", l2 & MASK)])])
                assert res[1] == exp, (fname, res[1], exp)
                assert res[2] == s0, f"{fname} shape error mutated state!"
                shape_err_cases += 1
    print(f"Shape error checks PASSED: {shape_err_cases} cases (Result::Err(ShapeError), state 100% unchanged).")

    # Main functional + heap safety test sweep
    def run_and_check(is_or, bit_len, ones1, unk1, ones2, unk2, alg_tag, label=""):
        fname = "or" if is_or else "and"
        fid = FID_OR if is_or else FID_AND
        s0, args, meta = make_init_s_and_args(bit_len, ones1, unk1, None, bit_len, ones2, unk2, None, alg_tag)
        ref = ref_assign(is_or, ones1, unk1, ones2, unk2, bit_len, bit_len, alg_tag)
        assert ref[0] == "ok"
        _, exp_ones, exp_unk, pushed = ref
        res = eval_fn(prog, 5000 + 100 * len(ones1), fid, s0, args)
        assert res[0] == "ok", f"{label} {fname} failed to return ok: got {res[0]} info {str(res)[:300]}"
        _, rv, s_fin = res
        # Return value must be Result::Ok(()) = ('en', 0, [('prod', [])])
        assert rv == ("en", 0, [("prod", [])]), f"{label} unexpected rv {rv}"
        # self.len unchanged
        T = meta["T_SELF"]
        tri_fin = lookup_l(s_fin[S_MEM], T)
        assert tri_fin[0] == "prod" and tri_fin[1][0] == ("u", bit_len & MASK), "self.len modified"
        # ones words updated to exp_ones at DO_SELF; ones Vec len/cap unchanged
        DO = meta["DO_SELF"]
        for i, w in enumerate(exp_ones):
            got = lookup_l(s_fin[S_MEM], DO + 8 * i)
            assert got == ("u", w & MASK), f"{label} ones[{i}] got {got} exp {w}"
        assert tri_fin[1][1] == vec_val_a(DO, len(ones1), len(ones1)), "self.ones Vec header changed"
        # other unchanged: self TriVec for other at T_OTHER and its slices & live entries preserved
        T2 = meta["T_OTHER"]
        tri_other_fin = lookup_l(s_fin[S_MEM], T2)
        tri_other_init = lookup_l(s0[S_MEM], T2)
        assert tri_other_fin == tri_other_init, "other TriVec modified!"
        for i, w in enumerate(ones2):
            assert lookup_l(s_fin[S_MEM], meta["DO_OTHER"] + 8 * i) == ("u", w & MASK), "other.ones modified"
        if unk2 is not None:
            for i, w in enumerate(unk2):
                assert lookup_l(s_fin[S_MEM], meta["DU_OTHER"] + 8 * i) == ("u", w & MASK), "other.unknowns modified"
        # unknowns header & contents + heap alloc/dealloc accounting
        expected_live = []
        for (b, sz) in s0[S_LIVE]:
            # remove old self.unknowns buffer if it existed and was freed
            if meta["unk_self_base"] is not None and b == meta["unk_self_base"]:
                continue
            expected_live.append((b, sz))
        u_fin = tri_fin[1][2]
        if exp_unk is None:
            assert u_fin == ("opt", None), f"{label} expected None unknowns, got {u_fin}"
            # new_unknowns buffer (if allocated) must ALSO have been freed (in freeLog, not live)
        else:
            NU = s_fin  # find new unknowns base from tri_fin
            # extract ptr base from u_fin
            pc = vec_ptr_cap(u_fin[1])
            assert pc is not None, "Some unknowns not a Vec"
            nbase, ncap = pc
            assert ncap >= len(ones1), f"new unknowns cap {ncap} < ones_len {len(ones1)}"
            assert nbase >= HEAP_LO, f"new unknowns base {nbase} not from allocator"
            expected_live.append((nbase, ncap * 8))
            for i, w in enumerate(exp_unk):
                assert lookup_l(s_fin[S_MEM], nbase + 8 * i) == ("u", w & MASK), f"{label} unknowns[{i}] mismatch"
            assert tri_fin[1][2] == ("opt", vec_val_a(nbase, ncap, len(exp_unk))), "unknowns Vec len field mismatch"
        assert sorted(s_fin[S_LIVE]) == sorted(expected_live), (
            f"{label} live set mismatch: got {s_fin[S_LIVE]} expected {expected_live}"
        )
        # allocations count: 0 if both unknowns None else 1 on normal path
        both_bin = unk1 is None and unk2 is None
        exp_allocs = 0 if (both_bin or len(ones1) == 0) else 1
        assert len(s_fin[S_ALOG]) == exp_allocs, f"{label} allocLog len {len(s_fin[S_ALOG])} != {exp_allocs}"
        # every freeLog entry was either an initial live buffer (freed once) or a freshly allocated block
        init_live_set = set(s0[S_LIVE])
        alloc_set = set(s_fin[S_ALOG])
        seen_frees = set()
        for fr in s_fin[S_FLOG]:
            assert fr not in seen_frees, f"double free recorded {fr}"
            seen_frees.add(fr)
            assert fr in init_live_set or fr in alloc_set, f"free of never-allocated block {fr}"
        # no cross-fn param corruption: check freeLog count consistency
        # total freed + still live original = all originally live blocks
        fin_bases = [p[0] for p in s_fin[S_LIVE]]
        free_bases = [p[0] for p in s_fin[S_FLOG]]
        for (ib, _isz) in s0[S_LIVE]:
            assert (1 if ib in fin_bases else 0) + (1 if ib in free_bases else 0) == 1, "initial block neither live nor singly-freed"
        for (ab, _asz) in s_fin[S_ALOG]:
            assert (1 if ab in fin_bases else 0) + (1 if ab in free_bases else 0) == 1, "allocated block neither live nor singly-freed"
        return True

    n_ok = 0
    lengths = [0, 1, 2, 3, 63, 64, 65, 66, 127, 128, 129, 191, 192, 193, 255, 256, 257]
    unk_modes = ["none", "zero", "nonzero", "mixed"]
    patterns = ["zero", "ones", "alt", "rand"]
    for is_or in (False, True):
        for alg in (0, 1, 2):
            for ln in lengths:
                nw = (ln + 63) // 64
                for m1 in ["none", "some"]:
                    for m2 in ["none", "some"]:
                        # skip both None with many patterns only once for speed? keep all - small!
                        for pat in patterns:
                            rng2 = random.Random(1000 + ln * 7 + alg * 13 + (1 if is_or else 0) + (100 if m1 == "some" else 0) + (1000 if m2 == "some" else 0))
                            def mkw(pat):
                                if pat == "zero": return [0] * nw
                                if pat == "ones": return [MASK] * nw
                                if pat == "alt": return [0x5555555555555555 if i % 2 == 0 else 0xAAAAAAAAAAAAAAAA for i in range(nw)]
                                return [rng2.getrandbits(64) for _ in range(nw)]
                            ones1 = mkw(pat)
                            ones2 = mkw("rand" if pat == "alt" else ("alt" if pat == "ones" else pat))
                            unk1 = None if m1 == "none" else mkw("zero" if pat == "zero" else ("rand" if pat == "rand" else pat))
                            unk2 = None if m2 == "none" else mkw("zero" if pat == "zero" else ("alt" if pat == "alt" else pat))
                            run_and_check(is_or, ln, ones1, unk1, ones2, unk2, alg, f"L{ln}m{m1}{m2}p{pat}")
                            n_ok += 1

    # Random fuzz cases including non-standard ones lengths (padded words with bits beyond bit_len masked off)
    for i in range(400):
        bit_len = rng.randint(0, 600)
        nw = (bit_len + 63) // 64 + (1 if (i % 7 == 0 and bit_len > 0) else 0)  # padded extra word for every 7th case
        alg = rng.choice([0, 1, 2])
        is_or = bool(rng.randint(0, 1))
        ones1 = [rng.getrandbits(64) for _ in range(nw)]
        ones2 = [rng.getrandbits(64) for _ in range(nw)]
        # force trailing bits outside bit_len to nonzero sometimes to test mask_of masking
        if bit_len % 64 != 0 and nw > 0 and i % 3 == 0:
            ones1[-1] |= MASK
        u1 = None if rng.random() < 0.4 else [rng.getrandbits(64) if rng.random() < 0.5 else 0 for _ in range(nw)]
        u2 = None if rng.random() < 0.4 else [rng.getrandbits(64) if rng.random() < 0.5 else 0 for _ in range(nw)]
        if i % 5 == 0 and u1 is not None and u2 is not None:
            # force all pushed x to be 0 sometimes: make unknown planes disjoint so and gives x=0
            u2 = [x & 0 for x in u1]  # unk2 = 0 -> x1 & x2 = 0 for and
        run_and_check(is_or, bit_len, ones1, u1, ones2, u2, alg, f"fuzz{i}")
        n_ok += 1

    print(f"NORMAL END-TO-END MIR RUNS PASSED: {n_ok} cases (and_assign & or_assign on real parsed MIR, exact ones words, exact unknowns Some/None & words, other untouched, live set exact leak-free, alloc/free logs consistent)!")

    # Negative UB tests: double-free / invalid-free / drop moved-out
    # 1. Direct dropTerm on non-live Vec: construct tiny MirAlloc Func dropping a local Vec whose buffer is NOT in live
    fake_vec = vec_val_a(0x500000, 4, 4)
    l_fake = [(2, fake_vec)]
    dr = do_drop(s_fin if False else (words_at(0x500000, [1, 2, 3, 4]), [], HEAP_LO, [], []), l_fake, "dkVec", (2, []))
    assert dr[0] == "dub" and dr[1] == UB_FREE_INVALID, dr
    # 2. Valid drop then second drop -> second must fail
    s_v = (words_at(0x500000, [1, 2, 3, 4]), [(0x500000, 32)], HEAP_LO, [], [])
    d1 = do_drop(s_v, l_fake, "dkVec", (2, []))
    assert d1[0] == "dok", d1
    d2 = do_drop(d1[2], d1[1], "dkVec", (2, []))
    assert d2[0] == "dub" and d2[1] == UB_DROP_BADVAL, d2  # place was set to .undef -> dropping uninit place is UB
    # True double-free via aliased owner slot 3 still holding valid Vec struct after slot 2's buffer freed:
    l_alias = [(2, fake_vec), (3, fake_vec)]
    da1 = do_drop(s_v, l_alias, "dkVec", (2, []))
    assert da1[0] == "dok"
    da2 = do_drop(da1[2], da1[1], "dkVec", (3, []))
    assert da2[0] == "dub" and da2[1] == UB_FREE_INVALID, da2  # UB_FREE_INVALID (900021) allocator live-table double-free detection
    # 3. Use-after-free via pointer read: allocate buffer, free it, then read word -> mem is .undef and live check fails
    s_m0 = ([], [], HEAP_LO, [], [])
    b_alloc, s_m1 = malloc_block(s_m0, 32, 8)
    s_m2 = free_block(s_m1, b_alloc, 32)
    assert s_m2 is not None
    assert lookup_l(s_m2[S_MEM], b_alloc) == ("undef",)
    assert not heap_addr_ok(s_m2[S_LIVE], b_alloc)
    print("NEGATIVE HEAP SAFETY CHECKS PASSED (invalid free rejected, drop-after-drop rejected, freed heap words .undef & not live).")

    # Direct grow_one tests matching native Rust measured capacities
    native_expected = [(0, 4), (1, 4), (2, 4), (3, 6), (4, 8), (5, 10), (7, 14), (8, 16), (10, 20), (16, 32), (17, 34), (64, 128), (100, 200)]
    for c_req, exp_post in native_expected:
        base_old = 0x800000
        words = [1000 + i for i in range(c_req)]
        rv_init = ("prod", [vec_val_a(base_old, c_req, c_req)[1][0], ("u", c_req & MASK)]) if False else None
        # local slot 5 holds Vec with cap=c_req, len=c_req; grow via RawVec ref path [field 0]
        rawvec_val = vec_val_a(base_old, c_req, c_req)[1][0]
        vecv = vec_val_a(base_old, c_req, c_req)
        s_old = (words_at(base_old, words), ([(base_old, c_req * 8)] if c_req > 0 else []), HEAP_LO, [], [])
        locs_old = [(5, vecv)]
        r_raw = (5, [("field", 0)], True)  # PRef to local 5 field 0 (RawVec buf)
        cr = grow_one_call(99, locs_old, s_old, r_raw)
        assert cr[0] == "cok", (c_req, cr)
        _, _, locs_new, s_new = cr
        vec_after = lookup_l(locs_new, 5)
        assert vec_after[0] == "prod"
        inner_after = vec_after[1][0][1][0]
        new_ptr_val = inner_after[1][0][1][0]
        new_cap_after = inner_after[1][1][1]
        assert new_cap_after == exp_post, (c_req, new_cap_after, exp_post)
        assert lookup_l(s_new[S_LIVE], base_old) if False else True
        assert all(p[0] != base_old for p in s_new[S_LIVE]), "old block still live after grow"
        assert (new_ptr_val, exp_post * 8) in s_new[S_LIVE], "new block not live with newCap*8 size"
        for i, w in enumerate(words):
            assert lookup_l(s_new[S_MEM], new_ptr_val + 8 * i) == ("u", w), "element not preserved by grow copy"
        # len in Vec header preserved (c_req)
        assert vec_after[1][1] == ("u", c_req & MASK)
    print(f"DIRECT grow_one MODEL CHECKS PASSED on all {len(native_expected)} native-measured capacities (cap formula max(2*cap,4), elements preserved, len preserved, old freed, new live).")


if __name__ == "__main__":
    main()
