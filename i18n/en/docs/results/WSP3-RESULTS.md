# WSP3 (RLE second-stage compression) measurements: no gain on real MiniLM

> Conclusion: WSP3 works on "all-equal/low-entropy" artifacts (the 8×32 all-`+1` network in `tests/wsp3.rs` does shrink),
> but on real ternary weights it is **0.7% larger than WSP2 instead**; 2-bit is already near the entropy floor. RLE is not the right answer here,
> so entropy coding is paused for now.

## 1. Readings (all-MiniLM-L6-v2, 103 tensors)

| Container | Total bytes | Relative to WSP1 | Relative to WSP2 |
|---|---:|---:|---:|
| WSP1 (text) | 46,608,788 | 100% | — |
| WSP2 (2-bit) | 5,985,699 | 12.8% | 100% |
| WSP3 (WSP2 + PackBits RLE) | 6,025,083 | 12.9% | **100.7%** |

Reproduce:

```bash
trit-wspace import-safetensors-dir model.safetensors --out model/
for f in model/*.wsp; do
  trit-wspace pack-artifact "$f" --out "${f%.wsp}.wsp2"
  trit-wspace pack-artifact "$f" --out "${f%.wsp}.wsp3" --rle
done
stat -c %s model/*.wsp2 | awk '{s+=$1} END {print s}'
```

Local readings: `WSP1=46608788 WSP2=5985699 (12%) WSP3=6025083 (100% of WSP2)`.

## 2. Why RLE is ineffective

For the same batch of WSP1 trit sequences (22,713,216 trits):

| Metric | Reading |
|---|---:|
| Distribution `0 / + / -` | 31.4% / 34.3% / 34.3% |
| Mean run length | 1.500 |
| Fraction of runs ≥ 3 | 11.1% |
| Entropy | 1.584 bit/trit |
| Fixed 2-bit | 2 bit/trit |
| Theoretical entropy-coding lower bound | 79.2% of WSP2 |

A mean run length of 1.5 and only 11% of runs ≥3 mean neither byte-level nor ternary-level RLE can gain anything;
2-bit is only 20.8% above the entropy floor, and further compression needs Huffman/arithmetic coding (high cost, limited gain).

## 3. Boundaries

- WSP3 is kept for low-entropy/all-equal artifacts; do not use `--rle` on real weights, since WSP2 is already 12.8% of WSP1.
- Unproven: other models (with different sparsity) may have lower entropy; this was not re-measured on larger models/GPUs.

## 4. WSP4: static Huffman (implemented, 82.7% of WSP2)

`WSP4` = `magic "WSP4" | version 1 | method u8 | raw_len u64 | 256 码长 + 位流 | checksum`;
method=0 stores raw data (falls back when compression does not shrink the payload).

| Container | Total bytes | Relative to WSP2 |
|---|---:|---:|
| WSP2 | 5,985,699 | 100% |
| WSP3 (RLE) | 6,025,083 | 100.7% |
| **WSP4 (Huffman)** | **4,953,834** | **82.7%** |

For the same 103 WSP1 files, `pack-artifact --huffman` generates `.wsp4` and the sizes are summed; 82.7% is 0.7 pp away from the
byte-entropy lower bound of 82.0% (code-table header + bitstream padding).

Lossless verification: all 103 `.wsp4` files were unpacked with `unpack-artifact` back to WSP1 and are **byte-identical**
to the original `.wsp` (`cmp -s` passed 103/103).

Conclusion: entropy coding is the right answer here; RLE only fits low-entropy/all-equal artifacts.

## 5. rANS prototype: no better than Huffman (negative result)

Static rANS (byte-level, M=2^12, 32-bit state) prototype on the same 103 WSP2 files:

| Encoding | Total bytes | Relative to WSP2 |
|---|---:|---:|
| Huffman (WSP4) | 4,953,834 | 82.76% |
| rANS (prototype) | 4,991,451 | 83.39% |

- Large file (word_embeddings 3,059,855 bytes): Huffman 2,509,647 vs rANS 2,519,115 (rANS +0.38%).
- 160KB file (intermediate.dense): rANS 133,835 vs Huffman 134,520 (rANS −0.5%).
- Reason: quantization error from normalizing to 4096 + 512B frequency table; Huffman's integer code-length loss is smaller on real data.
- Conclusion: do not implement rANS (negative gain); WSP4 keeps Huffman + method=0 fallback.