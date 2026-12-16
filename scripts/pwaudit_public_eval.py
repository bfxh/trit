#!/usr/bin/env python3
"""在公开口令频次表上评测排序：词表与后缀分布都来自公开数据，不自己造分布。

用法（在仓库根目录）：

    python -X utf8 scripts/pwaudit_public_eval.py \
        --passwords /path/to/passwords.txt --words /path/to/20k.txt \
        --outdir out/public [--n 400] [--train-top 5000] [--seed 1]

输入口径：

- `--passwords`：每行「口令 + 频次/排名」，制表符或空格分隔（zxcvbn 的 `data/passwords.txt` 即此格式，
  按出现频次降序）。前 `--train-top` 条只用来训练块权重与词频，后面的条用来抽评测目标，两段不重叠。
- `--words`：公开词频表（每行一个词，按频次降序），只取长度 ≥ 3 的小写去重词，上限 20000 个。

脚本做四件事：写词表、切训练片、从留出片抽「落在候选空间里」的目标、跑多个顺序比 tries。
不联网：两个输入文件由使用者自己下载，脚本只打印它们的 sha256 便于复现。
"""

import argparse
import hashlib
import json
import statistics
import subprocess
import sys
from collections import Counter
from pathlib import Path

SYMBOLS = "!@#$%^&*.-_"
VARIANTS = ["dict", "lower", "upper", "cap", "rev", "dup", "leet"]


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


def build_index(words):
    """变体串 -> 词（同串取更长的词），以及词集合（按前缀切分查后缀）。"""
    variant_map = {}
    for word in words:
        for variant in VARIANTS:
            rendered = render_variant(word, variant)
            if not rendered:
                continue
            prev = variant_map.get(rendered)
            if prev is None or len(word) > len(prev[1]):
                variant_map[rendered] = ("v:" + variant, word)
    return variant_map, set(words)


def classify(password: str, index, digit_max: int):
    """按 rank 的块序找第一个能生成它的块，返回 (块键, 词) 或 None。"""
    variant_map, word_set = index
    got = variant_map.get(password)
    if got:
        return got
    best = None
    for cut in range(3, len(password)):
        word = password[:cut]
        if word not in word_set:
            continue
        rest = password[cut:]
        if not rest.isdigit():
            continue
        if int(rest) >= digit_max:
            continue
        fam = "d%d" % len(rest) if len(rest) <= 3 else "d4"
        if best is None or len(word) > len(best[1]):
            best = (fam, word)
    return best


def read_passwords(path: Path):
    rows = []
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.rstrip("\n")
        if not line.strip():
            continue
        parts = line.split("\t") if "\t" in line else line.split()
        name = parts[0]
        count = 0
        if len(parts) > 1 and parts[-1].isdigit():
            count = int(parts[-1])
        rows.append((name, count))
    return rows


def read_words(path: Path, cap: int):
    out, seen = [], set()
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        w = line.strip().lower()
        if len(w) < 3 or not w.isalpha() or w in seen:
            continue
        seen.add(w)
        out.append(w)
        if len(out) >= cap:
            break
    return out


