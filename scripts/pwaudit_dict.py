#!/usr/bin/env python3
"""拼一份「覆盖优先」的公开词表：口令里出现过的词干排在前面。

用法（在仓库根目录）：

    python -X utf8 scripts/pwaudit_dict.py \
        --words 20k.txt --extra english_wikipedia.txt surnames.txt female_names.txt \
        --train passwords.txt --train-top 5000 --out out/coverage.dict

排序口径（三段，都是公开数据）：

1. 训练片里作为「词干 + 数字」出现过的词，按出现频次降序——这批是真实口令里最像口令的词；
2. `--words` 里剩下的词，保持原表的频次序；
3. `--extra` 各表里剩下的词，按传入顺序（名字、姓氏、影视词表本身已按频次排）。

只做拼接与去重，不改任何词的形态；输出一份 `.dict` 和一份 manifest（各段条数 + sha256），
读数见 `docs/security/PWAUDIT-READINGS.md` §10.18。
"""

import argparse
import collections
import hashlib
import json
import sys
from pathlib import Path


def load_words(path: Path):
    """一行一个词；带频次列的（`word 1234`）只取第一列。"""
    out = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.strip().split()
        if not parts:
            continue
        w = parts[0].lower()
        if len(w) < 3 or not w.isalpha():
            continue
        out.append(w)
    return out


def read_passwords(path: Path, top: int):
    rows = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if not line.strip():
            continue
        parts = line.split("\t") if "\t" in line else line.split()
        name = parts[0]
        count = int(parts[-1]) if len(parts) > 1 and parts[-1].isdigit() else 0
        rows.append((name, count))
        if top and len(rows) >= top:
            break
    return rows


def sha256_of(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--words", required=True, help="主词表（按频次降序，一行一个词）")
    ap.add_argument("--extra", nargs="*", default=[], help="补充词表，可多个，按顺序拼接")
    ap.add_argument("--train", default=None, help="口令频次表，用来统计词干频次")
    ap.add_argument("--train-top", type=int, default=5000)
    ap.add_argument("--out", required=True)
    ap.add_argument("--out-manifest", default=None)
    args = ap.parse_args()

    base_path = Path(args.words)
    base = []
    seen = set()
    for w in load_words(base_path):
        if w not in seen:
            seen.add(w)
            base.append(w)

    stems = []
    if args.train:
        train = read_passwords(Path(args.train), args.train_top)
        base_set = set(base)
        cnt = collections.Counter()
        for name, c in train:
            if name in base_set:
                cnt[name] += c
                continue
            for cut in range(3, len(name)):
                if name[:cut] in base_set and name[cut:].isdigit():
                    cnt[name[:cut]] += c
                    break
        stems = [w for w, _ in cnt.most_common()]

    ordered = []
    used = set()
    for w in stems:
        if w not in used:
            used.add(w)
            ordered.append(w)
    stage1 = len(ordered)
    for w in base:
        if w not in used:
            used.add(w)
            ordered.append(w)
    stage2 = len(ordered) - stage1

    extras = []
    for path in args.extra:
        added = 0
        for w in load_words(Path(path)):
            if w not in used:
                used.add(w)
                ordered.append(w)
                added += 1
        extras.append({"path": str(path), "added": added})
    stage3 = len(ordered) - stage1 - stage2

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("".join(w + "\n" for w in ordered), encoding="utf-8")

    manifest = {
        "dict_sha256": sha256_of(out),
        "words": len(ordered),
        "stems_from_train": stage1,
        "base_rest": stage2,
        "extra_rest": stage3,
        "base": {"path": str(base_path), "sha256": sha256_of(base_path)},
        "train_top": args.train_top,
        "train_sha256": sha256_of(Path(args.train)) if args.train else None,
        "extras": extras,
    }
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    if args.out_manifest:
        Path(args.out_manifest).write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())