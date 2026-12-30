### Changed（把两处「叙述」从门禁债里摘出来：链上欠账 7 → 5）

- 链检查原本把「文档点了 `scripts/x.py`」一律当成「这道门在给这条规矩背书」。但 `docs/engineering/` 里有两处引用压根不是判定：`CREUSOT.md` 开头那句是**问题陈述**（「Creusot 要不要进 verify.py / CI」），`VERIFICATION.md` 的 M4 条目是**路线描述**（报告入口与 gate 两个都提）。它们让 `scripts/verify.py` 一直挂在欠账列里，而那条欠账其实不存在。
- 改：`CREUSOT.md` 的「要不要进」改「是否进」（原文里 `不要` 撞上规矩词，整段被当成一条硬规矩）；`VERIFICATION.md` 的 M4.1 只留 `scripts/verify_report_gate.py` —— 真正做判决的是它（`required` 非 `pass` 与任何 `fail` 判红），`verify.py` 只是报告入口。
- 数：`doc_chain_baseline.json` **7 → 5**；义务仍是 **476 条**（这两处本来就不是义务，它俩在「有门」那一侧）。
- 剩下 5 条 / 4 份，全是同一类：`DATASETS.md` 的 `fetch_textures.py` 磁盘预检、`PWAUDIT.md` + `PWAUDIT-READINGS.md` 的 `pwaudit_replay.py`、`SECURITY-RE.md` 的 `yara_diff.py` + `yara_scale.py` —— 这些脚本既没有自测面，也不是 CI 点名的门，是**读数/过程工具**。要清掉它们得先把判定从工具里抽出来（或给工具写自测），不是改措辞能解决的，所以这轮只摘掉真不是门的两个。
