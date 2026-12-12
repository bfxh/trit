### Fixed（cert_manifest_gate：Windows 上打中文摘要不再崩）

脚本跑完自检后会用中文打一行结论；Windows 运行器的 `python3` 默认 cp1252 控制台编码，
这行字直接抛 `UnicodeEncodeError`，把整条 `fmt + clippy + test (windows-latest)` 判红——
门禁本身全过，红的只是收尾那句好消息。

启动时若 `sys.stdout` 支持 `reconfigure` 就固定成 UTF-8（`errors="replace"` 兜底），
其余判定逻辑与输出内容一字未改。
