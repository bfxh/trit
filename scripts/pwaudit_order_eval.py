#!/usr/bin/env python3
"""顺序评测（固定小语料）：只比「命中前猜了几个」，不碰判定。

与 `pwaudit_seeds.py` 的分工：那个走 wide 语料（每目标几百万候选，`--order feature`
的 200 万上限直接拒），适合评 `class` / `rank` / `score` 这类块序；这个用 48 词小词表，
候选空间刚好装得下候选级排序，用来做 `feature` 的对照。两者都只读台账里的 `tries`。

语料是合成的，但口令与词表同源：每个目标的口令由词表里的某个词加后缀得到，
所以口令一定落在候选空间里，`tries` 只反映顺序好坏。seed 只改词表的行序，
目标集合固定——这样差异不来自「换了批目标」，而来自「同一个目标被排到了第几位」。

用法：
  python3 scripts/pwaudit_eval.py --n 64 --seeds 5 --outdir /tmp/eval
  python3 scripts/pwaudit_eval.py --n 8 --seeds 1 --orders word,rank   # 冒烟
"""

import argparse
import hashlib
import json
import random
import statistics
import subprocess
import sys
from pathlib import Path

# 48 个常用英文词：真词表里这些词一定在，顺序评测才有意义
WORDS = [
    "tiger", "maple", "river", "cloud", "stone", "happy", "green", "light",
    "music", "ocean", "panda", "queen", "robot", "sunny", "table", "vivid",
    "water", "young", "zebra", "apple", "brave", "candy", "delta", "eagle",
    "flame", "giant", "honey", "ivory", "joker", "knife", "lemon", "magic",
    "noble", "olive", "piano", "quiet", "rainy", "silver", "train", "ultra",
    "video", "white", "xenon", "yacht", "zonal", "amber", "bison", "coral",
]

RULES = """# 评测用规则：词变形 + 四位数字后缀，不叠年份（年份另开一档）
variants  = dict, lower, cap, upper, leet
digit_max = 1000
years     = 1900-2099
"""


def variants_of(w: str):
    """与 rules.rs 的 dict/lower/cap/upper/leet 对齐（leet 用 @ 0 1 $ 四个替换）。"""
    leet = w.replace("a", "@").replace("o", "0").replace("i", "1").replace("s", "$")
    return {"dict": w, "lower": w.lower(), "cap": w.capitalize(), "upper": w.upper(), "leet": leet}


def make_corpus(n: int, outdir: Path) -> list[dict]:
    """造 n 个目标：每个口令 = 词的某个变形 + 后缀，后缀覆盖数字/年份/符号三类。"""
    rng = random.Random(20261215)  # 固定种子：目标集合跨 seed 不变
    targets = []
    for i in range(n):
        w = WORDS[i % len(WORDS)]
        v = variants_of(w)
        # 只有「裸词变形」和「原词 + 数字/年份」在候选空间里：数字与年份块只接原词，
        # 不接变形后的词（rules.rs 的 for_each_by_class 就是这么铺的）。语料必须照这个来。
        kind = i % 6
        if kind <= 2:
            pw = v["dict"] + str(rng.randrange(0, 1000))
        elif kind == 3:
            pw = v["dict"] + str(rng.randrange(1950, 2010))
        elif kind == 4:
            pw = v["cap"]
        else:
            pw = v["upper"]
        targets.append({"id": f"t{i:03d}", "pw": pw})
    return targets


def write_targets(targets: list[dict], path: Path):
    lines = []
    for t in targets:
        h = hashlib.md5(t["pw"].encode()).hexdigest()
        lines.append(f"{t['id']}\tmd5\t{h}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def write_dict(seed: int, path: Path):
    """seed 只改行序；词集合不变，所以候选集合不变。"""
    words = list(WORDS)
    random.Random(seed).shuffle(words)
    path.write_text("\n".join(words) + "\n", encoding="utf-8")


def run_one(binary: Path, targets: Path, dict_path: Path, rules: Path, order: str, out: Path, budget: int):
    cmd = [
        str(binary),
        "--targets", str(targets),
        "--dict", str(dict_path),
        "--rules", str(rules),
        "--order", order,
        "--budget-tries", str(budget),
        "--jobs", "1",
        "--i-own-this", "评测用合成语料，本地跑",
        "--out", str(out),
    ]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"pwaudit 退出 {r.returncode}：{r.stderr[-400:]}")
    rows = [json.loads(l) for l in out.read_text(encoding="utf-8").splitlines() if l.strip()]
    return {d["id"]: d for d in rows if d.get("verdict") in ("cracked", "not_within_budget")}


def stats(xs: list[int]) -> dict:
    xs = sorted(xs)
    if not xs:
        return {}

    def q(p):
        return xs[min(len(xs) - 1, int(round(p * (len(xs) - 1))))]

    return {
        "n": len(xs),
        "median": statistics.median(xs),
        "p75": q(0.75),
        "p90": q(0.90),
        "max": xs[-1],
        "mean": round(statistics.fmean(xs), 1),
    }


