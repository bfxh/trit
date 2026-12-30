### Changed（`fetch_textures.py` 补上自测与变异：链上欠账 1 → 0）

- 最后一条：`docs/reference/DATASETS.md` 的磁盘预检句点了 `scripts/fetch_textures.py`（ambientCG 材质子集下载：带 UA、重试、只留 Color、磁盘 <5 GB 停）。数据准备工具，此前没有自测面。
- 改：把 zip 的 Color 过滤抽成 `color_members(members)`（不区分大小写、目录项不进），新增 `--self-test`（**12 条**）：`folder_entry` 的四种形状（dict / list × 有无 default）与缺失；`one_k_zip` 优先 1K、无 1K 取首个、downloads 为 dict 也展平、空清单或缺字段返回 None；`color_members` 只留 Color 非目录；`list_assets` 缓存够用就不联网（用临时缓存文件，不触网）。
- 变异：新增 `scripts/mutants/scripts__fetch_textures.py.json` **5 条**，5/5 caught —— 缓存切片取成尾巴、dict 形状无 default 时不取首个、首选下载项从 1K 改成 2K、Color 过滤不排目录项、downloads 为 dict 时不展平。
- 台账：`doc_chain_baseline.json` 重播后 **1 → 0**（空台账 `{"docs": {}, "unit": "区块"}`）；义务仍是 **476 条**（72 份在管）。链检查（规矩 → 门 → 变异）从此没有冻结欠账：新规矩再点到没有变异条目的门，当场判红。
