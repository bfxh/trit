#!/usr/bin/env python3
"""在合成语料上训练打分排序的块权重与词频（只用于排序，不生成候选）。

用法：

    python -X utf8 scripts/pwaudit_train.py --plain out/seeds/seed1.plain.jsonl ... \
        --dict out/seeds/wide.dict --out-weights out/seeds/score.conf --out-freq out/seeds/freq.tsv

口径：每个明文按 `rank` 的块序找第一个能生成它的块（年份优先于四位数字），
块的权重 = 命中数 / 块大小（即「单位候选的命中密度」），词频 = 该词被命中的次数。
`date` 块（`DDMMYYYY`/`YYYYMMDD`/`DDMMYY`，与 rules/date.rs 同口径）放在最后：
前面所有块都解释不了时才归它。
训练与评测必须用不同 seed（脚本不检查，报告里自己守）。
"""

import argparse
import json
from collections import Counter
from pathlib import Path

SYMBOLS = "!@#$%^&*.-_"
VARIANTS = ["dict", "lower", "upper", "cap", "rev", "dup", "leet"]
WEIGHT_KEYS = ["v:" + v for v in VARIANTS] + [
    "d1", "d2", "d3", "year", "symbol", "sep", "d4", "pad4", "mask", "date",
]


def days_in_month(m: int, y: int) -> int:
    if m in (1, 3, 5, 7, 8, 10, 12):
        return 31
    if m in (4, 6, 9, 11):
        return 30
    return 29 if (y % 4 == 0 and y % 100 != 0) or y % 400 == 0 else 28


def date_block_size() -> int:
    """与 rules/date.rs 的 count() 同口径：每年天数 x 3 种排版，年份 1900-2099。"""
    return sum(sum(days_in_month(m, y) for m in range(1, 13)) * 3 for y in range(1900, 2100))


def is_date(p: str) -> bool:
    """与 rules/date.rs 的 emit() 同口径：DDMMYYYY / YYYYMMDD / DDMMYY。"""
    if len(p) == 8 and p.isdigit():
        d, m, y = int(p[0:2]), int(p[2:4]), int(p[4:8])
        if 1900 <= y <= 2099 and 1 <= m <= 12 and 1 <= d <= days_in_month(m, y):
            return True
        y, m, d = int(p[0:4]), int(p[4:6]), int(p[6:8])
        return 1900 <= y <= 2099 and 1 <= m <= 12 and 1 <= d <= days_in_month(m, y)
    if len(p) == 6 and p.isdigit():
        d, m = int(p[0:2]), int(p[2:4])
        return 1 <= m <= 12 and 1 <= d <= days_in_month(m, 2000)
    return False


def render_variant(word: str, variant: str) -> str:
    if variant == "dict":
        return word
    if variant == "lower":
        return word.lower()
    if variant == "upper":
        return word.upper()
    if variant == "cap":
        return word[:1].upper() + word[1:].lower() if word else ""
    if variant == "rev":
        return word[::-1]
    if variant == "dup":
        return word + word
    if variant == "leet":
        table = str.maketrans({"a": "@", "A": "@", "e": "3", "E": "3", "i": "1", "I": "1",
                               "o": "0", "O": "0", "s": "$", "S": "$"})
        return word.translate(table)
    raise ValueError(variant)


def classify(password: str, words):
    """返回 (块键, 命中的词) 或 None。按 rank 的块序取第一个能生成的块。"""
    best = None
    for word in words:
        for variant in VARIANTS:
            if render_variant(word, variant) == password:
                key = "v:" + variant
                if best is None or len(word) > len(best[1]):
                    best = (key, word)
    if best:
        return best
    for word in words:
        if not password.startswith(word):
            continue
        rest = password[len(word):]
        if not rest:
            continue
        if rest.isdigit():
            if len(rest) == 4 and rest[0] == "0":
                fam = "pad4"
            elif len(rest) == 4 and 1900 <= int(rest) <= 2099:
                fam = "year"
            elif len(rest) <= 3:
                fam = "d%d" % len(rest)
            elif len(rest) == 4:
                fam = "d4"
            else:
                continue
            if best is None or len(word) > len(best[1]):
                best = (fam, word)
        elif len(rest) == 1 and rest in SYMBOLS:
            if best is None or len(word) > len(best[1]):
                best = ("symbol", word)
        elif len(rest) == 2 and rest[0] in SYMBOLS and rest[1].isdigit():
            if best is None or len(word) > len(best[1]):
                best = ("sep", word)
    if best is None and is_date(password):
        return ("date", "")
    return best


def block_sizes(n_words: int):
    return {
        "v:dict": n_words, "v:lower": n_words, "v:upper": n_words, "v:cap": n_words,
        "v:rev": n_words, "v:dup": n_words, "v:leet": n_words,
        "d1": n_words * 10, "d2": n_words * 90, "d3": n_words * 900,
        "year": n_words * 200, "symbol": n_words * len(SYMBOLS),
        "sep": n_words * len(SYMBOLS) * 10, "d4": n_words * 9000,
        "pad4": n_words * 10000, "mask": 0, "date": date_block_size(),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--plain", nargs="+", required=True)
    ap.add_argument("--dict", required=True)
    ap.add_argument("--out-weights", required=True)
    ap.add_argument("--out-freq", required=True)
    args = ap.parse_args()

    words = [w.strip() for w in Path(args.dict).read_text(encoding="utf-8").splitlines() if w.strip()]
    hits = Counter()
    word_hits = Counter()
    total = 0
    for path in args.plain:
        for line in Path(path).read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            rec = json.loads(line)
            password = rec.get("password", "")
            total += 1
            got = classify(password, words)
            if got:
                fam, word = got
                hits[fam] += 1
                if word:
                    word_hits[word] += 1
    sizes = block_sizes(len(words))
    weights = {}
    for key in WEIGHT_KEYS:
        size = sizes[key]
        weights[key] = (hits[key] / size) if size else 0.0
        print(f"{key:<8} hits={hits[key]:>4}  size={size:>9}  density={weights[key]:.6f}")
    Path(args.out_weights).write_text(
        "# 由 scripts/pwaudit_train.py 在合成语料上训练；权重=块命中密度\n"
        + "".join(f"{k} = {v:.6f}\n" for k, v in weights.items()),
        encoding="utf-8",
    )
    Path(args.out_freq).write_text(
        "".join(f"{w}\t{n}\n" for w, n in word_hits.most_common()),
        encoding="utf-8",
    )
    print(f"样本 {total} 条，覆盖 {sum(hits.values())} 条；词频 {len(word_hits)} 个词")
    print(f"写出 {args.out_weights} / {args.out_freq}")


if __name__ == "__main__":
    main()
