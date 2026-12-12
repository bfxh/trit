#!/usr/bin/env python3
"""MCP 真实进程冒烟：启一个真的 `trit-wspace mcp` 子进程，按客户端的方式说话。

为什么不用 Rust 合同测试替代：
  `tests/mcp_contract.rs` 直接调 `Mcp::dispatch`，测的是**服务对象**；
  客户端踩到的坑在**进程边界**：stdout 混进日志、没有换行、`initialize` 后
  忘了 `notifications/initialized`、并发响应的 `id` 配对错。这些只有真起进程
  才能看见。

覆盖：
  1. initialize（协议版本 / serverInfo / instructions）
  2. notifications/initialized 不回包
  3. tools/list 恰好 22 个工具，每个都有 annotations 与 additionalProperties=false
  4. wsp_read → artifact_ref / state
  5. wsp_verify strict 缺 oracle → missing_oracle
  6. wsp_patch 旧 state → state_mismatch
  7. wsp_patch 正确 state → 成功且 state 变化
  8. wsp_stats → 请求计数
  9. `--concurrency 4` 下 8 条并发请求按 id 全回
  10. 全程 stdout 每一行都是 JSON-RPC，没有日志污染

用法：
  python scripts/mcp_smoke.py                     # 自动找 target/{release,debug}/trit-wspace
  python scripts/mcp_smoke.py --bin target/release/trit-wspace.exe
  python scripts/mcp_smoke.py --timeout 60
"""

from __future__ import annotations

import argparse
import json
import pathlib
import queue
import subprocess
import sys
import threading

ROOT = pathlib.Path(__file__).resolve().parents[1]
TOOL_COUNT = 22

# 2-2-1 小网络；权重值本身不重要，只要能解析、能打补丁、state 会变。
ARTIFACT_BODY = """\
wsp1
arch 2 2 1
layer 0
scale 1 1
bias - +
row - -
row - -
layer 1
scale 1
bias -
row - +
end
"""

