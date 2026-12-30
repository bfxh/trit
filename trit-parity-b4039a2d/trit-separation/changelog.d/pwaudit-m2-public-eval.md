### Added（公开口令频次表上的排序评测）

- 新增 `scripts/pwaudit_public_eval.py`：读公开口令频次表（zxcvbn `data/passwords.txt` 格式）与公开词频表，切训练片/留出片、抽「落在候选空间内」的评测目标，跑 `word/class/rank/score/feature` 比 tries，并按「一边命中另一边必须命中且同一个」比 J7（预算内没跑到的不算不一致，但会数出来）。脚本不联网，只打印两个输入的 sha256。
- 读数（`docs/security/PWAUDIT-READINGS.md` §10.12）：19 404 词 × basic 107 条 = 2 076 228 条候选、400 目标、预算 200 万。`word` 623 331 / `class`=`rank` 18 230 / `score` 18 301（p75 59 012）/ `feature` 1 697 614（中位，p75 176 479）。
- 结论：真实后缀分布下 `rank` 相对 `word` 34×；`score` 中位与 `rank` 持平但 p75 快 3.0×，收益全在数字后缀块内部（`rule:digits` 的 170 个目标 178 326 → 59 215）。`feature` 第二次判负（93×）。词频换成「只用数字块」或「只用变体块」统计无差别，所以不给 `score` 加按块词频。
- 口径限制写进读数：目标按留出片等权抽，不是按频次加权；训评不同段但同源（同一份 zxcvbn 频次表），不是跨语料泛化。
