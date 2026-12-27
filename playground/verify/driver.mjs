// 真实浏览器页面驱动：CDP 输入事件 + 显式条件等待 + 观察收集。
// 这里不写固定 sleep；每条等待都盯住 DOM/页面状态，超时才报错。
function delay(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function isContextError(error) {
  const text = String(error?.message || error);
  return text.includes("Execution context was destroyed")
    || text.includes("Cannot find context")
    || text.includes("Inspected target navigated or closed");
}

export class PageDriver {
  constructor(connection) {
    this.cdp = connection;
    this.exceptions = [];
    this.consoleErrors = [];
    this.logErrors = [];
    this.requests = [];
    this.failedRequests = [];
    this.#wireEvents();
  }

  async enable() {
    for (const domain of ["Page", "Runtime", "Network", "Log"]) {
      await this.cdp.send(`${domain}.enable`);
    }
    await this.cdp.send("Network.setCacheDisabled", { cacheDisabled: true });
  }

  #wireEvents() {
    this.cdp.on("Runtime.exceptionThrown", (params) => {
      const details = params.exceptionDetails || {};
      const exception = details.exception || {};
      const text = exception.description || exception.value || details.text || "未捕获异常";
      this.exceptions.push(String(text));
    });
    this.cdp.on("Runtime.consoleAPICalled", (params) => {
      if (params.type !== "error" && params.type !== "assert") return;
      const text = (params.args || [])
        .map((arg) => arg.value ?? arg.description ?? arg.unserializableValue ?? "")
        .join(" ");
      this.consoleErrors.push(text);
    });
    this.cdp.on("Log.entryAdded", (params) => {
      const entry = params.entry || {};
      if (entry.level === "error") {
        this.logErrors.push(`${entry.text || ""}${entry.url ? ` (${entry.url})` : ""}`);
      }
    });
    this.cdp.on("Network.requestWillBeSent", (params) => {
      const url = params.request?.url;
      if (url) this.requests.push(url);
    });
    this.cdp.on("Network.loadingFailed", (params) => {
      this.failedRequests.push({ errorText: params.errorText || "loadingFailed", canceled: !!params.canceled });
    });
  }

  resetObservations() {
    this.exceptions.length = 0;
    this.consoleErrors.length = 0;
    this.logErrors.length = 0;
    this.requests.length = 0;
    this.failedRequests.length = 0;
  }

  async evaluate(fn, ...args) {
    const expression = typeof fn === "function"
      ? `(${fn.toString()})(${args.map((arg) => JSON.stringify(arg)).join(",")})`
      : String(fn);
    const result = await this.cdp.send("Runtime.evaluate", {
      expression,
      awaitPromise: true,
      returnByValue: true,
      userGesture: true,
    });
    if (result.exceptionDetails) {
      const details = result.exceptionDetails;
      const description = details.exception?.description || details.text || "页面脚本异常";
      throw new Error(`页面脚本异常：${description}`);
    }
    return result.result?.value;
  }

  async waitFor(predicate, { description = "条件", timeoutMs = 5000, pollMs = 15, args = [] } = {}) {
    const deadline = Date.now() + timeoutMs;
    let lastError = null;
    for (;;) {
      try {
        const value = typeof predicate === "function"
          ? await this.evaluate(predicate, ...args)
          : await this.evaluate(`!!(${predicate})`);
        if (value) return value;
      } catch (error) {
        if (!isContextError(error)) {
          lastError = error;
        }
      }
      if (Date.now() > deadline) {
        const suffix = lastError ? `；最后错误：${lastError.message || lastError}` : "";
        throw new Error(`等待超时（${timeoutMs}ms）：${description}${suffix}`);
      }
      await delay(pollMs);
    }
  }

  async goto(url) {
    this.resetObservations();
    const result = await this.cdp.send("Page.navigate", { url });
    if (result.errorText) {
      throw new Error(`导航失败（${url}）：${result.errorText}`);
    }
    const targetUrl = JSON.stringify(url);
    await this.waitFor(
      `location.href === ${targetUrl}`,
      { description: `页面完成导航（${url}）`, timeoutMs: 8000 },
    );
    await this.waitFor(
      "document.readyState === 'complete'",
      { description: `页面加载完成（${url}）`, timeoutMs: 10000 },
    );
  }

  async click(selector) {
    const box = await this.evaluate((sel) => {
      const el = document.querySelector(sel);
      if (!el) return { error: `找不到元素 ${sel}` };
      el.scrollIntoView({ block: "center", inline: "center" });
      const rect = el.getBoundingClientRect();
      if (rect.width <= 0 || rect.height <= 0) return { error: `元素不可见 ${sel}` };
      return {
        x: rect.left + rect.width / 2,
        y: rect.top + rect.height / 2,
        disabled: !!el.disabled,
      };
    }, selector);
    if (box.error) throw new Error(box.error);
    if (box.disabled) throw new Error(`元素处于禁用状态，无法点击：${selector}`);
    await this.cdp.send("Input.dispatchMouseEvent", {
      type: "mouseMoved", x: box.x, y: box.y, button: "none", pointerType: "mouse",
    });
    await this.cdp.send("Input.dispatchMouseEvent", {
      type: "mousePressed", x: box.x, y: box.y, button: "left", buttons: 1, clickCount: 1,
    });
    await this.cdp.send("Input.dispatchMouseEvent", {
      type: "mouseReleased", x: box.x, y: box.y, button: "left", buttons: 0, clickCount: 1,
    });
  }

  async fill(selector, text) {
    const focused = await this.evaluate((sel) => {
      const el = document.querySelector(sel);
      if (!el) return { error: `找不到元素 ${sel}` };
      if (el.tagName !== "TEXTAREA" && el.tagName !== "INPUT") return { error: `元素不可输入 ${sel}` };
      el.focus();
      el.select?.();
      return { ok: true };
    }, selector);
    if (focused.error) throw new Error(focused.error);
    if (text === "") {
      await this.cdp.send("Input.dispatchKeyEvent", {
        type: "keyDown", key: "Backspace", code: "Backspace", windowsVirtualKeyCode: 8,
      });
      await this.cdp.send("Input.dispatchKeyEvent", {
        type: "keyUp", key: "Backspace", code: "Backspace", windowsVirtualKeyCode: 8,
      });
    } else {
      await this.cdp.send("Input.insertText", { text });
    }
    const value = await this.evaluate((sel) => document.querySelector(sel)?.value, selector);
    if (value !== text) {
      throw new Error(`输入未生效（${selector}）：期望 ${JSON.stringify(text)}，实际 ${JSON.stringify(value)}`);
    }
  }

  async typeText(text) {
    await this.cdp.send("Input.insertText", { text });
  }

  async select(selector, value) {
    const result = await this.evaluate((sel, next) => {
      const el = document.querySelector(sel);
      if (!el) return `找不到元素 ${sel}`;
      el.value = next;
      if (el.value !== next) return `下拉框没有选项 ${next}`;
      el.dispatchEvent(new Event("input", { bubbles: true }));
      el.dispatchEvent(new Event("change", { bubbles: true }));
      return "ok";
    }, selector, value);
    if (result !== "ok") throw new Error(result);
  }

  async pressCtrlEnter() {
    const key = {
      key: "Enter", code: "Enter", windowsVirtualKeyCode: 13, nativeVirtualKeyCode: 13, modifiers: 2,
    };
    await this.cdp.send("Input.dispatchKeyEvent", { type: "keyDown", ...key });
    await this.cdp.send("Input.dispatchKeyEvent", { type: "keyUp", ...key });
  }

  async pressKey({ key, code, windowsVirtualKeyCode = 0, modifiers = 0, text } = {}) {
    const base = {
      key,
      code: code || key,
      windowsVirtualKeyCode,
      nativeVirtualKeyCode: windowsVirtualKeyCode,
      modifiers,
    };
    await this.cdp.send("Input.dispatchKeyEvent", {
      type: "keyDown", ...base, ...(text ? { text } : {}),
    });
    await this.cdp.send("Input.dispatchKeyEvent", { type: "keyUp", ...base });
  }

  async pressTab({ shift = false } = {}) {
    await this.pressKey({
      key: "Tab",
      code: "Tab",
      windowsVirtualKeyCode: 9,
      modifiers: shift ? 8 : 0,
    });
  }

  async pressEnter() {
    await this.pressKey({
      key: "Enter", code: "Enter", windowsVirtualKeyCode: 13, text: "\r",
    });
  }

  async focusState() {
    return this.evaluate(() => {
      const el = document.activeElement;
      if (!el) return null;
      const style = getComputedStyle(el);
      return {
        id: el.id || null,
        tag: el.tagName,
        role: el.getAttribute("role"),
        name: (el.getAttribute("aria-label") || el.textContent || "").trim(),
        outlineStyle: style.outlineStyle,
        outlineWidth: style.outlineWidth,
        outlineColor: style.outlineColor,
        boxShadow: style.boxShadow,
        borderColor: style.borderColor,
      };
    });
  }

  async browserInfo() {
    let product = null;
    let revision = null;
    try {
      const version = await this.cdp.send("Browser.getVersion");
      product = version.product || null;
      revision = version.revision || null;
    } catch {
      // 某些浏览器/协议版本不支持 Browser.getVersion，退回 UA。
    }
    const userAgent = await this.evaluate(() => navigator.userAgent);
    return { product, revision, userAgent };
  }

  async accessibilityTree() {
    await this.cdp.send("Accessibility.enable");
    return this.cdp.send("Accessibility.getFullAXTree");
  }

  async setViewport(width, height) {
    await this.cdp.send("Emulation.setDeviceMetricsOverride", {
      width, height, deviceScaleFactor: 1, mobile: false,
    });
  }

  async resetViewport() {
    await this.cdp.send("Emulation.clearDeviceMetricsOverride");
  }

  async captureScreenshot({ clip } = {}) {
    const params = { format: "png", fromSurface: true, captureBeyondViewport: false };
    if (clip) params.clip = { ...clip, scale: 1 };
    const result = await this.cdp.send("Page.captureScreenshot", params);
    if (!result?.data) throw new Error("Page.captureScreenshot 未返回图像数据");
    return Buffer.from(result.data, "base64");
  }

  async snapshot() {
    return this.evaluate(() => {
      const byId = (id) => document.getElementById(id);
      const status = byId("status");
      const algebra = byId("algebra");
      const tab3 = byId("tab3");
      const tab4 = byId("tab4");
      return {
        bodyWasm: document.body?.dataset.wasm ?? null,
        bodyMode: document.body?.dataset.mode ?? null,
        status: status?.textContent ?? null,
        statusClass: status?.className ?? null,
        statusRole: status?.getAttribute("role") ?? null,
        statusLive: status?.getAttribute("aria-live") ?? null,
        meta: byId("meta")?.textContent ?? null,
        result: byId("result")?.textContent ?? null,
        exprA: byId("exprA")?.value ?? null,
        exprB: byId("exprB")?.value ?? null,
        assign: byId("assign")?.value ?? null,
        algebra: algebra?.value ?? null,
        algebraDisabled: !!algebra?.disabled,
        tab3Selected: tab3?.getAttribute("aria-selected") ?? null,
        tab4Selected: tab4?.getAttribute("aria-selected") ?? null,
        netlist: byId("netlist")?.value ?? null,
        atpgAlgebra: byId("atpg-algebra")?.value ?? null,
        buttonsDisabled: [...document.querySelectorAll("button.run")].map((button) => button.disabled),
        seq: document.body?.dataset.seq ?? null,
      };
    });
  }

  async apiBatch(requests) {
    return this.evaluate(async (batch) => {
      const moduleUrl = new URL("./pkg/trit_wasm.js", document.baseURI).href;
      const wasm = await import(moduleUrl);
      const names = {
        evalExpr: "evalExpr",
        truthTable: "truthTable",
        equivalent: "equivalent",
        belnapEval: "belnapEval",
        belnapTable: "belnapTable",
        belnapEquiv: "belnapEquiv",
        atpg: "atpg_js",
      };
      return batch.map(({ op, args }) => {
        const exportName = names[op];
        if (!exportName || typeof wasm[exportName] !== "function") {
          return { ok: false, error: `未知导出：${op}` };
        }
        try {
          return { ok: true, value: wasm[exportName](...args) };
        } catch (error) {
          return { ok: false, error: String(error) };
        }
      });
    }, requests);
  }
}