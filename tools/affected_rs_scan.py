#!/usr/bin/env python3
"""tools/affected.py 的 Rust `mod` 目标可达性扫描器。

只做纯源码分析（注释/字符串剥离、`mod` 声明解析、目标树遍历），不调用 cargo；
通过 ``from affected_rs_scan`` 供 `affected.py` 复用，避免单文件职责混杂。
"""

import os
import re


def norm(p):
    return p.replace("\\", "/")


MAX_WALK_FILES = 5000

_KIND_ORDER = {"lib": 0, "bin": 1, "test": 2, "example": 3, "bench": 4}
MOD_TOKEN = re.compile(r"\bmod\b")
RS_IDENT = re.compile(r"\s*((?:r#)?[A-Za-z_][A-Za-z0-9_]*)")


class _WalkCap(Exception):
    """Raised when the walker exceeds its file-read budget; aborts the whole pass."""


def _string_start(text, i):
    """(hash_count, quote_index) when a Rust string literal starts at i, else None.
    Covers "..." and b"...", r"..." and r#"..."# (with the br#"..."# combination)."""
    n = len(text)
    if text[i] == '"':
        return 0, i
    if text[i] == "b":
        j = i + 1
        if j < n and text[j] == "r":
            j += 1
        elif j < n and text[j] == '"':
            return 0, j
        else:
            return None
    elif text[i] == "r":
        j = i + 1
    else:
        return None
    k = j
    while k < n and text[k] == "#":
        k += 1
    if k < n and text[k] == '"':
        return k - j, k
    return None


def strip_rs(text):
    """Length-preserving blanking of comments and string/char literal contents.

    Offsets in the result map 1:1 onto the source, so a literal value such as the
    #[path = "..."] string can be re-read from the original text at the same span.
    Lifetimes ('a) are left alone -- they never hide tokens the walker looks for."""
    n = len(text)
    buf = list(text)
    i = 0
    while i < n:
        c = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if c == "/" and nxt == "/":
            j = text.find("\n", i)
            j = n if j < 0 else j
            while i < j:
                buf[i] = " "
                i += 1
            continue
        if c == "/" and nxt == "*":
            depth = 1
            buf[i] = buf[i + 1] = " "
            i += 2
            while i < n and depth:
                if text.startswith("/*", i):
                    depth += 1
                    buf[i] = buf[i + 1] = " "
                    i += 2
                elif text.startswith("*/", i):
                    depth -= 1
                    buf[i] = buf[i + 1] = " "
                    i += 2
                else:
                    if text[i] != "\n":
                        buf[i] = " "
                    i += 1
            continue
        if c in ('"', "r", "b") and not (i > 0 and (text[i - 1].isalnum() or text[i - 1] == "_")):
            st = _string_start(text, i)
            if st is not None:
                hashes, qpos = st
                j = qpos + 1
                if hashes:
                    term = '"' + "#" * hashes
                    k = text.find(term, j)
                    k = n if k < 0 else k + len(term)
                else:
                    k = j
                    while k < n:
                        if text[k] == "\\":
                            k += 2
                            continue
                        if text[k] == '"':
                            k += 1
                            break
                        k += 1
                while i < k:
                    if text[i] != "\n":
                        buf[i] = " "
                    i += 1
                continue
        if c == "'":
            if nxt == "\\":
                k = i + 2
                while k < n and text[k] != "'":
                    k += 1
                for t in range(i + 1, min(k, n)):
                    buf[t] = " "
                i = k + 1
                continue
            if i + 2 < n and text[i + 2] == "'":
                buf[i + 1] = " "
                i += 3
                continue
            i += 1
            continue
        i += 1
    return "".join(buf)


def _skip_ws_back(s, j):
    while j >= 0 and s[j] in " \t\r\n":
        j -= 1
    return j


