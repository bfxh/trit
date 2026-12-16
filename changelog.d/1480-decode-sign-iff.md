### Fixed（lean：`decode` 补上符号位，`decode_pos_iff` 闭合 `setScale` 门）

- `WSPGaugeScaleCheck`：`decode` 此前漏掉 f32 符号位，负有限位模式会被解成正数；现拆出 `magnitude`（绝对值）再按 `F32Bits.negative` 取正负，并新增 `magnitude_nonneg` / `magnitude_pos_of_checkScale` / `decode_pos_iff`（`0 < decode b ↔ checkScale b = true`）。
- `safeChecked_scaleGate` 现在对固定位模式不需要任何额外假设：`SafeChecked (.setScale k row (decode b)) n x → ScaleGate n k row b`；与 `scaleGate_safeChecked` 合成 `scaleGate_iff_safeChecked`。值层反向改为 `safeChecked_scaleGate_value`（只需 `∃ b, v = decode b`，不再另带 `checkScale`）。
- 具体值锚点补 `decode_negZero` / `decode_negNan` / `decode_negOne` / `decode_negHalf`（`-1.0f32 → -1`、`-0.5f32 → -1/2`）。
