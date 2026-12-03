# 活动声明（多智能体重叠提醒）

机器读写：`scripts/agent_claims.py`。人可读，收工请 release。


| id | who | repo | paths | claimed_at | ttl_min | note | renewed |
| --- | --- | --- | --- | --- | --- | --- |
| c3 | qoder:f3f2b9f3 | bfxh/trit | scripts/self_update.py,scripts/mutants/scripts__self_update.py.json,docs/engineering/AUTO-UPDATE.md | 1796300251 | 90 | A452/A453: self_update 加 --refresh-ledgers 与 --deps-report | 0 |
| c1 | qoder:f3f2b9f3 | bfxh/trit | scripts/gitflow.py,scripts/merge_gate.py,scripts/mutants/scripts__gitflow.py.json,docs/engineering/CI-CD.md,docs/ERRORS.md,.agent/checks/registry.json,CHANGELOG.md | 1796301957 | 240 | A455: gitflow merge 认「幽灵 check」(job 已结论但 check run 停 in_progress) 并只重跑那个 job | 0 |
