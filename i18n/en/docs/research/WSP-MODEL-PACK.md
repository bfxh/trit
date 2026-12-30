# Whole-model batch container WSPM

Status: **implemented** (`crates/trit-wspace/src/wspm/mod.rs` + CLI `pack-model` / `unpack-model`).
Packs a WSP1 model directory (`manifest.json` + `NNNN-<name>.wsp`, consistent with the
`import-safetensors-dir` / `import-gguf` directory convention) into a single binary file,
and `unpack` restores it byte-for-byte. Previously whole-model compression only had single-artifact `pack-artifact`, and 103 tensors had to be looped manually.

## 1. Container layout (little-endian)

```text
magic "WSPM" | version u8=1 | flags u8=0 | count u32
每 entry：name_len u16 | name | method u8 | vector u8 | bias_ref u32
          | rows u64 | cols u64 | offset u64 | len u64
blob 区：各 entry 的压缩工件
末尾：checksum u64（前面全部字节的 FNV-1a）
```

- `method`: 0=WSP2, 1=WSP3, 2=WSP4. `--format auto` (default) picks the smallest of WSP2/WSP3/WSP4 per tensor
  (ties go to WSP2); `--format wsp2|wsp3|wsp4` forces a uniform format.
- `bias_ref` / `vector`: carry the manifest's `bias` / `vector` field semantics verbatim (references resolved to
  entry indices); the manifest rebuilt by `unpack` matches the original directory entries.
- blobs are complete WSP2/3/4 artifacts; decoding goes through `decode_auto` (magic, version, internal checksum all checked),
  with an outer whole-file FNV as well.
- **`biasf` (f32 bias magnitude) is preserved**: the blob is WSP2, and WSP2 v2 stores `biasf`; thus WSPM
  round-trips are text-level lossless. This differs from the GGUF container (`TYPE_TRIT` stores only ternary bias, see
  `docs/research/GGUF-TRIT.md` §4: only 67 of 103 tensors are byte-for-byte identical).

## 2. CLI

```bash
trit-wspace pack-model <dir> --out <file.wspm> [--format auto|wsp2|wsp3|wsp4]
trit-wspace unpack-model <file.wspm> --out <dir>
```

`pack-model` reads `<dir>/manifest.json`, loads each `.wsp` (must be single-layer WSP1), encodes and
writes via `atomic_write` (temp file + rename); outputs a JSON report with container bytes, source WSP1 bytes,
tensor count, and format distribution. `unpack-model` writes `NNNN-<name>.wsp` and a rebuilt
`manifest.json` (`source` points to the container, `skipped` is an empty array). The write path goes through `cli::run`'s
`--out` write lock to prevent concurrent overwrites.

## 3. Real readings (all-MiniLM-L6-v2, 103 tensors)

| Item | Value |
|---|---:|
| WSP1 directory (`source_bytes`) | 46,608,788 B |
| Sum of single-file WSP2 | 5,985,699 B |
| Sum of single-file WSP3 | 6,025,083 B |
| Sum of single-file WSP4 | 4,953,834 B |
| **WSPM container (auto)** | **4,959,752 B** (10.6% of WSP1, 82.9% of WSP2 sum) |
| `.wsp` byte-identical after round trip | **103 / 103** |
| Manifest tensor entries identical | 103 / 103 (including `vector` / `bias`) |
| pack / unpack time | ~1.06 s / ~0.72 s (3 rounds within 20 runs) |
| Format distribution (auto) | wsp2=50, wsp3=14, wsp4=39 |

The container is only 5,918 B (0.12%) larger than "store single-file WSP4 one by one", in exchange for: a single file,
per-tensor format adaptivity, lossless round trip of manifest semantics (vector/bias) and `biasf`, and a whole-file checksum.
Note that single-file WSP3 sums to more than WSP2 (RLE gives no benefit on real weights, see `docs/results/WSP3-RESULTS.md`),
so auto selection excludes it for most tensors.

## 4. Boundaries (unproven section)

- `skipped` (import report) and the original `source` do not enter the container; the rebuilt manifest's `source` points to
  the container itself. WSPM archives the **weight space**, not the import report.
- Blobs are read fully into memory, no streaming/mmap; the container has no per-tensor random access (orthogonal to `read-block`'s
  WSP2 index, not chained).
- `count` max u32, tensor name max u16 bytes; name uniqueness is checked on both pack/unpack.
- GGUF interoperability unproven (same as `docs/research/GGUF-TRIT.md`); MCP tools not wired.
- Locks are advisory, same scope as `docs/research/WSP-WRITE-LOCK.md`.