#!/usr/bin/env python3
"""预算内覆盖率：给定 `--budget-tries`，看真实留出片里能猜出多少条。

用法（在仓库根目录）：

    python -X utf8 scripts/pwaudit_coverage.py \
        --passwords /path/to/passwords.txt --words /path/to/20k.txt \
        --outdir out/cov --n 100 --train-top 5000 --seed 1 \
        --budgets 2000000,5000000,10000000

和 `pwaudit_public_eval.py` 的区别只有一个：那边的目标是从「已经落在候选空间里」的口令里抽，
所以命中率天然接近 100%；这里**从留出片里等权抽**，不在空间里的口令就会算作没命中——
这样读出来的才是「这套规则 + 这个预算，对真实分布覆盖了多少」。

输入口径与 `pwaudit_public_eval.py` 一致：`--passwords` 每行「口令 + 频次/排名」，
前 `--train-top` 条只训练块权重与词频，后面的用来抽目标。
"""

import argparse
import hashlib
import json
import statistics
import subprocess
import sys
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
        parts = line.strip().split()
        if not parts:
            continue
        w = parts[0].lower()
        if len(w) < 3 or not w.isalpha() or w in seen:
            continue
        seen.add(w)
        out.append(w)
        if len(out) >= cap:
            break
    return out


def sha256_of(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pct(values, q):
    if not values:
        return 0
    ordered = sorted(values)
    pos = min(len(ordered) - 1, max(0, int(round(q * (len(ordered) - 1)))))
    return int(ordered[pos])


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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--passwords", required=True)
    ap.add_argument("--words", required=True)
    ap.add_argument("--outdir", required=True)
    ap.add_argument("--n", type=int, default=100)
    ap.add_argument("--train-top", type=int, default=5000)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--preset", default="basic")
    ap.add_argument("--rules", help="规则文件（--rules），优先于 --preset")
    ap.add_argument("--digit-max", type=int, default=100)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--bin", default=None)
    ap.add_argument("--order", default="score")
    ap.add_argument("--budgets", default="2000000,5000000,10000000")
    ap.add_argument("--max-len", type=int, default=20)
    ap.add_argument("--max-words", type=int, default=20000)
    ap.add_argument("--score", default=None, help="已有权重文件；给了就不再训练（大词表训练很慢）")
    ap.add_argument("--freq", default=None, help="已有词频文件；与 --score 一起用")
    args = ap.parse_args()

    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    pw_path, word_path = Path(args.passwords), Path(args.words)
    print("口令表 %s sha256=%s" % (pw_path.name, sha256_of(pw_path)))
    print("词频表 %s sha256=%s" % (word_path.name, sha256_of(word_path)))

    words = read_words(word_path, args.max_words)
    dict_path = outdir / "public.dict"
    dict_path.write_text("".join(w + "\n" for w in words), encoding="utf-8")
    space = len(words) * (len(VARIANTS) + args.digit_max)
    print("词表 %d 词，每词 %d 条候选，共 %d 条" % (len(words), len(VARIANTS) + args.digit_max, space))

    rows = read_passwords(pw_path)
    train = rows[: args.train_top]
    held = rows[args.train_top:]
    plain_train = outdir / "train.plain.jsonl"
    with plain_train.open("w", encoding="utf-8") as fh:
        for name, _count in train:
            fh.write(json.dumps({"password": name}, ensure_ascii=False) + "\n")

    # 等权抽目标：不预先筛「在空间里」，否则覆盖率会被自己定义成 100%。
    usable = [(name, count) for name, count in held
              if 3 < len(name) <= args.max_len and name.isascii() and name.isprintable()]

    def key(item):
        return hashlib.sha256(("%d:%s" % (args.seed, item[0])).encode()).hexdigest()

    picked = sorted(sorted(usable, key=key)[: args.n], key=lambda it: -it[1])
    targets = outdir / "targets.jsonl"
    plain_eval = outdir / "targets.plain.jsonl"
    with targets.open("w", encoding="utf-8") as fh, plain_eval.open("w", encoding="utf-8") as ph:
        for i, (name, _count) in enumerate(picked):
            rec = {"id": "u%04d" % i, "algo": "sha256",
                   "hash": hashlib.sha256(name.encode()).hexdigest()}
            fh.write(json.dumps(rec) + "\n")
            ph.write(json.dumps({"id": rec["id"], "password": name}, ensure_ascii=False) + "\n")
    print("等权抽出目标 %d 条（留出片 %d 条里抽）-> %s" % (len(picked), len(usable), targets))

    if args.score and args.freq:
        weights, freq = Path(args.score), Path(args.freq)
        print("用现成权重 %s / 词频 %s（不重训）" % (weights.name, freq.name))
    else:
        weights = outdir / "score.conf"
        freq = outdir / "freq.tsv"
        subprocess.run(
            [sys.executable, "-X", "utf8", "scripts/pwaudit_train.py",
             "--plain", str(plain_train), "--dict", str(dict_path),
             "--out-weights", str(weights), "--out-freq", str(freq)],
            check=True,
        )
    extra = ["--score", str(weights), "--freq", str(freq)] if args.order == "score" else []
    if args.rules:
        extra += ["--rules", str(args.rules)]
    binary = args.bin or str(Path("target") / "release" / "pwaudit")

    print("")
    print("| 预算 | 空间 | 命中 | 命中率 | 命中目标 p50 | p75 | p90 |")
    print("|---|---|---|---|---|---|---|")
    budgets = [int(b) for b in args.budgets.split(",") if b]
    for budget in budgets:
        ledger = outdir / ("ledger-%d.jsonl" % budget)
        recs = run_audit(binary, targets, dict_path, ledger, args.order, args.preset,
                         budget, args.jobs, extra)
        cracked = sum(1 for r in recs if r["verdict"] == "cracked")
        tries = [r["tries"] for r in recs if r["verdict"] == "cracked"]
        print("| %d | %d | %d | %.1f%% | %d | %d | %d |"
              % (budget, space, cracked, 100.0 * cracked / len(recs),
                 pct(tries, 0.5), pct(tries, 0.75), pct(tries, 0.9)))
    print("")
    print("读法：命中率的分母是等权抽出来的目标，不在候选空间里的也算没命中；"
          "三个分位只统计命中的目标，说明它们在预算内第几次尝试被猜出。")
    return 0


if __name__ == "__main__":
    sys.exit(main())