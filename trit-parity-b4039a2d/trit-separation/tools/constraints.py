#!/usr/bin/env python3
"""Repository operation gates with conservative Rust API migration proofs."""
# LANDMINE: misreading a .git directory as a worktree lets a trash entry buy main-line deletion.

import io
import json
import os
import posixpath
import re
import subprocess
import sys

MODES = {"init", "list", "check"}

DEFAULT_RULES = [
    {
        "id": "no-test-deletion", "title": "不许删测试用例（要删必须显式允许）",
        "severity": "block", "scope": ["crates/**/tests/**"], "on": "removed",
        "pattern": r"#\[(test|tokio::test)\]",
        "message": "删掉一个 #[test] 等于静默缩小覆盖，允许的话用 -Allow no-test-deletion 显式说明",
    },
    {
        "id": "unsafe-needs-safety-note", "title": "新增 unsafe 必须同时给出 // SAFETY: 说明",
        "severity": "block", "scope": ["crates/**/src/**"], "on": "added",
        "pattern": r"\bunsafe\b",
        "companion": r"//\s*SAFETY:",
        "message": 'unsafe 本身不是错，"用了 unsafe 却不说为什么安全"才是',
    },
    {
        "id": "public-api-change", "title": "改公开 API 签名要单独放行",
        "severity": "block", "scope": ["crates/**/src/**"], "on": "removed",
        "pattern": r"^\s*pub\s+(async\s+)?(fn|struct|enum|trait|type|const|static)\b",
        "message": "公开面变化会波及所有调用方与集成测试；确认要改就 -Allow public-api-change",
    },
    {
        "id": "forecast-stays-out-of-verdict",
        "title": "预测不进判定层：Verdict/Evidence 文件不许出现 Forecast",
        "severity": "block",
        "scope": ["crates/**/src/verdict.rs", "crates/**/src/evidence.rs", "crates/**/src/**/derive*.rs"],
        "on": "added", "pattern": r"\bForecast\b",
        "message": "Forecast 只许收紧不许放宽，永不进 derive()；一旦出现在判定层就失去独立性",
    },
    {
        "id": "no-debug-output", "title": "src 里不许留 dbg!/println!",
        "severity": "block", "scope": ["crates/**/src/**"], "on": "added",
        "pattern": r"\b(dbg!|println!|eprintln!)",
        "message": "调试输出进库会污染调用方输出，也会拖慢热路径",
    },
    {
        "id": "no-new-unwrap", "title": "新增 unwrap/expect 需要说明（warn 不拦）",
        "severity": "warn", "scope": ["crates/**/src/**"], "on": "added",
        "pattern": r"\.(unwrap|expect)\(",
        "message": "内核里 panic 会打断判定链，宁可返回 Err；确实不会失败的路径请加注释",
    },
    {
        "id": "no-raw-delete", "title": "删已跟踪文件必须先进回收站（清单里要有对应 entry）",
        "severity": "block", "scope": ["**"], "on": "file-deleted",
        "companion": "trash-entry",
        "pattern": r"",
        "message": "裸删 = 内容无处可寻；先 python tools/trash.py put <path> --reason <why>，"
                  "回收站清单里有这条路径的 entry 才放行（命令侧对应 policy 的 DELETION 家族）",
    },
    {
        "id": "main-tree-raw-delete", "title": "主检出（主库）整删已跟踪文件要人批",
        "severity": "block", "scope": ["**"], "on": "file-deleted",
        "pattern": r"",
        "message": "主库整删 = 主线状态被人改走，要人批：-Allow main-tree-raw-delete "
                   "-ApprovalNote \"<谁批的批什么>\" 是唯一放行口，回收站有账不抵扣"
                   "（分支 worktree 上这条不响，走 no-raw-delete）",
    },
]


def parse_args(argv):
    out = {"allow": [], "no_prune": False}
    positional = [x for x in argv if not x.startswith("-")]
    i = 0
    while i < len(argv):
        a = argv[i]
        if not a.startswith("-"):
            i += 1
            continue
        name = a.lstrip("-")
        if name in ("no-prune", "noprune", "NoPrune"):
            out["no_prune"] = True
            i += 1
            continue
        key = {"Mode": "mode", "Root": "root", "Diff": "diff", "Allow": "allow",
               "Commands": "commands", "ApprovalNote": "approval_note",
               "approval-note": "approval_note"}.get(name, name.replace("-", "_").lower())
        val = argv[i + 1] if i + 1 < len(argv) else ""
        if key == "allow":
            out["allow"].extend([x for x in val.replace(",", " ").split() if x])
        else:
            out[key] = val
        i += 2
    if "mode" not in out and positional and positional[0] in MODES:
        out["mode"] = positional[0]
    return out


