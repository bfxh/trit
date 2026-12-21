// 前端验证用的本地静态服务器：只绑定 127.0.0.1，禁用缓存，记录每次请求。
import fs from "node:fs";
import http from "node:http";
import path from "node:path";

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".wasm": "application/wasm",
  ".css": "text/css; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".ico": "image/x-icon",
  ".txt": "text/plain; charset=utf-8",
};

export async function startStaticServer({ rootDir, failWasm = false, failGlue = false, holdWasm = false }) {
  const root = path.resolve(rootDir);
  const requests = [];
  let releaseWasmGate = null;
  let markWasmRequested = null;
  const wasmGate = holdWasm ? new Promise((resolve) => {
    releaseWasmGate = resolve;
  }) : null;
  const wasmRequested = holdWasm ? new Promise((resolve) => {
    markWasmRequested = resolve;
  }) : null;
  const releaseWasm = () => {
    releaseWasmGate?.();
    releaseWasmGate = null;
  };
  const server = http.createServer(async (request, response) => {
    const url = new URL(request.url || "/", "http://127.0.0.1");
    let pathname;
    try {
      pathname = decodeURIComponent(url.pathname);
    } catch {
      requests.push({ method: request.method, path: url.pathname, status: 400 });
      response.writeHead(400, { "content-type": "text/plain; charset=utf-8" });
      response.end("bad path");
      return;
    }
    if (pathname.endsWith("/")) pathname += "index.html";
    const relative = pathname.replace(/^\/+/, "");
    const target = path.resolve(root, relative);
    if (target !== root && !target.startsWith(root + path.sep)) {
      requests.push({ method: request.method, path: pathname, status: 403 });
      response.writeHead(403, { "content-type": "text/plain; charset=utf-8" });
      response.end("forbidden");
      return;
    }
    if (failWasm && target.toLowerCase().endsWith(".wasm")) {
      requests.push({ method: request.method, path: pathname, status: 404, injected: "wasm-404" });
      response.writeHead(404, { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" });
      response.end("injected wasm 404");
      return;
    }
    if (failGlue && pathname.endsWith("/trit_wasm.js")) {
      requests.push({ method: request.method, path: pathname, status: 404, injected: "glue-404" });
      response.writeHead(404, { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" });
      response.end("injected glue 404");
      return;
    }
    if (wasmGate && target.toLowerCase().endsWith(".wasm")) {
      markWasmRequested?.();
      markWasmRequested = null;
      await wasmGate;
      if (response.destroyed) return;
    }
    fs.readFile(target, (error, data) => {
      if (error) {
        const status = error.code === "ENOENT" ? 404 : 500;
        requests.push({ method: request.method, path: pathname, status });
        response.writeHead(status, { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" });
        response.end(status === 404 ? "not found" : "read error");
        return;
      }
      const type = MIME[path.extname(target).toLowerCase()] || "application/octet-stream";
      requests.push({ method: request.method, path: pathname, status: 200 });
      response.writeHead(200, {
        "content-type": type,
        "cache-control": "no-store",
        "cross-origin-resource-policy": "same-origin",
      });
      response.end(data);
    });
  });
  await new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(0, "127.0.0.1", resolve);
  });
  const address = server.address();
  const port = address.port;
  return {
    port,
    url: `http://127.0.0.1:${port}/`,
    requests,
    wasmRequested,
    releaseWasm,
    resetRequests() {
      requests.length = 0;
    },
    close() {
      releaseWasm();
      return new Promise((resolve) => {
        server.closeAllConnections?.();
        server.close(() => resolve());
      });
    },
  };
}