def self_test() -> int:
    """纯 Python 夹具：变形、语料确定性、分位统计、落盘格式各钉一条反证。"""
    import tempfile

    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, cond))

    v = variants_of("tiger")
    check("variants_of 五种变形", sorted(v) == ["cap", "dict", "leet", "lower", "upper"])
    check("variants_of cap 首字母大写", v["cap"] == "Tiger")
    check("variants_of upper 全大写", v["upper"] == "TIGER")
    check("variants_of leet 替换 a/o/i/s", variants_of("saint")["leet"] == "$@1nt")

    c1, c2 = make_corpus(64, Path(".")), make_corpus(64, Path("."))
    check("make_corpus 跨调用确定", c1 == c2)
    check("make_corpus 目标数", len(c1) == 64)
    check("make_corpus id 唯一", len({t["id"] for t in c1}) == 64)
    check("make_corpus kind4 是 cap", c1[4]["pw"] == variants_of(WORDS[4])["cap"])
    check("make_corpus kind5 是 upper", c1[5]["pw"] == variants_of(WORDS[5])["upper"])
    check("make_corpus kind0 是原词+数字",
          c1[0]["pw"].startswith(WORDS[0]) and c1[0]["pw"][len(WORDS[0]):].isdigit())

    st = stats([10, 20, 30, 40, 50, 60, 70, 80, 90, 100])
    check("stats n", st["n"] == 10)
    check("stats median", st["median"] == 55)
    check("stats p75", st["p75"] == 80)
    check("stats p90", st["p90"] == 90)
    check("stats max", st["max"] == 100)
    check("stats mean", st["mean"] == 55.0)
    check("stats 空表返回空 dict", stats([]) == {})

    with tempfile.TemporaryDirectory() as td:
        tp = Path(td) / "targets.tsv"
        write_targets(c1[:2], tp)
        rows = [l.split("\t") for l in tp.read_text(encoding="utf-8").splitlines()]
        check("write_targets 每目标一行", len(rows) == 2)
        check("write_targets 列形 id/md5/hash",
              rows[0][0] == "t000" and rows[0][1] == "md5" and len(rows[0]) == 3)
        check("write_targets hash 是 md5(pw)",
              rows[0][2] == hashlib.md5(c1[0]["pw"].encode()).hexdigest())
        d1, d2 = Path(td) / "d1.txt", Path(td) / "d2.txt"
        write_dict(1, d1)
        write_dict(2, d2)
        l1 = d1.read_text(encoding="utf-8").splitlines()
        l2 = d2.read_text(encoding="utf-8").splitlines()
        check("write_dict 行数=词表", len(l1) == len(WORDS))
        check("write_dict 集合不变", sorted(l1) == sorted(WORDS) == sorted(l2))
        check("write_dict 不同 seed 顺序不同", l1 != l2)
        write_dict(1, d2)
        check("write_dict 同 seed 可复现", d2.read_text(encoding="utf-8").splitlines() == l1)

    failed = [label for label, ok in checks if not ok]
    for label in failed:
        print(f"  FAIL {label}")
    print(f"self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    return 1 if failed else 0


def main():
    if "--self-test" in sys.argv[1:]:
        return self_test()
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=64, help="目标数")
    ap.add_argument("--seeds", type=int, default=5, help="词表行序的 seed 个数")
    ap.add_argument("--orders", default="word,class,rank")
    ap.add_argument("--budget-tries", type=int, default=200000)
    ap.add_argument("--outdir", default="/tmp/pwaudit-eval")
    ap.add_argument("--binary", default="./target/release/pwaudit")
    args = ap.parse_args()

    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    corpus = outdir / "corpus"
    corpus.mkdir(exist_ok=True)
    targets = make_corpus(args.n, corpus)
    write_targets(targets, corpus / "targets.tsv")
    (corpus / "rules.txt").write_text(RULES, encoding="utf-8")

    orders = [o.strip() for o in args.orders.split(",") if o.strip()]
    per_order: dict[str, list[int]] = {o: [] for o in orders}
    per_seed: dict[tuple[str, int], dict] = {}
    binary = Path(args.binary)

    for seed in range(1, args.seeds + 1):
        d = corpus / f"dict-{seed}.txt"
        write_dict(seed, d)
        for order in orders:
            led = outdir / f"ledger-{order}-s{seed}.jsonl"
            res = run_one(binary, corpus / "targets.tsv", d, corpus / "rules.txt", order, led, args.budget_tries)
            tries = []
            for t in targets:
                row = res.get(t["id"], {})
                if row.get("verdict") == "cracked":
                    tries.append(row["tries"])
            st = stats(tries) or {"n": 0, "median": 0, "p75": 0, "p90": 0, "max": 0, "mean": 0}
            per_seed[(order, seed)] = st | {"cracked": len(tries), "total": len(targets)}
            per_order[order].extend(tries)
            print(f"seed {seed} {order:5s} cracked {len(tries)}/{len(targets)} median {per_seed[(order, seed)]['median']}")

    print()
    print(f"{'order':6s} {'n':>5s} {'median':>8s} {'p75':>7s} {'p90':>7s} {'mean':>9s} {'max':>8s}")
    summary = {}
    for order in orders:
        s = stats(per_order[order])
        summary[order] = s
        print(f"{order:6s} {s['n']:5d} {s['median']:8.1f} {s['p75']:7.0f} {s['p90']:7.0f} {s['mean']:9.1f} {s['max']:8.0f}")

    # 多 seed 稳定性：看每个 seed 的 median 波动，而不是只看合并后的一个数
    print()
    for order in orders:
        meds = [per_seed[(order, s)]["median"] for s in range(1, args.seeds + 1)]
        spread = max(meds) - min(meds)
        print(f"{order:6s} median 逐 seed: {meds}  极差 {spread}")

    (outdir / "summary.json").write_text(
        json.dumps({"orders": summary, "per_seed": {f"{o}-s{s}": v for (o, s), v in per_seed.items()}},
                   ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"\n汇总：{outdir / 'summary.json'}")


if __name__ == "__main__":
    sys.exit(main())