def glob_to_regex(g):
    """Placeholders first, then escape the literal parts, then swap placeholders back.

    Escaping before replacing was the bug: it turned '**' into '\\*\\*' and the wildcard
    silently stopped matching, so every rule scoped by path quietly skipped -- the rules all
    reported "pass" while checking nothing.
    """
    t = g.replace("**", "ZZDSZZ").replace("*", "ZZSSZZ")
    esc = re.escape(t)
    esc = esc.replace("ZZDSZZ", ".*").replace("ZZSSZZ", "[^/]*")
    return "^" + esc + "$"


def in_scope(path, globs):
    # A single glob and a list of globs are both natural to pass, and iterating a bare
    # string silently turns "crates/**/src/**" into its characters -- every rule would then
    # match nothing and report "pass". Accept both shapes rather than relying on callers.
    if isinstance(globs, str):
        globs = [globs]
    return any(re.search(glob_to_regex(g), path) for g in globs)


def read_text(path):
    if not os.path.exists(path):
        return ""
    with open(path, "r", encoding="utf-8-sig", newline="") as fh:
        return fh.read()


def diff_files(root, diff_file):
    if diff_file:
        raw = read_text(diff_file)
    else:
        p = subprocess.run(["git", "-C", root, "diff", "--unified=0", "HEAD"],
                           capture_output=True, text=True, encoding="utf-8", errors="replace")
        raw = p.stdout + p.stderr
    files = {}
    cur = ""
    pending = ""  # the --- a/<path> of the current header, kept until its +++ line says
                  # whether the file was modified (b/<path>) or deleted (/dev/null)
    for line in raw.split("\n"):
        m = re.match(r"^--- a/(.*)$", line)
        if m:
            pending = m.group(1).strip()
            continue
        if re.match(r"^\+\+\+ /dev/null", line):
            # whole-file deletion: git prints no `+++ b/` line here, so the old parser
            # never registered the file at all and every rule scoped to it silently
            # skipped -- deleting a whole test file would not even trip no-test-deletion
            if pending:
                cur = pending
                files.setdefault(cur, {"added": [], "removed": []})
                files[cur]["deleted"] = True
            pending = ""
            continue
        m = re.match(r"^\+\+\+ b/(.*)$", line)
        if m:
            cur = m.group(1).strip()
            files.setdefault(cur, {"added": [], "removed": []})
            pending = ""
            continue
        if not cur:
            continue
        m = re.match(r"^\+(.*)$", line)
        if m:
            files[cur]["added"].append(m.group(1))
            continue
        m = re.match(r"^-(.*)$", line)
        if m:
            files[cur]["removed"].append(m.group(1))
    return files


def trash_entry_exists(root, rel):
    """Companion for no-raw-delete: does the bin manifest carry an entry for this exact
    path (any state -- a purged entry still proves the deletion went through the bin)?

    The manifest is read from the DEFAULT store (<root>/.journal/trash), the same store
    journal.py and trash.py fall back to; a custom -Store site cannot be seen from here
    and reads as "no entry" -- fail closed, because a false block costs one retry while
    a false pass loses content.
    """
    manifest = os.path.join(root, ".journal", "trash", "manifest.json")
    try:
        with open(manifest, "r", encoding="utf-8-sig") as fh:
            entries = json.load(fh).get("entries", [])
    except (OSError, ValueError):
        return False
    want = rel.replace("\\", "/")
    return any(e.get("path") == want for e in entries)


def command_deletion_segments(text):
    """Segments that policy's DELETION family would refuse. One family, one home: the
    classification itself lives in policy.py and is imported, not re-implemented."""
    import policy  # same tools directory; the DELETION family has exactly one classifier
    out = []
    for seg in policy.split_command(text):
        d = policy.decision(seg)
        if d and d["kind"] == "deletion":
            out.append((seg, d["why"]))
    return out


