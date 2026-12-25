#!/usr/bin/env python3
"""tools/declutter.py 的三态字面量/注释扫描器（code / string / comment）。

拆成独立纯函数模块，便于逐语言单测；主入口只负责文件遍历、统计、基线、导出与清理。
"""

# LANDMINE: the scanners below are a three-state walk (code / string / comment) and are
# the one place in this module where a wrong guess eats user code or silently keeps
# garbage. Rules that must not be "simplified": every literal scan terminates on EOF
# (never swallows the file), an unterminated one-liner recovers at end of line, and every
# recovery errs toward NOT touching. Escape pairs are consumed as a unit. If you add a
# literal form, add a selftest case for the comment-looking text inside it first.
def _flush(items, text, start, end):
    if end > start:
        items.append((start, end, "code"))


def _py_string(text, i, items):
    n = len(text)
    q = text[i]
    if text[i:i + 3] == q * 3:
        j = i + 3
        end = n
        while j < n:
            if text[j] == "\\":
                j += 2
                continue
            if text[j:j + 3] == q * 3:
                end = j + 3
                break
            j += 1
        end = min(end, n)
        items.append((i, end, "string"))
        return end
    j = i + 1
    end = n
    while j < n:
        if text[j] == "\\":
            j += 2
            continue
        if text[j] == q:
            end = j + 1
            break
        if text[j] == "\n":
            end = j
            break
        j += 1
    end = min(end, n)
    items.append((i, end, "string"))
    return end


def _scan_python(text):
    items = []
    n = len(text)
    i = 0
    run = 0
    while i < n:
        c = text[i]
        if c == "#":
            _flush(items, text, run, i)
            end = text.find("\n", i)
            if end == -1:
                end = n
            items.append((i, end, "comment"))
            i = run = end
        elif c == "\"" or c == "'":
            _flush(items, text, run, i)
            i = _py_string(text, i, items)
            run = i
        else:
            i += 1
    _flush(items, text, run, n)
    return items


def _scan_json(text):
    items = []
    n = len(text)
    i = 0
    run = 0
    while i < n:
        c = text[i]
        if text[i:i + 2] == "//" and c == "/":
            _flush(items, text, run, i)
            end = text.find("\n", i)
            if end == -1:
                end = n
            items.append((i, end, "comment"))
            i = run = end
        elif text[i:i + 2] == "/*" and c == "/":
            _flush(items, text, run, i)
            e = text.find("*/", i + 2)
            end = n if e == -1 else e + 2
            items.append((i, end, "comment"))
            i = run = end
        elif c == "\"":
            _flush(items, text, run, i)
            j = i + 1
            end = n
            while j < n:
                if text[j] == "\\":
                    j += 2
                    continue
                if text[j] == "\"":
                    end = j + 1
                    break
                if text[j] == "\n":
                    end = j
                    break
                j += 1
            end = min(end, n)
            items.append((i, end, "string"))
            i = run = end
        else:
            i += 1
    _flush(items, text, run, n)
    return items


def _rust_char_at(text, i):
    n = len(text)
    j = i + 1
    if j >= n:
        return 0
    if text[j] == "\\":
        j += 2
    elif text[j] != "'" and text[j] != "\\":
        j += 1
    else:
        return 0
    if j < n and text[j] == "'":
        return j + 1 - i
    return 0


def _rust_raw_or_byte(text, i):
    n = len(text)
    j = i + 1
    if text[i] == "b":
        if j < n and text[j] == "r":
            j += 1
        elif j < n and text[j] == "\"":
            k = j + 1
            while k < n:
                if text[k] == "\\":
                    k += 2
                elif text[k] == "\"":
                    return k + 1 - i
                else:
                    k += 1
            return n - i
        else:
            return 0
    hashes = 0
    while j < n and text[j] == "#":
        hashes += 1
        j += 1
    if j >= n or text[j] != "\"":
        return 0
    closer = "\"" + "#" * hashes
    k = text.find(closer, j + 1)
    if k == -1:
        return n - i
    return k + len(closer) - i


