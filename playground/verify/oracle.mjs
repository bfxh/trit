// 原生 oracle：在宿主目标上跑与浏览器同一份 trit-wasm 纯 Rust API。
import { spawnSync } from "node:child_process";

export function runNativeOracle(repoRoot, requests, { cargo = process.env.CARGO || "cargo" } = {}) {
  const payload = JSON.stringify({ requests });
  const result = spawnSync(
    cargo,
    ["run", "--quiet", "--locked", "-p", "trit-wasm", "--example", "frontend_oracle"],
    {
      cwd: repoRoot,
      input: payload,
      encoding: "utf8",
      maxBuffer: 64 * 1024 * 1024,
      env: process.env,
    },
  );
  if (result.error) {
    throw new Error(`启动原生 oracle 失败：${result.error.message}`);
  }
  if (result.status !== 0) {
    throw new Error(`原生 oracle 退出码 ${result.status}：\n${(result.stderr || "").slice(-2000)}`);
  }
  let parsed;
  try {
    parsed = JSON.parse(result.stdout.trim());
  } catch (error) {
    throw new Error(`原生 oracle 输出不是 JSON：${error.message}\nstdout=${result.stdout.slice(0, 500)}`);
  }
  if (!Array.isArray(parsed.results) || parsed.results.length !== requests.length) {
    throw new Error(`原生 oracle 结果数量不符：期望 ${requests.length}`);
  }
  return parsed.results;
}