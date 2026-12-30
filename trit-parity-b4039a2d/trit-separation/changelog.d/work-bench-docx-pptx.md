### work-bench 接入原生 DOCX / PPTX 产物与检查

`tools/work_ooxml.py` 用标准库 `zipfile` + `ElementTree` 生成最小 DOCX/PPTX OOXML 包，并新增 `docx_headings`、`docx_text_contains`、`docx_min_chars`、`pptx_slide_count`、`pptx_slide_bullets_min`、`pptx_text_contains` 六类确定性检查。`doc-release-notes` 改为产出 `release-notes.docx`，`slides-outline` 改为产出 7 页 `deck.pptx`；任务数、检查数与产物路径保持 20/81/22，`work-bench self-test` 仍为 182/182、reference 81/81、negative 20/20。检查只覆盖 OOXML 结构与文本，不声称像素级版式保真。
