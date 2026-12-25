### 新增进制调参基准：基数排序每趟位宽与 trie 分支因子

新建独立基准包 `benchmarks/radix-tune/`（不并入主 workspace）：u32 LSD 基数排序扫
每趟 1–16 bit，固定扇出 trie 扫分支因子 2–256；同机绑定 CPU0 读数落在
`docs/research/RADIX-TUNING.md`（含复算命令、负结果与边界）。结论：排序默认每趟 11 bit
（2048 桶、8 KiB 直方图，16K–4M 为 `sort_unstable` 的 2.11–2.43×，64M 仍有 1.43×；
16 bit 两趟在 64M 反而慢 44%）；trie 默认 k=4（radix=16、64 B 节点）在建树/内存/查询
间最平衡，k=8 在 N≤256K 查询最低但每键 2.3–3.3 KiB、建树慢一个量级，1M 时超 1 GiB 估顶点跳过。
