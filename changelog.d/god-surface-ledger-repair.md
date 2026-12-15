### Fixed（trit-policy：职责面台账被「整篇贴进来」的残块骗过去，2893 条登记其实是死的）

- `scripts/god_object_surface.json` 里 `caps` 被塞进了**另一份完整台账**：`"caps": {`（第 43 行）重新开了一个对象，里面 2893 条，末尾还带着那份文档的 `"limit"` / `"note"` / `"schema"`。`serde_json` 只读外层，`as_u64().unwrap_or(0)` 又把那个对象当 0 —— 门禁照绿，台账其实已经烂了。
- 现在按外壳条目重建台账（键值与原来完全一致，只丢掉残块与那份重复文档）：2926 条扁平计数，文件从 5832 行回到 2933 行；残块里唯一不在外层的键 `crates/trit-immune/src/tls.rs::type::SkipVerify` 是旧路径（该类型已移到 `tls/verify.rs`），随残块一起清掉。
- 判定逻辑搬到 `crates/trit-policy/tests/god_object_surface/manifest.rs`（40 行）：`parse` 里 `let Some(count) = count.as_u64() else { panic!(…) }` —— 值不是数字就不再被静默当成 0，而是带着键名判红。
- 反证：新用例 `nested_object_is_rejected` 拿 `{"caps": {"a.rs::type::A": 0, "caps": {…}}}` 直接喂 `parse`，断言它 panic；旧代码在同样的输入上返回 `a.rs` 一条、把嵌套块默默吃掉。
- 行数：`god_object_surface.rs` 317 → 316（拆出 `manifest` 子模块），新文件登记 40 行。
