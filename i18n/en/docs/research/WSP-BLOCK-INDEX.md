# WSP2 block index and random access

Status: **implemented** (`BlockIndex` in `crates/trit-wspace/src/wsp2.rs` + CLI `index-artifact` / `read-block`).
The index records only layer/row-block offsets and does not copy weights; WSP3/WSP4 are outer compressed streams over WSP2 and cannot be read randomly
by block; the indexer explicitly refuses them.

## 1. Index format (JSON)

```json
{
  "magic": "WSP2-IDX",
  "version": 1,
  "source_bytes": 3059855,
  "source_checksum": 123,
  "block_rows": 64,
  "layers": [
    {
      "index": 0,
      "rows": 30522,
      "cols": 384,
      "has_bias_f32": false,
      "layer_offset": 7,
      "scales_offset": 16,
      "bias_f32_offset": null,
      "trits_offset": 122096,
      "bias_offset": 3053968,
      "end_offset": 3059848,
      "row_blocks": [
        {"row_start": 0, "row_end": 64, "trits_offset": 122096, "trits_len": 6144}
      ]
    }
  ]
}
```

- `layer_offset..end_offset` is the layer's byte range in WSP2; `scales/bias_f32/trits/bias`
  each have their own offset.
- `row_blocks` are increasing by row, non-overlapping, covering `0..rows`; default 64 rows per block.
- `source_checksum` is the WSP2 trailer FNV-1a; `index-artifact` does one full check during scan.

## 2. Read semantics

- `BlockIndex::read_layer` / `read_layer_io`: read the whole layer.
- `BlockIndex::read_rows` / `read_rows_io`: read `row_start..row_start+rows`; across blocks, concatenate block by block.
- 2-bit trits block start is rounded down to a byte boundary; decode the prefix then slice the target rows; same for bias.
- `read_*_io` only `seek` + `read_exact` the scales/trits/bias bytes needed for the target block.
- Default lightweight check: file length + trailer checksum; `read-block --verify` reruns `scan` for full FNV.

## 3. CLI

```bash
trit-wspace index-artifact model.wsp2 --out model.idx
trit-wspace read-block model.wsp2 --index model.idx --layer 0 \
  --row-start 0 --rows 64 --out part.wsp
```

`read-block` outputs a single-layer WSP1 (`--out` can continue to be edited or go through a transaction); the JSON report contains
`layer/row_start/rows/cols/layer_bytes`.

## 4. Real readings (all-MiniLM-L6-v2, 103 tensors)

| Item | Value |
|---|---:|
| WSP1 total text bytes | 46,608,788 |
| WSP2 total bytes | 5,985,699 |
| Total index bytes (103 `.idx`) | 165,978 (2.77% of WSP2) |
| word_embeddings layer | 30522 × 384, 477 blocks |
| Whole layer bytes | 3,059,840 |
| First block 64 rows trits + scales + bias | 6,144 + 256 + 16 = 6,416 (0.21% of whole layer) |

Timings (release, local machine, mean of 20 runs):

| Command | Time |
|---|---:|
| `read-block` 64 rows | 36 ms |
| `unpack-artifact` whole layer | 202 ms |

Another round of 10 readings gave 75 ms / 248 ms (local variation), ratio about 5.6–6.4×. `read-block`'s time
includes process startup and writing the WSP1 output, not pure I/O.

Reproduce:

```bash
# 从 safetensors 导入 WSP1 目录后
for f in model/*.wsp; do
  trit-wspace pack-artifact "$f" --out "${f%.wsp}.wsp2"
  trit-wspace index-artifact "${f%.wsp}.wsp2" --out "${f%.wsp}.idx"
done
trit-wspace read-block model/0004-embeddings.word_embeddings.weight.wsp2 \
  --index model/0004-embeddings.word_embeddings.weight.idx \
  --layer 0 --row-start 0 --rows 64 --out part.wsp
```

## 5. Boundaries (unproven section)

- WSP3/WSP4 are outer compressed streams over WSP2 (RLE / whole-stream Huffman) and cannot be read randomly by block;
  `index-artifact` errors on them. Random reading of WSP4 would require block-wise compression (independent code tables per block),
  which sacrifices compression ratio.
- No mmap: `read_*_io` uses `seek + read_exact`; combining with `trit-mmap` not done.
- Block size fixed at 64 rows, no per-layer/per-byte adaptive blocks.
- Consistency between index and source file by default checks only length + trailer checksum; `--verify` does full FNV.
- No index merging/directory-level index; the 103 `.idx` files are per-file independent.
- Only tested at MiniLM scale; larger models / single layers >1GB not retested.