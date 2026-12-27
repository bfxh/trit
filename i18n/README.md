# 文档翻译契约

本仓文档以中文为源语言。整个项目必须可翻译：中文源文档可以逐篇镜像到任意目标语言，
且不允许“半翻译”“翻译了但链到旧版”“原文改了译文没跟”混进主干。

## 目录布局

```text
i18n/
  README.md                 本契约
  excluded.json             不参与翻译的文档 glob 与理由（历史记录 / 第三方等）
  baseline.json             存量未翻译文档（欠账清单，只许缩短）
  en/
    manifest.json           English 语言清单：译文清单 + 源/译文 sha256
    README.md               对应根目录 README.md 的英文完整镜像
    docs/...                对应 docs/... 的英文完整镜像
```

新增语言只需要新建 `i18n/<lang>/manifest.json` 与同相对路径的译文文件；门禁按目录自动发现语言，
不需要改 `scripts/docs_translation_gate.py`。`manifest.json` 的 `language` 必须等于目录名，
`forbid_han` 对该目标语言为 `true` 时，正文（代码块与行内代码除外）不得残留成段中文。

## 完整性口径

`python3 scripts/docs_translation_gate.py` 检查以下各项，任一不满足即判红：

- **逐块镜像**：译文与源文的标题层级、段落数、列表项数、代码块（含语言与内容）与表格行列数
  必须逐块一致；少一段、少一行表格、改写代码块都算半翻译。
- **链接与行内代码**：本地链接/图片归一化后必须指向同一仓库路径；外部 URL 必须一致；
  行内代码 token（命令、路径、标识符）必须全部保留。
- **残留语言**：配置了 `forbid_han` 的目标语言，正文不得有成段中文或 TODO/TBD 占位符。
- **源/译文摘要**：`manifest.json` 同时锁定源文与译文的 sha256。源文变更而译文未更新、
  或译文改动未重新封存，都会判红，防止“英文版悄悄过期”。
- **欠账棘轮**：已有译文不允许登记为 `partial` 之类的中间态；尚未翻译的存量文档必须逐一列在
  `i18n/baseline.json`。`scripts/docs_translation_gate.py --seal <lang> [DOC ...]` 在完整性通过后
  写入新摘要并只从 baseline 里删条目，永远不会向 baseline 增加条目；新增文档若既不翻译
  也不在 baseline，直接判红（新文档从第一天就必须能翻译）。
  `excluded.json` 只允许放有明确理由的历史记录、第三方文档等；陈旧 glob 也会判红。

## 翻译流程

1. 新建或更新源文档后，在 `i18n/<lang>/<同一相对路径>` 写出完整译文；源文结构怎么分块，
   译文就保持同样的块结构（链接若指向仓库里的中文源文档，用相对路径回到仓库根再进 `docs/`）。
2. 运行 `python3 scripts/docs_translation_gate.py --seal <lang> <源文档相对路径>`；若结构/残留检查
   不通过，命令不会改任何文件。
3. 运行 `python3 scripts/docs_translation_gate.py` 确认全仓为绿。CI 的文档门禁同时运行
   `--self-test` 与本脚本。

## 边界

- 本门禁保证“结构完整 + 摘要新鲜 + 明确的残留语言检查”，不替代人工语义校对：它不判断译文的
  技术含义是否翻错，只保证没有漏块、改代码、漏链、没翻完和源文漂移。
- `i18n/` 下的译文是派生产物：改译文必须通过 `--seal` 同步摘要；不要手改 `manifest.json` 的 sha256。
- 历史评审快照（`docs/review/**`）、逐 PR changelog 片段（`changelog.d/**`）、`CHANGELOG.md`
  与 `third_party/**` 在 `excluded.json` 中排除，其余文档全部在语料内。