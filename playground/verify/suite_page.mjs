// 前端验证浏览器页面就绪与求值等待辅助。

export async function openReady(page, server) {
  server.resetRequests();
  await page.goto(server.url);
  await page.waitFor(() => document.body?.dataset.wasm === "ready", {
    description: "WASM 就绪（body[data-wasm=ready]）",
    timeoutMs: 10000,
  });
  await page.waitFor(() => document.getElementById("status")?.textContent === "求值完成", {
    description: "首次自动求值完成",
    timeoutMs: 8000,
  });
}

export async function waitEval(page, expr, value, meta) {
  await page.waitFor(
    (expectedResult, expectedMeta) => (
      document.getElementById("status")?.textContent === "求值完成"
      && document.getElementById("meta")?.textContent === expectedMeta
      && document.getElementById("result")?.textContent === expectedResult
    ),
    {
      description: `求值结果 ${JSON.stringify(`${expr} = ${value}`)}（${meta}）`,
      args: [`${expr}\n  = ${value}`, meta],
    },
  );
}
