### 发布体积基线按 v0.12.0-rc.2 实测刷新

预发布 tag `v0.12.0-rc.2` 的 release run `50004905247` 在三平台均触发二进制体积门：Linux `4,348,888 B`（+4,432 B / +0.1%）、Windows `4,983,296 B`（+5,632 B / +0.1%）、macOS `3,541,008 B`（+176 B）。这些增长来自基线记录（2026-12-16）之后的近期改动；按 `scripts/release_size.py record` 协议用该次 run 的 `release-size-*.json` 真实读数刷新 `scripts/release_size_baseline.json` 三平台基线，并在 PR 说明原因。体积门阈值、4 KiB 归档抖动容差与告警规则不变。
