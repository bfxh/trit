// 零 npm 依赖的浏览器启动与 CDP 会话。
// 只依赖 Node >= 22 自带的 fetch / WebSocket 与 child_process。
import { spawn, spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const WINDOWS_BROWSERS = [
  "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
  "C:/Program Files/Microsoft/Edge/Application/msedge.exe",
  "C:/Program Files/Google/Chrome/Application/chrome.exe",
  "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
];
const POSIX_BROWSERS = [
  "/usr/bin/google-chrome",
  "/usr/bin/google-chrome-stable",
  "/opt/google/chrome/chrome",
  "/usr/bin/chromium",
  "/usr/bin/chromium-browser",
  "/snap/bin/chromium",
  "/usr/bin/microsoft-edge",
  "/usr/bin/microsoft-edge-stable",
  "/opt/microsoft/msedge/msedge",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
];

function browserFamily(candidate) {
  const lower = candidate.toLowerCase();
  if (lower.includes("msedge") || lower.includes("microsoft-edge") || lower.includes("microsoft edge.app")) {
    return "edge";
  }
  if (lower.includes("google-chrome") || lower.includes("google chrome.app") || lower.includes("/opt/google/chrome/")) {
    return "chrome";
  }
  if (lower.includes("chromium")) return "chromium";
  return null;
}

export function discoverBrowsers(explicit = process.env.TRIT_BROWSER) {
  const requested = Array.isArray(explicit) ? explicit : explicit ? [explicit] : [];
  const auto = requested.length === 0;
  const candidates = requested.length > 0
    ? requested
    : process.platform === "win32"
      ? [...WINDOWS_BROWSERS, ...POSIX_BROWSERS]
      : [...POSIX_BROWSERS, ...WINDOWS_BROWSERS];
  const found = [];
  const seen = new Set();
  for (const candidate of candidates) {
    if (!candidate || !fs.existsSync(candidate)) continue;
    let key = path.resolve(candidate);
    try {
      key = fs.realpathSync(key);
    } catch {
      // 保留 path.resolve 结果做去重键。
    }
    if (process.platform === "win32") key = key.toLowerCase();
    // 自动发现时同一家族的包装脚本与真实二进制（如 /usr/bin/google-chrome 与
    // /opt/google/chrome/chrome）只保留第一个候选，避免矩阵重复跑同一浏览器。
    const family = auto ? browserFamily(candidate) : null;
    if (family) key = `family:${family}`;
    if (seen.has(key)) continue;
    seen.add(key);
    found.push(candidate);
  }
  if (found.length > 0) {
    if (!auto) return found;
    // 自动矩阵优先 Edge/Chrome；某些 CI 镜像的 chromium 是 snap 壳/残缺包，
    // 只有找不到 Edge/Chrome 时才退回 chromium。
    const preferred = found.filter((candidate) => browserFamily(candidate) !== "chromium");
    return preferred.length > 0 ? preferred : found;
  }
  const searched = candidates.join("\n  ");
  throw new Error(`找不到 Edge/Chrome。设置 TRIT_BROWSER 指向浏览器可执行文件。\n已尝试：\n  ${searched}`);
}

export function discoverBrowser(explicit = process.env.TRIT_BROWSER) {
  return discoverBrowsers(explicit)[0];
}

function delay(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function waitForFile(file, timeoutMs, child, stderrRef) {
  const deadline = Date.now() + timeoutMs;
  for (;;) {
    if (fs.existsSync(file)) {
      const text = fs.readFileSync(file, "utf8").trim();
      if (text) return text;
    }
    if (child.exitCode !== null) {
      throw new Error(`浏览器提前退出（code=${child.exitCode}）：${stderrRef.text.slice(-1200)}`);
    }
    if (Date.now() > deadline) {
      throw new Error(`等待浏览器调试端口超时：${file}\n${stderrRef.text.slice(-1200)}`);
    }
    await delay(25);
  }
}

async function fetchJson(url, timeoutMs = 5000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(url, { signal: controller.signal });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    return await response.json();
  } finally {
    clearTimeout(timer);
  }
}

async function waitForPageTarget(port, timeoutMs, child, stderrRef) {
  const deadline = Date.now() + timeoutMs;
  let lastError = "";
  for (;;) {
    try {
      const targets = await fetchJson(`http://127.0.0.1:${port}/json/list`);
      const page = targets.find((target) => target.type === "page" && target.webSocketDebuggerUrl);
      if (page) return page;
    } catch (error) {
      lastError = String(error);
    }
    if (child.exitCode !== null) {
      throw new Error(`浏览器提前退出（code=${child.exitCode}）：${stderrRef.text.slice(-1200)}`);
    }
    if (Date.now() > deadline) {
      throw new Error(`找不到页面调试目标（${lastError}）\n${stderrRef.text.slice(-1200)}`);
    }
    await delay(25);
  }
}

export class CdpConnection {
  constructor(ws, label = "page") {
    this.ws = ws;
    this.label = label;
    this.nextId = 1;
    this.pending = new Map();
    this.eventHandlers = new Map();
    ws.addEventListener("message", (event) => {
      void this.#onMessage(event.data);
    });
    ws.addEventListener("close", () => {
      for (const { reject, timer, method } of this.pending.values()) {
        clearTimeout(timer);
        reject(new Error(`CDP 连接已关闭（${method}）`));
      }
      this.pending.clear();
    });
  }

  async #onMessage(data) {
    const text = typeof data === "string"
      ? data
      : typeof data?.text === "function"
        ? await data.text()
        : Buffer.from(data).toString("utf8");
    const message = JSON.parse(text);
    if (message.id !== undefined) {
      const entry = this.pending.get(message.id);
      if (!entry) return;
      this.pending.delete(message.id);
      clearTimeout(entry.timer);
      if (message.error) {
        entry.reject(new Error(`${entry.method} 失败：${message.error.message || JSON.stringify(message.error)}`));
      } else {
        entry.resolve(message.result ?? {});
      }
      return;
    }
    if (message.method) {
      for (const handler of this.eventHandlers.get(message.method) || []) {
        handler(message.params || {});
      }
    }
  }

  on(method, handler) {
    const list = this.eventHandlers.get(method) || [];
    list.push(handler);
    this.eventHandlers.set(method, list);
  }

  send(method, params = {}, timeoutMs = 20000) {
    return new Promise((resolve, reject) => {
      const id = this.nextId++;
      const timer = setTimeout(() => {
        this.pending.delete(id);
        reject(new Error(`${method} 超时（${timeoutMs}ms）`));
      }, timeoutMs);
      this.pending.set(id, { resolve, reject, timer, method });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }

  close() {
    try {
      this.ws.close();
    } catch {
      // 浏览器可能已经退出。
    }
  }
}

export class BrowserRuntime {
  constructor({ executable, child, profileDir, port, stderrRef }) {
    this.executable = executable;
    this.child = child;
    this.profileDir = profileDir;
    this.port = port;
    this.stderrRef = stderrRef;
  }

  async openPage(timeoutMs = 15000) {
    const target = await waitForPageTarget(this.port, timeoutMs, this.child, this.stderrRef);
    const ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error("连接页面 CDP WebSocket 超时")), timeoutMs);
      ws.addEventListener("open", () => {
        clearTimeout(timer);
        resolve();
      }, { once: true });
      ws.addEventListener("error", () => {
        clearTimeout(timer);
        reject(new Error("连接页面 CDP WebSocket 失败"));
      }, { once: true });
    });
    return new CdpConnection(ws, "page");
  }

  stop() {
    try {
      if (this.child.exitCode === null) {
        if (process.platform === "win32") {
          spawnSync("taskkill", ["/pid", String(this.child.pid), "/T", "/F"], { stdio: "ignore" });
        } else {
          this.child.kill("SIGKILL");
        }
      }
    } catch {
      // 收尾失败不盖住主流程的报错。
    }
    try {
      fs.rmSync(this.profileDir, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
    } catch {
      // Windows 上浏览器退出瞬间可能还占着 profile 文件。
    }
  }
}