def _scan_rust(text):
    items = []
    n = len(text)
    i = 0
    run = 0

    def ident(ch):
        return ch.isalnum() or ch == "_"

    while i < n:
        c = text[i]
        if text[i:i + 2] == "//":
            _flush(items, text, run, i)
            end = text.find("\n", i)
            if end == -1:
                end = n
            items.append((i, end, "comment"))
            i = run = end
        elif text[i:i + 2] == "/*":
            _flush(items, text, run, i)
            depth = 1
            j = i + 2
            end = n
            while j < n:
                if text[j:j + 2] == "/*":
                    depth += 1
                    j += 2
                elif text[j:j + 2] == "*/":
                    depth -= 1
                    j += 2
                    if depth == 0:
                        end = j
                        break
                else:
                    j += 1
            items.append((i, end, "comment"))
            i = run = end
        elif c == "\"":
            _flush(items, text, run, i)
            j = i + 1
            end = n
            while j < n:
                if text[j] == "\\":
                    j += 2
                    continue
                if text[j] == "\"":
                    end = j + 1
                    break
                j += 1
            end = min(end, n)
            items.append((i, end, "string"))
            i = run = end
        elif (c == "r" or c == "b") and (i == 0 or not ident(text[i - 1])):
            length = _rust_raw_or_byte(text, i)
            if length:
                _flush(items, text, run, i)
                items.append((i, i + length, "string"))
                i = run = i + length
            else:
                i += 1
        elif c == "'":
            length = _rust_char_at(text, i)
            if length:
                _flush(items, text, run, i)
                items.append((i, i + length, "string"))
                i = run = i + length
            else:
                i += 1
        else:
            i += 1
    _flush(items, text, run, n)
    return items


_JS_REGEX_KEYWORDS = {"return", "case", "typeof", "instanceof", "in", "of", "new",
                      "delete", "void", "throw", "else", "do", "yield", "await"}
_JS_DIVISION_PUNCT = {")", "]"}


def _js_regex_allowed(seen_sig, last_word, last_punct, last_literal):
    if not seen_sig:
        return True
    if last_literal:
        return False
    if last_word:
        return last_word in _JS_REGEX_KEYWORDS
    return last_punct not in _JS_DIVISION_PUNCT


def _js_regex(text, i, items):
    n = len(text)
    j = i + 1
    in_class = False
    end = n
    closed = False
    while j < n:
        c = text[j]
        if c == "\\":
            j += 2
            continue
        if c == "\n":
            end = j
            break
        if in_class:
            if c == "]":
                in_class = False
        elif c == "[":
            in_class = True
        elif c == "/":
            end = j + 1
            closed = True
            break
        j += 1
    k = end
    if closed:
        while k < n and text[k].isalpha():
            k += 1
    items.append((i, k, "string"))
    return k


def _js_quoted(text, i, items):
    n = len(text)
    q = text[i]
    j = i + 1
    end = n
    while j < n:
        if text[j] == "\\":
            j += 2
            continue
        if text[j] == q:
            end = j + 1
            break
        if text[j] == "\n":
            end = j
            break
        j += 1
    end = min(end, n)
    items.append((i, end, "string"))
    return end


def _js_interpolation(text, j, items):
    return _js_code(text, j, items, True)


def _js_template(text, i, items):
    n = len(text)
    j = i + 1
    chunk = i

    def flush_to(to):
        if to > chunk:
            items.append((chunk, to, "string"))

    while j < n:
        c = text[j]
        if c == "\\":
            j += 2
            continue
        if c == "`":
            flush_to(j)
            return j + 1
        if c == "$" and text[j + 1:j + 2] == "{":
            flush_to(j)
            j = _js_interpolation(text, j + 2, items)
            chunk = j
            continue
        j += 1
    flush_to(n)
    return n


def _js_code(text, start, items, until_brace):
    n = len(text)
    i = start
    run = start
    last_word = ""
    last_punct = ""
    last_literal = False
    seen_sig = False
    depth = 1
    while i < n:
        c = text[i]
        if text[i:i + 2] == "//":
            _flush(items, text, run, i)
            end = text.find("\n", i)
            if end == -1:
                end = n
            items.append((i, end, "comment"))
            i = run = end
            continue
        if text[i:i + 2] == "/*":
            _flush(items, text, run, i)
            e = text.find("*/", i + 2)
            end = n if e == -1 else e + 2
            items.append((i, end, "comment"))
            i = run = end
            continue
        if c == "/" and _js_regex_allowed(seen_sig, last_word, last_punct, last_literal):
            _flush(items, text, run, i)
            i = _js_regex(text, i, items)
            run = i
            last_word = ""
            last_punct = ""
            last_literal = True
            seen_sig = True
            continue
        if c == "\"" or c == "'":
            _flush(items, text, run, i)
            i = _js_quoted(text, i, items)
            run = i
            last_word = ""
            last_punct = ""
            last_literal = True
            seen_sig = True
            continue
        if c == "`":
            _flush(items, text, run, i)
            i = _js_template(text, i, items)
            run = i
            last_word = ""
            last_punct = ""
            last_literal = True
            seen_sig = True
            continue
        if c == "}" and until_brace:
            depth -= 1
            if depth == 0:
                _flush(items, text, run, i)
                return i + 1
        if c == "{":
            depth += 1
        if not c.isspace():
            seen_sig = True
            if c.isalnum() or c in "_$":
                last_word += c
                last_punct = ""
            else:
                last_word = ""
                last_punct = c
            last_literal = False
        i += 1
    _flush(items, text, run, n)
    return n


def _scan_js(text):
    items = []
    _js_code(text, 0, items, False)
    return items