def checkout_kind(root):
    """The .git dir/file form test, imported from policy.py -- one home, not two."""
    import policy  # same tools directory
    return policy.checkout_kind(root)


def cmd_init(store, root, rules_file):
    if os.path.exists(rules_file):
        print(f"constraints: already present at {rules_file}")
        return 0
    os.makedirs(store, exist_ok=True)
    with open(rules_file, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(DEFAULT_RULES, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    print(f"constraints: wrote {len(DEFAULT_RULES)} default rules to {rules_file}")
    return 0


def cmd_list(rules_file):
    if not os.path.exists(rules_file):
        print("constraints: not initialised, run -Mode init")
        return 2
    rules = json.loads(read_text(rules_file))
    print(f"{'id':<34} {'severity':<7} title")
    for r in rules:
        print(f"{r['id']:<34} {r['severity']:<7} {r['title']}")
    return 0


def rust_tokens(text):
    tokens, i = [], 0
    while i < len(text):
        if text[i].isspace():
            i += 1
        elif text.startswith("//", i):
            end = text.find("\n", i)
            i = len(text) if end < 0 else end
        elif text.startswith("/*", i):
            i, depth = i + 2, 1
            while i < len(text) and depth:
                if text.startswith("/*", i): depth, i = depth + 1, i + 2
                elif text.startswith("*/", i): depth, i = depth - 1, i + 2
                else: i += 1
            if depth: raise ValueError("unterminated Rust comment")
        else:
            raw = re.match(r'(?:br|r)(#*)"', text[i:])
            if raw:
                closing = '"' + raw.group(1)
                end = text.find(closing, i + raw.end())
                if end < 0: raise ValueError("unterminated Rust raw string")
                end += len(closing)
            elif text[i] == '"' or re.match(r"'(?:\\.|[^'\\])'", text[i:]):
                quote, end = text[i], i + 1
                while end < len(text):
                    if text[end] == "\\": end += 2
                    elif text[end] == quote: end += 1; break
                    else: end += 1
                else: raise ValueError("unterminated Rust literal")
            else:
                token = re.match(r"'[A-Za-z_]\w*|[A-Za-z_]\w*|\d+|::|->|=>|\.\.\.|\S", text[i:])
                if not token.group().isascii(): raise ValueError("unsupported Rust identifier")
                end = i + token.end()
            tokens.append(text[i:end])
            i = end
    return tokens


def rust_end(tokens, start):
    pairs = {"(": ")", "[": "]", "{": "}"}
    if tokens[start] == "<": pairs["<"] = ">"
    stack = [pairs[tokens[start]]]
    for i in range(start + 1, len(tokens)):
        token = tokens[i]
        if token == stack[-1]:
            stack.pop()
            if not stack: return i + 1
        elif token in pairs: stack.append(pairs[token])
    raise ValueError("unbalanced Rust declaration")


def rust_generics(tokens):
    names = set()
    for start, token in enumerate(tokens):
        if token != "<" or (start and tokens[start - 1] != "$ITEM"): continue
        end, i = rust_end(tokens, start), start + 1
        while i < end - 1:
            if tokens[i] == "const": i += 1
            names.add(tokens[i]); i += 1
            while i < end - 1 and tokens[i] != ",":
                i = rust_end(tokens, i) if tokens[i] in ("(", "[", "<", "{") else i + 1
            i += 1
    return names


def rust_uses(tokens, prefix=()):
    result, i = [], 0
    while i < len(tokens):
        path = list(prefix)
        while i < len(tokens) and tokens[i] not in ("{", ",", "as"):
            if tokens[i] != "::": path.append(tokens[i])
            i += 1
        if i < len(tokens) and tokens[i] == "{":
            end = rust_end(tokens, i)
            result.extend(rust_uses(tokens[i + 1:end - 1], tuple(path)))
            i = end
        else:
            if not path: raise ValueError("empty Rust import")
            alias = path[-2] if path[-1] == "self" else path[-1]
            if i < len(tokens) and tokens[i] == "as":
                alias, i = tokens[i + 1], i + 2
            result.append((alias, tuple(path)))
        if i < len(tokens) and tokens[i] == ",": i += 1
    return result


class RustApi:
    def __init__(self, root, base, old):
        self.root, self.base, self.old = root, base, old
        self.nodes, self.entities, self.members, self.loading = {}, {}, [], set()
        self.unsupported = set()
        self.load((), base + "/lib.rs", frozenset())
        for module, owner, entity in self.members:
            target = self.resolve(module, owner, set())
            if target and target[0] == "item":
                members = self.entities[target]["members"]
                if any(member["name"] == entity["name"] for member in members):
                    self.entities[target]["ambiguous"] = True
                members.append(entity)
        for module, owner in self.unsupported:
            target = self.resolve(module, owner, set())
            if target and target in self.entities:
                self.entities[target]["supported"] = False
                for member in self.entities[target]["members"]: member["supported"] = False

    def read(self, filename):
        if not filename.startswith(self.base + "/") or not filename.endswith(".rs"):
            raise ValueError("Rust module outside crate source")
        if self.old:
            result = subprocess.run(["git", "-C", self.root, "show", "HEAD:" + filename],
                                    capture_output=True, text=True, encoding="utf-8")
            if result.returncode: raise ValueError("missing old Rust module")
            return result.stdout
        path = os.path.realpath(os.path.join(self.root, filename))
        if os.path.commonpath([path, os.path.realpath(os.path.join(self.root, self.base))]) != os.path.realpath(os.path.join(self.root, self.base)):
            raise ValueError("Rust module escapes crate source")
        return read_text(path) if os.path.isfile(path) else None

    def load(self, module, filename, cfg):
        if module in self.nodes: return
        if filename in self.loading: raise ValueError("Rust module file cycle")
        text = self.read(filename)
        if text is None: raise ValueError("missing Rust module")
        self.loading.add(filename)
        directory = posixpath.dirname(filename)
        if posixpath.basename(filename) not in ("lib.rs", "mod.rs", "main.rs"):
            directory = filename[:-3]
        self.parse(module, filename, rust_tokens(text), cfg, directory)
        self.loading.remove(filename)

    def parse(self, module, filename, tokens, cfg, directory, owner=None, owner_header=()):
        if owner is None:
            self.nodes[module] = {"items": {}, "imports": {}, "uses": [], "children": {}}
        node, i = self.nodes[module], 0
        while i < len(tokens):
            attrs = []
            while i + 1 < len(tokens) and tokens[i:i + 2] == ["#", "["]:
                end = rust_end(tokens, i + 1)
                attrs.append(tuple(tokens[i + 2:end - 1])); i = end
            condition = cfg | frozenset(a for a in attrs if a and a[0] in ("cfg", "cfg_attr"))
            public = i < len(tokens) and tokens[i] == "pub"
            if public:
                i += 1
                if i < len(tokens) and tokens[i] == "(":
                    i = rust_end(tokens, i); public = False
            start = i
            while i < len(tokens) and tokens[i] in ("async", "unsafe", "extern", "const"):
                if tokens[i] == "const" and (i + 1 == len(tokens) or tokens[i + 1] != "fn"): break
                i += 1
                if i < len(tokens) and tokens[i].startswith('"'): i += 1
            if i >= len(tokens): break
            kind = tokens[i]
            if kind == "use" and owner is None:
                end = tokens.index(";", i)
                uses = rust_uses(tokens[i + 1:end])
                for alias, target in uses: node["imports"].setdefault(alias, []).append(target)
                if public: node["uses"].extend((alias, target, condition) for alias, target in uses)
                i = end + 1; continue
            if kind == "mod" and owner is None:
                name, end = tokens[i + 1], i + 2
                child = module + (name,)
                node["children"][name] = (child, public, condition)
                if tokens[end] == "{":
                    after = rust_end(tokens, end)
                    self.parse(child, filename, tokens[end + 1:after - 1], condition, directory + "/" + name)
                elif tokens[end] == ";":
                    paths = [a for a in attrs if len(a) == 3 and a[:2] == ("path", "=")]
                    candidates = [posixpath.normpath(posixpath.dirname(filename) + "/" + json.loads(paths[0][2]))] if paths else [directory + "/" + name + ".rs", directory + "/" + name + "/mod.rs"]
                    after = end + 1
                    for candidate in candidates:
                        try: self.load(child, candidate, condition); break
                        except (ValueError, OSError): self.nodes.pop(child, None)
                else: raise ValueError("unsupported Rust module")
                i = after; continue
            if kind == "impl":
                end = i + 1
                while tokens[end] != "{": end += 1
                after = rust_end(tokens, end)
                header = tokens[i + 1:end]
                trait = "for" in header
                if trait: header = header[header.index("for") + 1:]
                elif header and header[0] == "<": header = header[rust_end(header, 0):]
                stop = next((j for j, token in enumerate(header) if token in ("<", "where")), len(header))
                target = tuple(t for t in header[:stop] if t != "::")
                if target:
                    if trait: self.unsupported.add((module, target))
                    else: self.parse(module, filename, tokens[end + 1:after - 1], condition, directory, target, tuple(tokens[i + 1:end]))
                i = after; continue
            if kind in ("fn", "struct", "enum", "trait", "type", "const", "static"):
                name, end = tokens[i + 1], i + 2
                if name == "mut": name, end = tokens[i + 2], i + 3
                while end < len(tokens) and tokens[end] not in (";", "{"):
                    if tokens[end] in ("(", "[", "<"): end = rust_end(tokens, end)
                    else: end += 1
                if end == len(tokens): raise ValueError("unterminated Rust item")
                after = rust_end(tokens, end) if tokens[end] == "{" else end + 1
                signature = tokens[start:end] if kind == "fn" else tokens[start:after]
                signature = list(signature)
                signature[signature.index(name)] = "$ITEM"
                attributes = tuple(a for a in attrs if a and a[0] not in ("doc", "inline", "cfg"))
                supported = all(a[0] in ("derive", "repr", "non_exhaustive", "must_use", "deprecated", "allow", "warn", "deny", "forbid", "cold") for a in attributes)
                derives = {"Debug", "Clone", "Copy", "PartialEq", "Eq", "PartialOrd", "Ord", "Hash", "Default", ","}
                supported = supported and all(set(a[2:-1]) <= derives for a in attributes if a[0] == "derive")
                entity = {"file": filename, "module": module, "name": name, "kind": kind,
                          "signature": signature, "attrs": attributes, "cfg": condition,
                          "public": public, "supported": supported, "members": []}
                if owner is not None:
                    entity["owner"] = owner
                    entity["signature"] = list(owner_header) + entity["signature"]
                    self.members.append((module, owner, entity))
                else:
                    identity = ("item", module, name)
                    if name in node["items"]: raise ValueError("ambiguous Rust item")
                    node["items"][name] = identity; self.entities[identity] = entity
                i = after; continue
            if public: raise ValueError("unsupported public Rust syntax")
            if owner is not None: self.unsupported.add((module, owner))
            while i < len(tokens) and tokens[i] not in (";", "{"):
                i += 1
            if i < len(tokens): i = rust_end(tokens, i) if tokens[i] == "{" else i + 1
        if owner is None and (set(node["items"]) | set(node["children"])) & set(node["imports"]):
            raise ValueError("ambiguous Rust namespace")

    def resolve(self, module, path, trail):
        if not path: return ("module", module)
        key = (module, path)
        if key in trail: return None
        trail = trail | {key}
        if path[0] == "crate": return self.resolve((), path[1:], trail)
        if path[0] == "self": return self.resolve(module, path[1:], trail)
        if path[0] == "super": return self.resolve(module[:-1], path[1:], trail) if module else None
        node = self.nodes.get(module)
        if not node: return None
        name, rest = path[0], path[1:]
        if name in node["children"]:
            return self.resolve(node["children"][name][0], rest, trail)
        if name in node["items"]: return node["items"][name] if not rest else None
        targets = node["imports"].get(name, [])
        if targets:
            found = [self.resolve(module, target + rest, trail) for target in targets]
            return found[0] if found and all(item is not None and item == found[0] for item in found) else None
        found = []
        for target in node["imports"].get("*", []):
            parent = self.resolve(module, target[:-1], trail)
            if parent and parent[0] == "module":
                item = self.resolve(parent[1], path, trail)
                if item: found.append(item)
        if found: return found[0] if all(item == found[0] for item in found) else None
        if module and path[0] in self.nodes.get((), {}).get("children", {}):
            return self.resolve((), path, trail)
        return ("external", path) if path[0] not in ("crate", "self", "super") else None

    def exports(self, module=(), prefix=(), cfg=frozenset(), trail=frozenset()):
        if module in trail or module not in self.nodes: return {}
        trail, result = trail | {module}, {}
        node = self.nodes[module]
        def add(path, identity, conditions):
            value = (identity, conditions)
            result[path] = value if path not in result or result[path] == value else None
        def expose(path, identity, conditions):
            entity = self.entities.get(identity)
            if not entity or not entity["public"]: return
            add(path, identity, conditions | entity["cfg"])
            for member in entity["members"]:
                if member["public"]:
                    member_id = ("member", identity, member["name"])
                    self.entities[member_id] = member
                    add(path + (member["name"],), member_id, conditions | member["cfg"])
        for name, identity in node["items"].items(): expose(prefix + (name,), identity, cfg)
        for name, (child, public, conditions) in node["children"].items():
            if public:
                for path, value in self.exports(child, prefix + (name,), cfg | conditions, trail).items():
                    if value: add(path, *value)
        for alias, target, conditions in node["uses"]:
            identity = self.resolve(module, target[:-1] if alias == "*" else (alias,), set())
            if not identity: continue
            if identity[0] == "module":
                parent, name = identity[1][:-1], identity[1][-1] if identity[1] else ""
                if alias != "*" and not self.nodes.get(parent, {}).get("children", {}).get(name, (None, False))[1]: continue
                for path, value in self.exports(identity[1], prefix if alias == "*" else prefix + (alias,), cfg | conditions, trail).items():
                    if value: add(path, *value)
            else: expose(prefix + (alias,), identity, cfg | conditions)
        return result

    def signature(self, identity, canonical, trail=frozenset()):
        entity = self.entities[identity]
        if entity.get("ambiguous"): raise ValueError("ambiguous public Rust members")
        if identity in trail: return canonical.get(identity, identity)
        trail = trail | {identity}
        tokens = [token for attribute in entity["attrs"] for token in ("#[", *attribute, "]")]
        attributes_end = len(tokens)
        tokens += entity["signature"]
        generics = rust_generics(entity["signature"])
        prelude = {"Self", "Option", "Result", "Vec", "String", "Box", "Copy", "Clone", "Debug", "Eq", "PartialEq", "Ord", "PartialOrd", "Hash", "Default", "Send", "Sync", "Sized", "Fn", "FnMut", "FnOnce"}
        normalized, i = [], 0
        while i < len(tokens):
            token = tokens[i]
            if token == "pub" and i + 1 < len(tokens) and tokens[i + 1] == "(":
                i = rust_end(tokens, i + 1); continue
            argument = i + 1 < len(tokens) and tokens[i + 1] == ":" and (i == 0 or tokens[i - 1] in ("(", ",", "mut"))
            if re.fullmatch(r"[A-Za-z_]\w*", token) and not argument and token not in generics and token not in ("Self", "self"):
                end = i + 1
                while end + 1 < len(tokens) and tokens[end] == "::" and re.fullmatch(r"[A-Za-z_]\w*", tokens[end + 1]): end += 2
                path = tuple(tokens[i:end:2])
                target = self.resolve(entity["module"], path, set())
                if target and target[0] == "item":
                    definition = self.entities[target]
                    normalized.append((canonical.get(target, target), tuple(sorted(definition["cfg"])), self.signature(target, canonical, trail)))
                    i = end; continue
                if target and target[0] == "external" and (len(path) > 1 or token in self.nodes[entity["module"]]["imports"]):
                    normalized.append(target); i = end; continue
                type_position = i and (tokens[i - 1] in (":", "->", "[", "<")
                    or (entity["kind"] in ("struct", "type") and tokens[i - 1] in ("(", "=", ",")))
                if (i >= attributes_end and entity["kind"] in ("fn", "struct", "type") and token not in prelude
                        and (token[0].isupper() or type_position)
                        and token not in {"bool", "str", "char", "usize", "isize", "u8", "u16", "u32", "u64", "u128", "i8", "i16", "i32", "i64", "i128", "f32", "f64", "const", "dyn", "impl", "mut", "C", "Rust"}):
                    raise ValueError("unresolved Rust signature name")
            normalized.append(token); i += 1
        for member in entity["members"]:
            if member["public"]:
                member_id = ("member", identity, member["name"])
                if member_id not in self.entities: raise ValueError("unresolved public Rust member")
                normalized.append(("member", member["name"], tuple(sorted(member["cfg"])),
                                   self.signature(member_id, canonical, trail)))
        return tuple(normalized)


def preserved_public_api(root, files):
    preserved = set()
    groups = {}
    for path, change in files.items():
        if not path.startswith("crates/") or "/src/" not in path: continue
        declarations = []
        for line in change["removed"]:
            if not re.search(DEFAULT_RULES[2]["pattern"], line): continue
            try: tokens = rust_tokens(line)
            except ValueError:
                declarations.append(("unknown", "")); continue
            for i, token in enumerate(tokens[:-1]):
                if token in ("fn", "struct", "enum", "trait", "type", "const", "static"):
                    if token == "const" and tokens[i + 1] == "fn": continue
                    declarations.append((token, tokens[i + 1])); break
        if declarations: groups.setdefault(path.split("/src/", 1)[0] + "/src", {})[path] = declarations
    for base, changes in groups.items():
        try:
            old, new = RustApi(root, base, True), RustApi(root, base, False)
            before, after = old.exports(), new.exports()
            def names(exports):
                result = {}
                for path, value in sorted(exports.items()):
                    if value: result.setdefault(value[0], path)
                return result
            old_names, new_names = names(before), names(after)
            for filename, declarations in changes.items():
                wanted = {identity for identity, entity in old.entities.items()
                          if entity["file"] == filename and entity["public"]
                          and (entity["kind"], entity["name"]) in declarations}
                paths = {path: value for path, value in before.items() if value and value[0] in wanted}
                accounted = {(old.entities[identity]["kind"], old.entities[identity]["name"]) for identity in wanted}
                if not wanted or not set(declarations).issubset(accounted) or {value[0] for value in paths.values()} != wanted: continue
                if all(not any(condition[0] == "cfg_attr" for condition in value[1])
                       and old.entities[value[0]]["supported"] and after.get(path)
                       and new.entities[after[path][0]]["supported"] and value[1] == after[path][1]
                       and old.signature(value[0], old_names) == new.signature(after[path][0], new_names)
                       for path, value in paths.items()): preserved.add(filename)
        except (ValueError, OSError, IndexError, KeyError, StopIteration):
            continue
    return preserved


def cmd_check(root, rules_file, a):
    if not os.path.exists(rules_file):
        print("constraints: not initialised, run -Mode init")
        return 2
    rules = json.loads(read_text(rules_file))
    # kernel rules cannot be dropped by editing the table: a table missing one gets it
    # restored for this run, loudly -- a rule that silently narrows is one that silently
    # does not exist
    have = {r.get("id") for r in rules}
    missing = [r for r in DEFAULT_RULES if r["id"] not in have]
    if missing:
        rules = rules + missing
        print("constraints: kernel rule(s) absent from the table, restored for this run: "
              + ", ".join(r["id"] for r in missing))
    kind = checkout_kind(root)
    files = diff_files(root, a.get("diff", ""))
    cmd_segs = command_deletion_segments(a.get("commands", "")) if a.get("commands", "").strip() else []

    if not files and not cmd_segs:
        print("constraints: clean (no diff against HEAD)")
        return 0

    # Scope pruning: a rule whose scope intersects no changed path can never fire (the
    # per-file loop skips it), so dropping it from the walk changes nothing -- pinned by
    # selftest on randomized change sets (pruned vs --no-prune BLOCK/WARN identical).
    if a.get("no_prune"):
        applicable = rules
        print(f"constraints: scope-matched {len(rules)}/{len(rules)} rule(s) (--no-prune)")
    else:
        applicable = [r for r in rules
                      if any(in_scope(p, r.get("scope", [])) for p in files)]
        print(f"constraints: scope-matched {len(applicable)}/{len(rules)} rule(s) "
              f"(pruned {len(rules) - len(applicable)} out-of-scope)")

    preserved = preserved_public_api(root, files)
    blocks, warns = [], []
    allow = a.get("allow", [])
    approval_note = a.get("approval_note", "").strip()
    for seg, why in cmd_segs:
        finding = {"id": "no-raw-delete", "severity": "block", "file": "(command)",
                   "lines": 1, "sample": seg, "message": "命令侧裸删被拦：" + why}
        if "no-raw-delete" in allow:
            print(f"constraints: ALLOWED-BY-FLAG [no-raw-delete] (command) {seg}")
            continue
        blocks.append(finding)
    for path in sorted(files.keys()):
        added = files[path]["added"]
        removed = files[path]["removed"]
        for r in applicable:
            if not in_scope(path, r.get("scope", [])):
                continue
            if r.get("on") == "file-deleted":
                # whole-file deletion; the companion is not a comment but a trash entry.
                # Which deletion rule governs is decided by the checkout, not the caller:
                # main checkout -> approval gate (no companion buys it), worktree or no
                # repo -> the bin rule as before.
                if not files[path].get("deleted"):
                    continue
                if r["id"] == "no-raw-delete" and kind == "main":
                    continue
                if r["id"] == "main-tree-raw-delete" and kind != "main":
                    continue
                if r.get("companion") == "trash-entry" and trash_entry_exists(root, path):
                    continue  # the bin holds the content, rule is satisfied
                finding = {"id": r["id"], "severity": r["severity"], "file": path,
                           "lines": 1, "sample": "(file deleted)", "message": r.get("message", "")}
                if r["id"] in allow:
                    if r["id"] == "main-tree-raw-delete" and not approval_note:
                        print("constraints: main-tree-raw-delete needs -ApprovalNote "
                              "<who approved what> -- an approval without a note is not an approval")
                    else:
                        print(f"constraints: ALLOWED-BY-FLAG [{r['id']}] {path} (file deleted)")
                        continue
                (blocks if r["severity"] == "block" else warns).append(finding)
                continue
            side = {"added": added, "removed": removed}.get(r.get("on"), added + removed)
            hits = [ln for ln in side if re.search(r["pattern"], ln)]
            if not hits:
                continue
            if (r["id"] == "public-api-change" and r.get("on") == "removed"
                    and r.get("pattern") == DEFAULT_RULES[2]["pattern"] and path in preserved):
                print(f"constraints: PRESERVED-API [{r['id']}] {path} ({len(hits)} line(s))")
                continue
            if r.get("companion") and any(re.search(r["companion"], ln) for ln in added):
                continue  # the note is there, rule is satisfied
            finding = {"id": r["id"], "severity": r["severity"], "file": path,
                       "lines": len(hits), "sample": hits[0].strip(), "message": r.get("message", "")}
            if r["id"] in allow:
                print(f"constraints: ALLOWED-BY-FLAG [{r['id']}] {path} ({len(hits)} line(s))")
                continue
            (blocks if r["severity"] == "block" else warns).append(finding)

    for w in warns:
        print(f"constraints: WARN [{w['id']}] {w['file']} ({w['lines']} line(s)): {w['sample']}")
    for b in blocks:
        print(f"constraints: BLOCK [{b['id']}] {b['file']} ({b['lines']} line(s)): {b['sample']}\n"
              f"                      {b['message']}")

    if blocks:
        print(f"constraints: 拒绝 -- {len(blocks)} 条禁止操作（warn {len(warns)} 条）")
        return 1
    print(f"constraints: pass ({len(warns)} warning(s), 0 block)")
    return 0


def self_test():
    import importlib.util
    import unittest
    path = os.path.join(os.path.dirname(__file__), "tests", "test_constraints_api.py")
    spec = importlib.util.spec_from_file_location("constraints_api_tests", path)
    tests = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tests)
    legacy = tests.legacy_self_test(sys.modules[__name__])
    result = unittest.TextTestRunner(stream=io.StringIO()).run(
        unittest.defaultTestLoader.loadTestsFromTestCase(tests.PublicApiMigrationTests))
    for _, failure in result.failures + result.errors: print(failure)
    print(f"constraints API self-test: {result.testsRun - len(result.failures) - len(result.errors)}/{result.testsRun}")
    return 0 if legacy == 0 and result.wasSuccessful() else 1


def main(argv):
    if "--self-test" in argv:
        return self_test()
    a = parse_args(argv)
    mode = a.get("mode", "")
    root_in = a.get("root", "").strip()
    if mode not in MODES:
        print(f"constraints: -Mode 必须是 {sorted(MODES)} 之一")
        return 2
    if not root_in or not os.path.isdir(root_in):
        print("constraints: -Root 必须是已存在的目录")
        return 2
    root = os.path.abspath(root_in).rstrip("/\\")
    store = os.path.join(root, ".agent")
    rules_file = os.path.join(store, "constraints.json")
    if mode == "init":
        return cmd_init(store, root, rules_file)
    if mode == "list":
        return cmd_list(rules_file)
    return cmd_check(root, rules_file, a)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
