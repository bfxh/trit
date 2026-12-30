### Added（CHANGELOG 片段化：changelog.d/<slug>.md + docs_hygiene --fold）

- 并行 PR 不必再抢 `CHANGELOG.md` 顶部那一行（A462/A463 只能一笔一笔来的根因）：每个 PR 只写自己的 `changelog.d/<slug>.md`，一个片段 = 一个 `###` 小节。
- `scripts/docs_hygiene.py` 新增片段校验（文件名 `[a-z0-9][a-z0-9._-]*.md`、首行 `### `、不许含第二本账、换行结尾、≤ 8 KiB），片段同时进盘符路径扫描面。
- `--fold`：按文件名顺序把片段插到 `## [Unreleased]` 之后并删除片段，历史一字不动；片段为空时是 no-op。
