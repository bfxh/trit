# Ternary-weight GGUF container (`trit-export`)

Status: **implemented** (`crates/trit-export/src/lib.rs`, ops layer). Covers only the minimal GGUF v3 subset needed to read/write ternary 2D tensors,
not a full implementation of upstream GGUF; unknown types/non-2D/non-ternary tensors all error explicitly.

## 1. File layout (little-endian)

```text
magic "GGUF" | version u32=3 | tensor_count u64 | metadata_kv_count u64
metadata × count: key(string) | type u32 | value
tensor_info × count: name(string) | n_dims u32 | dims u64[n_dims] | type u32 | offset u64
padding 到 32 字节
data: 每个张量按 offset（相对 data 起点）写入，张量之间按 32 字节对齐
```

- `string` = `u64` length + UTF-8 bytes (consistent with GGUF spec).
- Metadata only accepts `u32`(4) / `f32`(6) / `string`(8); other types report `MetaType`.
- Tensors are only 2D, `dims = [cols, rows]` (`ne[0] = cols`, consistent with GGML's contiguous-dimension convention).

## 2. Ternary tensor type `TYPE_TRIT = 100`

Single tensor layout in the data region:

```text
trits   : rows×cols 个 trit，trit-codec 5 trits/byte（canonical padding，低位在前）
scales  : rows × f32（小端）
bias    : rows 个 trit，trit-codec 5 trits/byte
```

- `offset` points to the start of trits; `scales` immediately follows; `bias` at the end.
- Size: `ceil(rows×cols/5) + rows×4 + ceil(rows/5)` bytes (`trit_export::tensor_size`).

## 3. Consistency with `trit-codec`

trits and bias directly call `trit_codec::pack::pack`; decoding uses `unpack_canonical`:
illegal bytes (243..=255) and non-canonical padding are rejected. Tests look up the byte string from
`pack::pack` bit by bit in the GGUF output, pinning "bit-for-bit identical".

> Why keep two copies: `trit-export` is a publishable crate, `trit-codec` is an experimental layer
> (`publish = false`), and `scripts/publish_graph.py` forbids publishable crates from depending on experimental layers.
> The two implementations are cross-checked with fixed byte strings in `tests/gguf.rs`, guaranteeing wire-format consistency; unifying with upstream
> requires first moving packing down into a publishable crate.

## 4. WSP1 directory round trip (CLI)

`trit-wspace` provides two subcommands, directory convention same as `import-safetensors-dir` / `export-safetensors-dir`:
`manifest.json` + `NNNN-<name>.wsp`, each `.wsp` a single-layer WSP1.

```bash
trit-wspace export-gguf <dir> --out model.gguf
trit-wspace import-gguf model.gguf --out <dir>
```

- `export-gguf` reads manifest's `name/file`, writes each layer as one `TYPE_TRIT` tensor; metadata only writes
  `trit.wsp1 = 1` (U32), does not guess model name/architecture. Disk write is temp file + rename.
- `import-gguf` only accepts `TYPE_TRIT` 2D tensors; each tensor becomes a single-layer `.wsp`, the new
  `manifest.json` records `source` / `tensors` / `metadata` (list of metadata key names).
- Bad input (magic/version/unknown type/non-2D/illegal scale/multi-layer WSP1) all error, no half-written output.

Real model readings (all-MiniLM-L6-v2, 103 2D tensors, re-verified 2026-11-23 with `gguf-audit`):

| Item | Value |
|---|---:|
| Tensor count (import / after round trip) | 103 / 103 |
| WSP1 directory (import side, incl. manifest) | 46,632,758 bytes |
| WSP1 directory (after GGUF round trip, incl. manifest) | 46,369,454 bytes |
| GGUF (`TYPE_TRIT`) | 4,772,288 bytes |
| GGUF effective tensor bytes (`trit_bytes`) | 4,762,066 bytes |
| `.wsp` byte-identical after round trip | 67 / 103 |
| Semantic core identical (trits / ternary bias / scale bit patterns) | 103 / 103 |
| Mismatched | 36 / 103, all `.weight` with `biasf` |
| Manifest `vector` flag preserved | 0 / 63 |
| Manifest `bias` flag preserved | 0 / 37 |

Reproduce command (directory can be rebuilt from safetensors via `import-safetensors-dir`):

```bash
trit-wspace gguf-audit tensors/ --out gguf-audit.json
```

`gguf-audit`'s `ok=true` only states the **semantic core** is lossless, not byte-for-byte lossless; `bytes_identical=67/103`
and `biasf_lost=36` are known container expressiveness gaps, explicitly listed by the audit, not mixed into failure. Manifest's
`vector` / `bias` flags are not written back on import, so all 63 vector artifact flags and 37 bias pairing flags are lost
(the WSP1 files themselves still recover as 1D vectors).

The 36 mismatched files differ only in the `biasf` line and checksum: `TYPE_TRIT` stores only ternary bias, not f32 bias
magnitude. `biasf` is optional reading information in WSP1 (the behavioral criterion is still ternary bias), so behavior-equivalent, text-inequivalent.
When you need to preserve f32 bias, keep using WSP1 directories; don't treat GGUF as a lossless backup.

## 5. Boundaries (unproven section)

- No GGUF string array / bool / u64 metadata written; errors if encountered.
- No quantization metadata (`general.quantization_version` etc.) or multi-file sharding.
- No measured interoperability with llama.cpp (upstream doesn't know `TYPE_TRIT`, this repo's custom type);
  tensor names follow safetensors naming, not mapped to GGML's `blk.N.*` naming.
- `scales`/`bias` are required fields; no compact variants without scale or without bias.
- GGUF round trip does not preserve f32 bias magnitude (36/103 tensors), manifest `vector` / `bias` flags
  (63 `vector=true`, 37 `bias=…` all not written back), or metadata values (only key names recorded).
- CLI reads the whole GGUF file at once; no streaming/mmap reading.