"""Rust 词法涂白：只留代码骨架，供测试面体检做括号配对。

注释/字符串/字符字面量里的 `{` `}` 不参与配对；保留长度与换行，
调用方可以继续按原下标切片段。Python 侧单独一份，不依赖 Rust 工具链。
"""


def blank_rust_noncode(text: str) -> str:
    chars = list(text)
    n = len(text)

    def blank(start: int, end: int) -> None:
        for pos in range(start, min(end, n)):
            if chars[pos] not in "\r\n":
                chars[pos] = " "

    i = 0
    while i < n:
        if text.startswith("//", i):
            end = text.find("\n", i + 2)
            end = n if end < 0 else end
            blank(i, end)
            i = end
            continue
        if text.startswith("/*", i):
            depth, j = 1, i + 2
            while j < n and depth:
                if text.startswith("/*", j):
                    depth, j = depth + 1, j + 2
                elif text.startswith("*/", j):
                    depth, j = depth - 1, j + 2
                else:
                    j += 1
            blank(i, j)
            i = j
            continue
        if text[i] in "bcr" and i + 1 < n:
            p = i + 1 if text[i] in "bc" else i
            if p < n and text[p] == "r":
                p += 1
                hashes = 0
                while p < n and text[p] == "#":
                    hashes, p = hashes + 1, p + 1
                if p < n and text[p] == '"':
                    closing = '"' + "#" * hashes
                    end = text.find(closing, p + 1)
                    end = n if end < 0 else end + len(closing)
                    blank(i, end)
                    i = end
                    continue
        if text[i] == '"':
            j = i + 1
            while j < n:
                if text[j] == "\\":
                    j += 2
                elif text[j] == '"':
                    j += 1
                    break
                else:
                    j += 1
            blank(i, min(j, n))
            i = j
            continue
        if text[i] == "'":
            if i + 1 < n and text[i + 1] == "\\":
                j = i + 2
                if j < n and text[j] == "u" and j + 1 < n and text[j + 1] == "{":
                    end = text.find("}", j + 2)
                    j = n if end < 0 else end + 1
                else:
                    j += 1
                if j < n and text[j] == "'":
                    j += 1
                blank(i, j)
                i = j
                continue
            if i + 2 < n and text[i + 2] == "'":
                blank(i, i + 3)
                i += 3
                continue
        i += 1
    return "".join(chars)


def body_of(lines: list[str], start: int) -> str:
    """从 start 行往下，取第一个 `{` 与配对 `}` **之间**的内容。

    签名不算进体内：算进去的话 `fn hollow() { // 注释 }` 会被当成"有内容"，
    空壳检测就废了（第一版正是这样漏的）。先做词法涂白，字符串/注释里的
    花括号不参与配对，否则一个 `"}"` 就能让后面真正的断言被截断。
    """
    text = blank_rust_noncode("\n".join(lines[start: start + 60]))
    begin = text.find("{")
    if begin < 0:
        return ""
    depth = 0
    for index in range(begin, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[begin + 1: index]
    return text[begin + 1:]
