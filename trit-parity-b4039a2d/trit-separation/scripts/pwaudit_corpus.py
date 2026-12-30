#!/usr/bin/env python3
"""合成语料生成器：已知口令 → 哈希清单（只用于本仓评测，不含真实数据）。

两套 profile：

  classic（默认）  12 个词 × 6 种风格，和早期读数逐字节一致（seed 相同则输出相同）
  wide            120 个词 × 12 种风格，带频率偏斜（--skew），用来测「词表更杂」时的表现

产出：
  --out       哈希清单（jsonl，一行一目标）
  --plain     明文对照表（jsonl，含 password 与 style；replay 用，不进台账）
  --dict-out  词表（一行一个），可直接喂给 pwaudit --dict
"""
import argparse
import hashlib
import json
import random

WORDS12 = [
    "password", "admin", "hello", "test", "user", "welcome",
    "letmein", "qwerty", "master", "dragon", "monkey", "football",
]

# wide 用的常见词池：全部为通用英文词，不含任何真实账号或来源数据
POOL = sorted({
    "ability", "account", "action", "active", "advisor", "airport", "always", "amount",
    "anchor", "animal", "answer", "april", "artist", "aspect", "attack", "august",
    "author", "autumn", "backup", "balance", "bamboo", "banner", "battle", "beacon",
    "become", "before", "belief", "benefit", "better", "beyond", "bitcoin", "blank",
    "blue", "border", "bottle", "brain", "branch", "brave", "bridge", "bright",
    "bronze", "brother", "budget", "build", "burn", "cabin", "camera", "candle",
    "canvas", "carbon", "career", "castle", "center", "change", "charge", "chase",
    "cherry", "choice", "circle", "citizen", "clear", "client", "cloud", "coffee",
    "color", "column", "common", "company", "copper", "corner", "cotton", "count",
    "country", "couple", "course", "cover", "craft", "credit", "cricket", "crystal",
    "custom", "danger", "dawn", "dealer", "december", "decide", "deep", "degree",
    "deliver", "design", "detail", "develop", "device", "diamond", "digital", "direct",
    "doctor", "domain", "double", "dozen", "draft", "dream", "drive", "eagle",
    "early", "earth", "easily", "echo", "economy", "edge", "editor", "effect",
    "eight", "element", "eleven", "email", "empire", "energy", "engine", "enough",
    "enter", "escape", "estate", "evening", "event", "every", "exact", "example",
    "expert", "export", "express", "extend", "family", "famous", "farmer", "father",
    "feature", "february", "fence", "festival", "field", "figure", "filter", "final",
    "finger", "finish", "flame", "flash", "flight", "flower", "focus", "forest",
    "formal", "fortune", "forum", "forward", "freedom", "fresh", "friend", "frost",
    "future", "gallery", "garden", "gather", "general", "gentle", "giant", "gift",
    "ginger", "global", "golden", "gospel", "grain", "grand", "graph", "green",
    "ground", "group", "growth", "guard", "guest", "guide", "happy", "harbor",
})

CLASSIC_STYLES = ["plain", "digit1", "digit2", "year", "leet", "cap"]
WIDE_STYLES = [
    "plain", "cap", "upper", "digit1", "digit2", "digit3", "digit4",
    "year", "leet", "symbol", "sep_digit", "dup",
]
SYMBOLS = "!@#$%^&*.-_"


def leet(w: str) -> str:
    table = str.maketrans({"a": "@", "e": "3", "i": "1", "o": "0", "s": "$"})
    return w.translate(table)


def classic_password(rnd: random.Random) -> tuple[str, str]:
    """与旧版逐字节一致：调用顺序不能动。"""
    base = rnd.choice(WORDS12)
    style = rnd.choice(CLASSIC_STYLES)
    if style == "plain":
        return base, style
    if style == "digit1":
        return base + str(rnd.randint(0, 9)), style
    if style == "digit2":
        return base + str(rnd.randint(0, 99)), style
    if style == "year":
        return base + str(rnd.randint(1900, 2099)), style
    if style == "leet":
        return leet(base), style
    return base.capitalize(), style


def wide_password(rnd: random.Random, pool: list[str], skew: float) -> tuple[str, str]:
    hot = max(1, len(pool) // 5)
    if skew > 0 and rnd.random() < skew:
        base = rnd.choice(pool[:hot])
    else:
        base = rnd.choice(pool)
    style = rnd.choice(WIDE_STYLES)
    if style == "plain":
        return base, style
    if style == "cap":
        return base.capitalize(), style
    if style == "upper":
        return base.upper(), style
    if style == "digit1":
        return base + str(rnd.randint(0, 9)), style
    if style == "digit2":
        return base + str(rnd.randint(0, 99)), style
    if style == "digit3":
        return base + str(rnd.randint(0, 999)), style
    if style == "digit4":
        return base + f"{rnd.randint(0, 9999):04d}", style
    if style == "year":
        return base + str(rnd.randint(1900, 2099)), style
    if style == "leet":
        return leet(base), style
    if style == "symbol":
        return base + rnd.choice(SYMBOLS), style
    if style == "sep_digit":
        return base + rnd.choice(SYMBOLS) + str(rnd.randint(0, 9)), style
    return base + base, style


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=1000)
    ap.add_argument("--out", required=True, help="哈希清单 jsonl")
    ap.add_argument("--plain", required=True, help="明文对照 jsonl（仅评测）")
    ap.add_argument("--dict-out", default=None, help="把词表写成一行一个，供 --dict 使用")
    ap.add_argument("--profile", choices=["classic", "wide"], default="classic")
    ap.add_argument("--wordlist", default=None, help="wide 的替换词表（一行一个）")
    ap.add_argument("--skew", type=float, default=0.5, help="wide 的头部词占比，0 关闭")
    ap.add_argument("--seed", type=int, default=7)
    args = ap.parse_args()

    if args.profile == "classic":
        pool = WORDS12
    elif args.wordlist:
        with open(args.wordlist, encoding="utf-8") as f:
            pool = sorted({w.strip() for w in f if w.strip() and not w.startswith("#")})
    else:
        pool = POOL
    if not pool:
        raise SystemExit("词表为空")

    rnd = random.Random(args.seed)
    styles = {}
    with open(args.out, "w", encoding="utf-8", newline="\n") as fo, open(
        args.plain, "w", encoding="utf-8", newline="\n"
    ) as fp:
        for i in range(args.n):
            if args.profile == "classic":
                pw, style = classic_password(rnd)
            else:
                pw, style = wide_password(rnd, pool, args.skew)
            styles[style] = styles.get(style, 0) + 1
            digests = [hashlib.md5(pw.encode()), hashlib.sha1(pw.encode()), hashlib.sha256(pw.encode())]
            algo, digest = rnd.choice([("md5", digests[0]), ("sha1", digests[1]), ("sha256", digests[2])])
            uid = f"u{i:04d}"
            fo.write(json.dumps({"id": uid, "algo": algo, "hash": digest.hexdigest()}, ensure_ascii=False) + "\n")
            fp.write(json.dumps({"id": uid, "password": pw, "style": style}, ensure_ascii=False) + "\n")

    if args.dict_out:
        with open(args.dict_out, "w", encoding="utf-8", newline="\n") as fd:
            fd.write("\n".join(pool) + "\n")

    print(f"生成 {args.n} 条（profile={args.profile}，词表 {len(pool)} 词，seed={args.seed}）：{args.out} / {args.plain}")
    print("风格分布：" + "  ".join(f"{k}={v}" for k, v in sorted(styles.items())))


if __name__ == "__main__":
    main()
