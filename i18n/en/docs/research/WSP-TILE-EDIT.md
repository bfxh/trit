# WSP1 tile editing: transactional editing and audit of arbitrary rectangular blocks

Status: **implemented**. Two new atomic edits `set_tile` / `fill_tile`, going through the existing `Patch` transaction,
`Journal` bit-for-bit rollback and `AuditLog` hash chain; CLI `patch` accepts JSON directly.

## 1. Edit semantics

- `SetTile { layer, row_start, rows, col_start, cols, values }`: set a `rows×cols` rectangular block
  in row-major order to `values`.
- `FillTile { layer, row_start, rows, col_start, cols, to }`: fill with the same trit.
- Only trits change, bias/scale/f32 bias untouched; out of bounds, zero rows/cols, `values` length mismatch all reject as a whole,
  network stays unchanged (`Patch::apply` validates as a whole before applying).

## 2. JSON

```json
{"version":1,"edits":[
  {"op":"fill_tile","layer":0,"row_start":0,"rows":4,"col_start":0,"cols":4,"to":"+"},
  {"op":"set_tile","layer":0,"row_start":8,"rows":2,"col_start":8,"cols":2,
   "values":"+-0+"}
]}
```

`values` can be a string (one trit per char) or an array.

## 3. Transaction, rollback, audit

```rust
let patch = Patch::new(vec![Edit::FillTile { /* ... */ }]);
let journal = patch.apply(&mut net)?;   // 失败不改
journal.undo(&mut net);                  // 逐位恢复
let mut log = AuditLog::new();
log.record("tile", &before, &after, patch.clone(), true, false)?;
let (report, replayed) = log.replay_net(&before)?;
```

`Undo::Tile` saves the whole block's old values (not recomputed); after rollback `Net` is bit-for-bit equal. Audit entry's `cost`
gains `tile_ops`, `touched` counts `rows*cols`.

## 4. CLI

```bash
trit-wspace patch model.wsp --patch tile.json --log audit.jsonl --out edited.wsp
trit-wspace replay audit.jsonl --artifact model.wsp --out replayed.wsp
```

`patch` reports `report.cost.{tile_ops,touched}`; `replay` reports `applied/final_checksum`.

## 5. Real readings (all-MiniLM-L6-v2 layer 0 query, 384×384)

- 4×4 `fill_tile`: `tile_ops=1`, `touched=16`, `trits=0`.
- Artifact checksum `7f30c57cda546db8` → `80d1b189cb7cf44b`.
- Audit log 1 entry 383 bytes; `replay` 1 entry applied, `final_checksum=80d1...`,
  output **byte-for-byte identical** to `edited.wsp`.
- WSP1 file size unchanged (305,989 bytes, equal-length text replacement).

## 6. Boundaries (unproven)

- Only rectangular blocks; no non-rectangular mask / sparse tiles.
- Only trits change; no tile-level bias/scale editing.
- No cross-layer copy/swap tile; `transplant` is still cell-level.
- `Patch::diff` still outputs point-wise `set_trit`, no tile-level diff compression.
- `analyze` / `propose`'s candidate space is still single-point edits, doesn't generate tiles.
- `patch --log` is append mode; applying the same patch repeatedly to the same artifact creates duplicate audit entries,
  and replaying the second fails due to `before` mismatch (expected audit behavior, not a bug).