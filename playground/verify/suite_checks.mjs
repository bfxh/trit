// 前端验证检查器与页面清洁断言。

export function short(value, limit = 360) {
  const text = typeof value === "string" ? value : JSON.stringify(value);
  if (text === undefined) return String(value);
  return text.length > limit ? `${text.slice(0, limit)}…（共 ${text.length} 字符）` : text;
}

export function makeChecker() {
  let count = 0;
  const metrics = {};
  const fail = (message) => {
    throw new Error(message);
  };
  return {
    credit(amount) {
      count += amount;
    },
    record(key, value) {
      metrics[key] = value;
    },
    check(condition, message) {
      count += 1;
      if (!condition) fail(message);
    },
    eq(actual, expected, label) {
      count += 1;
      if (actual !== expected) {
        fail(`${label}：期望 ${short(expected)}，实际 ${short(actual)}`);
      }
    },
    starts(text, prefix, label) {
      count += 1;
      const actual = String(text ?? "");
      if (!actual.startsWith(prefix)) {
        fail(`${label}：期望以 ${short(prefix)} 开头，实际 ${short(actual)}`);
      }
    },
    includes(text, fragment, label) {
      count += 1;
      const actual = String(text ?? "");
      if (!actual.includes(fragment)) {
        fail(`${label}：期望包含 ${short(fragment)}，实际 ${short(actual)}`);
      }
    },
    get count() {
      return count;
    },
    get metrics() {
      return metrics;
    },
  };
}

export function assertCleanPage(t, page, server, origin, {
  allowConsoleErrors = false,
  allowLogErrors = false,
  allowFailedRequests = false,
} = {}) {
  t.eq(page.exceptions.length, 0, `页面不应有未捕获异常：${short(page.exceptions)}`);
  if (!allowConsoleErrors) {
    t.eq(page.consoleErrors.length, 0, `页面不应有 console.error：${short(page.consoleErrors)}`);
  }
  if (!allowLogErrors) {
    t.eq(page.logErrors.length, 0, `页面不应有浏览器错误日志：${short(page.logErrors)}`);
  }
  const external = page.requests.filter((url) => (
    !url.startsWith(origin) && !url.startsWith("data:") && !url.startsWith("blob:") && !url.startsWith("about:")
  ));
  t.eq(external.length, 0, `页面不应请求站外资源：${short(external)}`);
  if (!allowFailedRequests) {
    const failed = server.requests.filter((entry) => entry.status >= 400);
    t.eq(failed.length, 0, `不应出现失败请求：${short(failed)}`);
    const networkFailed = page.failedRequests.filter((entry) => !entry.canceled);
    t.eq(networkFailed.length, 0, `不应出现网络加载失败：${short(networkFailed)}`);
  }
}