def sha256_of(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run_audit(binary, targets, dict_path, out_path, order, preset, budget, jobs, extra):
    cmd = [
        binary, "--targets", str(targets), "--dict", str(dict_path),
        "--i-own-this", "公开口令频次表（只做排序评测）", "--preset", preset,
        "--order", order, "--budget-tries", str(budget), "--jobs", str(jobs),
        "--out", str(out_path),
    ] + extra
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise SystemExit("pwaudit 退出 %d：%s" % (proc.returncode, proc.stderr.strip()[:400]))
    rows = []
    for line in out_path.read_text(encoding="utf-8").splitlines():
        rec = json.loads(line)
        if rec.get("kind") == "meta":
            continue
        rows.append(rec)
    return rows


def pct(values, q):
    if not values:
        return 0.0
    ordered = sorted(values)
    pos = min(len(ordered) - 1, max(0, int(round(q * (len(ordered) - 1)))))
    return float(ordered[pos])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--passwords", required=True)
    ap.add_argument("--words", required=True)
    ap.add_argument("--outdir", required=True)
    ap.add_argument("--n", type=int, default=400)
    ap.add_argument("--train-top", type=int, default=5000)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--preset", default="basic")
    ap.add_argument("--digit-max", type=int, default=100)
    ap.add_argument("--budget", type=int, default=2000000)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--bin", default=None)
    ap.add_argument("--orders", default="word,class,rank,score,feature")
    args = ap.parse_args()

    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    pw_path, word_path = Path(args.passwords), Path(args.words)
    print("口令表 %s sha256=%s" % (pw_path.name, sha256_of(pw_path)))
    print("词频表 %s sha256=%s" % (word_path.name, sha256_of(word_path)))

    words = read_words(word_path, 20000)
    dict_path = outdir / "public.dict"
    dict_path.write_text("".join(w + "\n" for w in words), encoding="utf-8")
    space = len(words) * (len(VARIANTS) + args.digit_max)
    print("词表 %d 词，每词 %d 条候选，共 %d 条" % (len(words), len(VARIANTS) + args.digit_max, space))

    rows = read_passwords(pw_path)
    train = rows[: args.train_top]
    held = rows[args.train_top:]
    print("口令表 %d 条：训练片 %d 条，留出片 %d 条" % (len(rows), len(train), len(held)))

    plain_train = outdir / "train.plain.jsonl"
    with plain_train.open("w", encoding="utf-8") as fh:
        for name, _count in train:
            fh.write(json.dumps({"password": name}, ensure_ascii=False) + "\n")

    index = build_index(words)
    covered = [(name, count) for name, count in held if classify(name, index, args.digit_max)]
    print("留出片里落在候选空间内 %d / %d 条" % (len(covered), len(held)))
    if len(covered) < args.n:
        raise SystemExit("可选目标 %d 条，不够 --n %d" % (len(covered), args.n))

    def key(item):
        return hashlib.sha256(("%d:%s" % (args.seed, item[0])).encode()).hexdigest()

    picked = sorted(sorted(covered, key=key)[: args.n], key=lambda it: -it[1])
    targets = outdir / "targets.jsonl"
    plain_eval = outdir / "targets.plain.jsonl"
    with targets.open("w", encoding="utf-8") as fh, plain_eval.open("w", encoding="utf-8") as ph:
        for i, (name, _count) in enumerate(picked):
            rec = {"id": "u%04d" % i, "algo": "sha256",
                   "hash": hashlib.sha256(name.encode()).hexdigest()}
            fh.write(json.dumps(rec) + "\n")
            ph.write(json.dumps({"id": rec["id"], "password": name}, ensure_ascii=False) + "\n")
    print("抽出目标 %d 条 -> %s" % (len(picked), targets))

    weights = outdir / "score.conf"
    freq = outdir / "freq.tsv"
    subprocess.run(
        [sys.executable, "-X", "utf8", "scripts/pwaudit_train.py",
         "--plain", str(plain_train), "--dict", str(dict_path),
         "--out-weights", str(weights), "--out-freq", str(freq)],
        check=True,
    )
    hits = [classify(name, index, args.digit_max) for name, _c in train]
    fam = Counter(h[0] for h in hits if h)
    word_hits = Counter(h[1] for h in hits if h)
    print("训练片块的命中数（前 6）：%s" % fam.most_common(6))
    print("训练片覆盖 %d / %d 条，命中词 %d 个；前 6：%s"
          % (sum(fam.values()), len(train), len(word_hits), word_hits.most_common(6)))

    binary = args.bin or str(Path("target") / "release" / "pwaudit")
    orders = [o for o in args.orders.split(",") if o]
    results = {}
    baseline = None
    for order in orders:
        extra = []
        if order == "score":
            extra = ["--score", str(weights), "--freq", str(freq)]
        ledger = outdir / ("ledger-%s.jsonl" % order)
        recs = run_audit(binary, targets, dict_path, ledger, order, args.preset,
                         args.budget, args.jobs, extra)
        tries = [r["tries"] for r in recs]
        cracked = sum(1 for r in recs if r["verdict"] == "cracked")
        results[order] = recs
        if baseline is None:
            baseline = tries
        print("%-8s n=%d cracked=%d median=%d p75=%d p90=%d"
              % (order, len(tries), cracked, statistics.median(tries),
                 pct(tries, 0.75), pct(tries, 0.9)))

    # J7：候选集合不变 ⇒ 只要一边命中，另一边必须命中且命中同一个；「预算内没跑到」
    # 不算不一致（那是预算太小，不是候选缺失），但要如实数出来。
    def hit_map(recs):
        return {r["id"]: (r["verdict"], r.get("found_sha256")) for r in recs}

    base = hit_map(results[orders[0]])
    bad, skipped = 0, 0
    for order in orders[1:]:
        got = hit_map(results[order])
        for tid, (verdict, found) in base.items():
            other = got[tid]
            if "not_within_budget" in (verdict, other[0]):
                skipped += 1
                continue
            if verdict != other[0] or found != other[1]:
                bad += 1
    if bad:
        print("J7 命中结果比对：不一致 %d 条（%s 为基准）" % (bad, orders[0]))
        return 1
    print("J7 命中结果比对：一致（%d 顺序，跳过预算内未跑到的 %d 对）" % (len(orders), skipped))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())