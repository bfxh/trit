### Added

- `WSPGaugeScaleCheck.decode`：把 f32 位模式解成 IEEE-754 binary32 的精确有理数值（subnormal `m·2^-149`、normal `(2^23+m)·2^(e-150)`；非有限位模式置 0 作为值域外补全），配套 `expNat` / `mantNat`。
- `decode_pos`：`checkScale b = true → 0 < decode b`。`WSPF32Bits` 新增 `mantField_ne_zero_of_zero` 提供 subnormal 非零的位层面事实；`scaleGate_safeChecked` 与 `safeChecked_scaleGate` 改用 `decode`，去掉原先外挂的 `toRat` 正性假设。
- `decode_one` / `decode_half` / `decode_minSubnormal` / `decode_maxFinite` / `decode_posZero` / `decode_nan`：与 `gate_*` 同一张位模式表的具体解码值锚点。