def _attrs_before(s, pos):
    """Span of the attribute chain (plus any `pub` visibility) immediately before pos.
    Inner attributes (#![...]) terminate the scan without being collected."""
    i = pos
    first = None
    while True:
        j = _skip_ws_back(s, i - 1)
        if j >= 2 and s[j - 2:j + 1] == "pub" and (j == 2 or not (s[j - 3].isalnum() or s[j - 3] == "_")):
            j = _skip_ws_back(s, j - 3)
        elif j >= 0 and s[j] == ")":
            # pub(crate) / pub(in path): skip the parenthesised restriction
            depth, k = 0, j
            while k >= 0:
                if s[k] == ")":
                    depth += 1
                elif s[k] == "(":
                    depth -= 1
                    if depth == 0:
                        break
                k -= 1
            if k < 0:
                break
            j2 = _skip_ws_back(s, k - 1)
            if j2 >= 2 and s[j2 - 2:j2 + 1] == "pub":
                j = _skip_ws_back(s, j2 - 3)
            else:
                break
        if j < 0 or s[j] != "]":
            break
        depth, k = 0, j
        while k >= 0:
            if s[k] == "]":
                depth += 1
            elif s[k] == "[":
                depth -= 1
                if depth == 0:
                    break
            k -= 1
        if k < 0:
            break
        m = _skip_ws_back(s, k - 1)
        if m < 0 or s[m] != "#":
            break
        if m >= 1 and s[m - 1] == "!":
            break
        first = m
        i = m
    if first is None:
        return None
    return (first, pos)


def _scan_mods(stripped, raw, offset=0):
    """Mod declarations at one nesting level. Inline bodies are scanned recursively;
    `offset` maps slice positions back onto the raw source for #[path] extraction."""
    mods = []
    for m in MOD_TOKEN.finditer(stripped):
        nm = RS_IDENT.match(stripped, m.end())
        if not nm:
            continue
        name = nm.group(1)
        if name.startswith("r#"):
            name = name[2:]
        j = nm.end()
        while j < len(stripped) and stripped[j] in " \t\r\n":
            j += 1
        if j >= len(stripped):
            continue
        children = None
        if stripped[j] == ";":
            kind = "file"
        elif stripped[j] == "{":
            depth, k = 0, j
            while k < len(stripped):
                if stripped[k] == "{":
                    depth += 1
                elif stripped[k] == "}":
                    depth -= 1
                    if depth == 0:
                        break
                k += 1
            if depth != 0:
                continue
            kind = "inline"
            children = _scan_mods(stripped[j + 1:k], raw, offset + j + 1)
        else:
            continue
        span = _attrs_before(stripped, m.start())
        attrs = stripped[span[0]:m.start()] if span else ""
        cfg_test = bool(re.search(r"\bcfg\s*\(\s*test\s*\)", attrs))
        cfg_any = bool(re.search(r"\bcfg\s*\(", attrs))
        cfg_attr = bool(re.search(r"\bcfg_attr\b", attrs))
        path_value = None
        if re.search(r"\bpath\s*=", attrs):
            pm = (re.search(r'path\s*=\s*"([^"]*)"', raw[span[0] + offset:m.start() + offset])
                  if span else None)
            # Empty string means "present but not a plain literal": unresolvable.
            path_value = pm.group(1) if pm else ""
        mods.append({"name": name, "kind": kind, "cfg_test": cfg_test, "cfg_any": cfg_any,
                     "cfg_attr": cfg_attr, "path": path_value, "children": children})
    return mods


