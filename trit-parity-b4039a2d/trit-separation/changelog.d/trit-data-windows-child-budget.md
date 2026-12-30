### trit-data 命令重写器的 Windows 子进程预算

CI 在 windows-latest 上 4765 条测试并发跑时，PowerShell 启动稳定占掉 17–21s，`run_command`
的 20s 预算会把正常退出误判成超时。能把语义换掉的直接用 `cmd /C`
（`echo boom 1>&2 & exit 3`、`exit 0`），剩下必须写非 UTF-8 字节的仍用 PowerShell；
功能用例预算统一抬到 60s。超时行为本身仍由 `sleep 5s` + 300ms 的用例钉住，没有放宽。