export async function launchBrowser({ executable, timeoutMs = 15000, tempBase } = {}) {
  const exe = discoverBrowser(executable);
  const base = tempBase || process.env.TRIT_VERIFY_TMP || os.tmpdir();
  fs.mkdirSync(base, { recursive: true });
  const profileDir = fs.mkdtempSync(path.join(base, "browser-"));
  const args = [
    "--headless=new",
    "--remote-debugging-port=0",
    `--user-data-dir=${profileDir}`,
    "--remote-allow-origins=*",
    "--no-first-run",
    "--no-default-browser-check",
    "--disable-background-networking",
    "--disable-component-update",
    "--disable-sync",
    "--disable-extensions",
    "--disable-gpu",
    "--disable-dev-shm-usage",
    "--hide-scrollbars",
    "--mute-audio",
    "--window-size=1280,900",
    "--disable-features=Translate,MediaRouter,OptimizationHints,msEdgeIdentityFeature,msEdgeSync",
    "about:blank",
  ];
  // Linux CI 的 Edge/chromium 常因镜像里 SUID sandbox helper 权限不对而拒绝启动；
  // 验证器用临时 profile 跑 headless 页面，Linux 上统一关 sandbox 保证浏览器矩阵可用。
  if (process.platform === "linux" || process.getuid?.() === 0
    || process.env.TRIT_BROWSER_NO_SANDBOX === "1") {
    args.unshift("--no-sandbox");
  }
  const stderrRef = { text: "" };
  const child = spawn(exe, args, {
    stdio: ["ignore", "ignore", "pipe"],
    windowsHide: true,
  });
  child.stderr.on("data", (chunk) => {
    stderrRef.text = (stderrRef.text + chunk.toString()).slice(-4000);
  });
  const activePortFile = path.join(profileDir, "DevToolsActivePort");
  try {
    const raw = await waitForFile(activePortFile, timeoutMs, child, stderrRef);
    const port = Number(raw.split(/\r?\n/)[0]);
    if (!Number.isInteger(port) || port <= 0) {
      throw new Error(`DevToolsActivePort 内容异常：${raw}`);
    }
    const runtime = new BrowserRuntime({ executable: exe, child, profileDir, port, stderrRef });
    return runtime;
  } catch (error) {
    try {
      if (child.exitCode === null) child.kill();
    } catch {
      // 忽略收尾错误。
    }
    try {
      fs.rmSync(profileDir, { recursive: true, force: true, maxRetries: 3, retryDelay: 100 });
    } catch {
      // 忽略收尾错误。
    }
    throw error;
  }
}