def _parse_rs_file(path, cache, counted, max_files):
    np = norm(os.path.abspath(path))
    info = cache.get(np)
    if info is not None:
        return info
    counted[0] += 1
    if counted[0] > max_files:
        raise _WalkCap()
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            raw = fh.read()
    except OSError:
        cache[np] = None
        return None
    stripped = strip_rs(raw)
    # include!() pastes items (possibly `mod`s from arbitrary paths) -> poison.
    # include_str!/include_bin! expand to literals and cannot declare modules -> inert.
    include_item = re.search(r"\binclude!\s*\(", stripped) is not None
    macro_mod = False
    for mm in re.finditer(r"\bmacro_rules!\s*", stripped):
        j = mm.end()
        while j < len(stripped) and (stripped[j].isalnum() or stripped[j] == "_"):
            j += 1
        while j < len(stripped) and stripped[j] in " \t\r\n":
            j += 1
        if j >= len(stripped) or stripped[j] not in "{([":
            continue
        open_c, close_c = stripped[j], {"{": "}", "(": ")", "[": "]"}[stripped[j]]
        depth, k = 0, j
        while k < len(stripped):
            if stripped[k] == open_c:
                depth += 1
            elif stripped[k] == close_c:
                depth -= 1
                if depth == 0:
                    break
            k += 1
        if depth == 0 and re.search(r"\bmod\b", stripped[j:k + 1]):
            macro_mod = True
    info = {"mods": _scan_mods(stripped, raw), "include": include_item, "macro_mod": macro_mod}
    cache[np] = info
    return info


def _walk_target_tree(root_path, cache, counted, max_files):
    """Reachable set of one target root. Returns (ok, reach, reason):
    reach maps norm-abs file -> test_only (False wins: any non-test path marks the file
    as part of the rlib, so a file reached both ways degrades to the wider answer)."""
    reach = {}
    stack = [("file", root_path, norm(os.path.dirname(os.path.abspath(root_path))), False)]
    while stack:
        kind, payload, base, to = stack.pop()
        if kind == "file":
            np = norm(os.path.abspath(payload))
            prev = reach.get(np)
            if prev is False:
                continue
            if prev and to:
                continue
            reach[np] = bool(to) and prev is not False
            info = _parse_rs_file(payload, cache, counted, max_files)
            if info is None:
                return False, None, f"unreadable source file {payload}"
            fdir = os.path.dirname(os.path.abspath(payload))
            if info["include"]:
                return False, None, f"include!() in {payload}: item-level inclusion is not modelled"
            if info["macro_mod"]:
                return False, None, f"macro_rules! body declares mod in {payload}"
            nxt = []
            for m in info["mods"]:
                r = _follow_mod(m, base, to, fdir, nxt)
                if r:
                    return False, None, r
            stack.extend(nxt)
        else:
            for m in payload:
                r = _follow_mod(m, base, to, None, stack)
                if r:
                    return False, None, r
    return True, reach, None


def _follow_mod(m, base, to, fdir, out):
    """Resolve one mod declaration; append work items to out. Returns a fail reason."""
    if m["cfg_attr"]:
        return (f"cfg_attr on mod {m['name']}: conditional attributes are not modelled")
    child_to = to or m["cfg_test"]
    if m["path"] is not None:
        if not m["path"]:
            return f"#[path] on mod {m['name']}: value is not a plain string literal"
        cands = []
        if fdir:
            cands.append(os.path.join(fdir, norm(m["path"])))
        cands.append(os.path.join(base, norm(m["path"])))
        found = [c for c in cands if os.path.isfile(c)]
        if not found:
            return (f"#[path = \"{m['path']}\"] on mod {m['name']}: no file at any "
                    "resolution base")
        for c in found:
            out.append(("file", c, norm(os.path.dirname(os.path.abspath(c))), child_to))
        return None
    if m["kind"] == "inline":
        out.append(("mods", m["children"], os.path.join(base, m["name"]), child_to))
        return None
    c1 = os.path.join(base, m["name"] + ".rs")
    c2 = os.path.join(base, m["name"], "mod.rs")
    found = [c for c in (c1, c2) if os.path.isfile(c)]
    if not found:
        if m["cfg_any"]:
            # cfg'd out of the build: the file may legitimately not exist.
            return None
        return (f"mod {m['name']}: neither {m['name']}.rs nor {m['name']}/mod.rs found "
                "(macro-generated or virtual module?)")
    for c in found:
        out.append(("file", c, os.path.join(base, m["name"]), child_to))
    return None
