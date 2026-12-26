# 跨语言端口契约

`other-languages/<lang>/` 放一个语言实现（Lean 形式语义在 `interop/lean/`）。目录里必须有
`README.md` 与 `port.json`；`port.json` 是覆盖状态的唯一正本，README 表格由它生成。

新增语言只加目录 + `port.json` + conformance job，不改门脚本。门在默认 CI 的 `docs-gates`
里跑，`conformance.yml` 跑对应语言的真实测试。

## port.json

```json
{
  "schema": 1,
  "language": "Go",
  "path": "other-languages/go",
  "kind": "port",
  "role": "K3/KGate/pack5 参考实现",
  "scope": "K3 语义、KGate、pack5",
  "ci_job": "go",
  "conformance": "cd other-languages/go && go test ./...",
  "surfaces": {
    "k3": {"status": "complete", "covered": 21},
    "pack5": {"status": "complete", "covered": 657},
    "belnap4": {"status": "out_of_scope", "covered": 0, "reason": "不实现"}
  }
}
```

上面是节选，实际 `surfaces` 必须列全所有 vector 文件。

- `surfaces` 的键必须与 `interop/vectors/*.json` 的文件名完全一致；新增 vector 文件后
  所有语言 manifest 会立即判红，直到每种语言明确登记覆盖或 `out_of_scope`。
- `complete`：`covered == 该文件向量总数`，不许有 `skipped`。
- `partial`：必须逐条列出 `skipped` 的 vector id，且 `covered == total - len(skipped)`；
  `gap` 写清缺口性质。只写“部分完成”不算数。
- `out_of_scope`：`covered == 0`，必须写 `reason`。
- `kind` 只有 `port` 与 `kernel-bench`。`kernel-bench` 是单点内核基准，不是互操作端口，
  所有 `surfaces` 必须是 `out_of_scope`。
- `ci_job` 必须能在 `.github/workflows/conformance.yml` 里找到同名 job；该 job 负责跑
  `conformance` 里的命令。

## 门

```sh
python3 scripts/other_languages_gate.py            # 检查
python3 scripts/other_languages_gate.py --write    # 由 port.json 重写两张 README 表
python3 scripts/other_languages_gate.py --self-test
```

判红项：目录缺 `port.json` / 缺 README；`surfaces` 与 golden vector 文件不一致；覆盖数与
向量数或 `skipped` 对不上；`skipped` 含不存在的 id；`ci_job` 不存在；README 生成表过期。

## 接一个新语言

1. 建 `other-languages/<lang>/README.md`：范围、非目标、运行方式、与 spec 的对应关系。
2. 写 `port.json`：每个 vector 文件都表态；没做的写 `out_of_scope`，做一半写 `partial`
   并逐条列 `skipped`。只想验证局部内核就写 `kind: "kernel-bench"`。
3. 在 `.github/workflows/conformance.yml` 加 job（名字填进 `ci_job`），跑真实向量或
   输出 JSONL 交给 `interop/runner --bridge`。
4. `python3 scripts/other_languages_gate.py --write` 后重跑检查与自测。