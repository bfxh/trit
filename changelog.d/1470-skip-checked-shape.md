### Added

- `TritFormal.WSP.SkipConn` 新增 `skipChecked`：跳连前先把 `next.length = prev.length` 建成 `Option`，长度不等返回 `none`，良构时就是 `List.zipWith addSign`。配套 `skipChecked_none_iff`（只有长度不等才报错）、`skipChecked_some_iff`（成功 ⇔ 长度对齐且输出等于 `zipWith`）、`skipChecked_length`（成功时长度等于激活长度）。
- `SkipLayer.actChecked` 把同一检查接到层上：关跳连恒为 `some (l.act x)`，开跳连走 `skipChecked`；`actChecked_skip_on_none_iff` / `actChecked_skip_on_some_iff` 分别钉住报错条件与良构返回等于 `SkipLayer.act`。这样 `net/residual.rs::skip` 的 `Error::Shape` 分支也进了模型，不再只靠 Rust `tests/skip.rs`。
