#!/usr/bin/env python3
"""导出真实 STS 句向量（官方 CLS pooling + L2 normalize），供跨模型家族复验。

与 `export_sts_embeddings.py` 的区别：该脚本沿用 mean pooling 用于 MiniLM；
本脚本按 `BAAI/bge-small-en-v1.5` 等模型的官方 `1_Pooling/config.json` 使用 CLS
token（last_hidden_state[:, 0]）后再 L2 normalize，并在输出元数据记录 `pooling`。

运行：
  python3 crates/trit-wspace/examples/export_sts_cls_embeddings.py \
    --out /tmp/sts_pairs_cls_embeddings.json --model BAAI/bge-small-en-v1.5
"""

import argparse
import json

import torch
from datasets import load_dataset
from transformers import AutoModel, AutoTokenizer


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True)
    parser.add_argument("--model", default="BAAI/bge-small-en-v1.5")
    parser.add_argument("--dataset", default="mteb/stsbenchmark-sts")
    parser.add_argument("--split", default="test")
    parser.add_argument("--threshold", type=float, default=4.0)
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--max-length", type=int, default=128)
    parser.add_argument("--limit", type=int, default=0)
    return parser.parse_args()


@torch.no_grad()
def embed_cls(texts, tokenizer, model, batch_size, max_length):
    model.eval()
    vectors = []
    for start in range(0, len(texts), batch_size):
        batch = texts[start : start + batch_size]
        encoded = tokenizer(
            batch,
            padding=True,
            truncation=True,
            max_length=max_length,
            return_tensors="pt",
        )
        hidden = model(**encoded).last_hidden_state
        pooled = torch.nn.functional.normalize(hidden[:, 0, :], p=2, dim=1)
        vectors.extend(pooled.cpu().tolist())
    return vectors


def main():
    args = parse_args()
    tokenizer = AutoTokenizer.from_pretrained(args.model)
    model = AutoModel.from_pretrained(args.model)
    rows = load_dataset(args.dataset, split=args.split)
    if args.limit:
        rows = rows.select(range(min(args.limit, len(rows))))
    sentences = []
    for row in rows:
        sentences.append(row["sentence1"])
        sentences.append(row["sentence2"])
    vectors = embed_cls(sentences, tokenizer, model, args.batch_size, args.max_length)
    dim = int(model.config.hidden_size)
    if len(vectors[0]) != dim:
        raise RuntimeError(f"embedding dim {len(vectors[0])} != hidden_size {dim}")
    pairs = []
    for index, row in enumerate(rows):
        score = float(row["score"])
        pairs.append(
            {
                "sentence1": row["sentence1"],
                "sentence2": row["sentence2"],
                "a": vectors[2 * index],
                "b": vectors[2 * index + 1],
                "score": score,
                "label": "positive" if score >= args.threshold else "negative",
            }
        )
    positive = sum(1 for pair in pairs if pair["label"] == "positive")
    payload = {
        "source": f"{args.dataset}:{args.split}",
        "model": args.model,
        "pooling": "cls",
        "dim": dim,
        "score_threshold": args.threshold,
        "pairs_count": len(pairs),
        "positive": positive,
        "negative": len(pairs) - positive,
        "pairs": pairs,
    }
    with open(args.out, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, ensure_ascii=False)
    print(
        json.dumps(
            {
                "out": args.out,
                "pairs": len(pairs),
                "positive": positive,
                "negative": len(pairs) - positive,
                "dim": dim,
                "pooling": "cls",
            }
        )
    )


if __name__ == "__main__":
    main()