PATCH = {
    "version": 1,
    "edits": [{"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "0"}],
}


def fnv1a64(data: bytes) -> int:
    value = 0xCBF29CE484222325
    for byte in data:
        value ^= byte
        value = (value * 0x100000001B3) & 0xFFFFFFFFFFFFFFFF
    return value


def artifact() -> str:
    return f"{ARTIFACT_BODY}checksum {fnv1a64(ARTIFACT_BODY.encode()):016x}\n"


class Client:
    """最小 MCP stdio 客户端：一行一包，按 id 配对。"""

    def __init__(self, argv: list[str], timeout: float) -> None:
        self.proc = subprocess.Popen(
            argv,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            bufsize=1,
        )
        self.timeout = timeout
        self.lines: queue.Queue[str] = queue.Queue()
        self.stderr: list[str] = []
        threading.Thread(target=self._pump_stdout, daemon=True).start()
        threading.Thread(target=self._pump_stderr, daemon=True).start()
        self.next_id = 1

    def _pump_stdout(self) -> None:
        assert self.proc.stdout is not None
        for line in self.proc.stdout:
            self.lines.put(line.rstrip("\r\n"))
        self.lines.put("")

    def _pump_stderr(self) -> None:
        assert self.proc.stderr is not None
        for line in self.proc.stderr:
            self.stderr.append(line.rstrip("\r\n"))

    def send(self, payload: dict) -> None:
        assert self.proc.stdin is not None
        self.proc.stdin.write(json.dumps(payload, ensure_ascii=False) + "\n")
        self.proc.stdin.flush()

    def read_line(self) -> str:
        try:
            line = self.lines.get(timeout=self.timeout)
        except queue.Empty as error:
            raise AssertionError(
                f"等待响应超时（{self.timeout}s）；stderr={self.stderr[-5:]}"
            ) from error
        if line == "":
            raise AssertionError(f"服务在响应前退出；stderr={self.stderr[-5:]}")
        return line

    def response(self, request_id: int) -> dict:
        while True:
            line = self.read_line()
            try:
                message = json.loads(line)
            except json.JSONDecodeError as error:
                raise AssertionError(f"stdout 不是 JSON-RPC：{line[:160]!r}") from error
            assert message.get("jsonrpc") == "2.0", f"缺 jsonrpc：{message}"
            if message.get("id") == request_id:
                return message
            # 并发服务会先回别的 id：本客户端只用同步阶段，这里算异常。
            raise AssertionError(f"响应 id 不匹配：想要 {request_id}，收到 {message.get('id')}")

    def call(self, method: str, params: dict | None = None) -> dict:
        request_id = self.next_id
        self.next_id += 1
        payload = {"jsonrpc": "2.0", "id": request_id, "method": method}
        if params is not None:
            payload["params"] = params
        self.send(payload)
        return self.response(request_id)

    def tool(self, name: str, arguments: dict) -> dict:
        return self.call("tools/call", {"name": name, "arguments": arguments})["result"]

    def close(self) -> None:
        if self.proc.stdin is not None:
            self.proc.stdin.close()
        try:
            self.proc.wait(timeout=self.timeout)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            raise AssertionError("服务在 stdin 关闭后没有退出")


def payload(result: dict) -> dict:
    text = result["content"][0]["text"]
    return json.loads(text)


def error_code(result: dict) -> str:
    return payload(result).get("error", {}).get("code", "")


def resolve_bin(explicit: str | None) -> str:
    if explicit:
        path = pathlib.Path(explicit)
        if not path.exists():
            raise SystemExit(f"--bin 不存在：{path}")
        return str(path)
    for candidate in ("target/release", "target/debug"):
        for name in ("trit-wspace.exe", "trit-wspace"):
            path = ROOT / candidate / name
            if path.exists():
                return str(path)
    raise SystemExit("找不到 trit-wspace；先 cargo build -p trit-wspace 或传 --bin")


def check_initialize(client: Client) -> str:
    init = client.call("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}})
    result = init["result"]
    assert result["protocolVersion"], "initialize 必须回协议版本"
    assert result["serverInfo"]["name"] == "trit-wspace", result["serverInfo"]
    instructions = result.get("instructions", "")
    assert "artifact_ref" in instructions, "instructions 没教 artifact_ref"
    assert "expect_state" in instructions, "instructions 没教 expect_state"
    # 通知不回包：写进去之后下一条响应必须还是下一次调用的 id。
    client.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
    return result["protocolVersion"]


def check_tools(client: Client) -> None:
    listed = client.call("tools/list")["result"]
    tools = listed["tools"]
    assert len(tools) == TOOL_COUNT, f"工具数 {len(tools)} != {TOOL_COUNT}"
    assert listed["_meta"]["count"] == TOOL_COUNT
    names = {tool["name"] for tool in tools}
    for required in ("wsp_read", "wsp_verify", "wsp_patch", "wsp_stats"):
        assert required in names, f"缺工具 {required}"
    for tool in tools:
        assert tool["inputSchema"]["additionalProperties"] is False, tool["name"]
        assert isinstance(tool["annotations"]["openWorldHint"], bool), tool["name"]


def check_read_and_patch(client: Client) -> None:
    read = payload(client.tool("wsp_read", {"artifact": artifact()}))
    reference = read["artifact_ref"]
    state = read["summary"]["state"]
    assert reference.startswith("w:"), reference
    assert len(state) == 16, state

    strict = client.tool(
        "wsp_patch", {"artifact": artifact(), "patch": PATCH, "verify": "strict"}
    )
    assert strict["isError"] is True, "strict 缺 oracle 必须报错"
    assert error_code(strict) == "missing_oracle", error_code(strict)

    stale = client.tool(
        "wsp_patch",
        {"artifact": reference, "patch": PATCH, "expect_state": "0" * 16},
    )
    assert stale["isError"] is True, "旧 state 必须被拦"
    assert error_code(stale) == "state_mismatch", error_code(stale)

    patched = payload(
        client.tool(
            "wsp_patch",
            {"artifact": reference, "patch": PATCH, "expect_state": state},
        )
    )
    assert patched["verification"]["ok"] is True, patched["verification"]
    assert patched["verification"]["level"] == "structural"
    assert patched["summary"]["state"] != state, "写完 state 没变"

    stats = payload(client.tool("wsp_stats", {}))
    assert stats["metrics"]["requests"] >= 6, stats["metrics"]["requests"]
    assert stats["tools"] == TOOL_COUNT, stats["tools"]
    assert stats["server"] == "trit-wspace"


def check_concurrency(binary: str, timeout: float) -> None:
    client = Client([binary, "mcp", "--concurrency", "4"], timeout)
    try:
        client.call("initialize", {"protocolVersion": "2025-06-18"})
        client.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        ids = list(range(100, 108))
        for request_id in ids:
            client.send(
                {"jsonrpc": "2.0", "id": request_id, "method": "tools/list", "params": {}}
            )
        seen: dict[int, dict] = {}
        while len(seen) < len(ids):
            line = client.read_line()
            try:
                message = json.loads(line)
            except json.JSONDecodeError as error:
                raise AssertionError(f"并发 stdout 不是 JSON：{line[:160]!r}") from error
            assert message.get("jsonrpc") == "2.0"
            request_id = message.get("id")
            assert request_id not in seen, f"id {request_id} 回了两遍"
            seen[request_id] = message
        assert set(seen) == set(ids), f"缺响应：{set(ids) - set(seen)}"
        for message in seen.values():
            assert len(message["result"]["tools"]) == TOOL_COUNT
    finally:
        client.close()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin", help="trit-wspace 可执行文件；缺省自动找 target/")
    parser.add_argument("--timeout", type=float, default=30.0, help="单条响应超时（秒）")
    args = parser.parse_args()

    binary = resolve_bin(args.bin)
    print(f"binary: {binary}")

    client = Client([binary, "mcp"], args.timeout)
    try:
        print(f"initialize: {check_initialize(client)}")
        check_tools(client)
        print(f"tools/list: {TOOL_COUNT} 个工具，annotations 齐全")
        check_read_and_patch(client)
        print("read / strict / expect_state / patch / stats: 通过")
    finally:
        client.close()

    check_concurrency(binary, args.timeout)
    print("concurrency 4 × 8 请求: id 全部配对")
    print("mcp smoke: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
