// 前端验证核心套件：真实 DOM 场景 + 浏览器/原生差分 + 故障注入 + 随机交互/无障碍/性能。
import { startStaticServer } from "./server.mjs";
import { fuzzSelfTest } from "./fuzz.mjs";
import { RANDOM_SEEDS, SEQUENCE_LENGTH, generateActions } from "./property.mjs";
import { replayActions } from "./interaction.mjs";
import { shrinkSelfTest, shrinkSequence } from "./shrink.mjs";
import {
  analyzePng, contrastRatio, diffPng, pageFocusedControlAudit, pageVisualAudit, parseCssColor,
  visualMathSelfTest,
} from "./visual.mjs";

function short(value, limit = 360) {
  const text = typeof value === "string" ? value : JSON.stringify(value);
  if (text === undefined) return String(value);
  return text.length > limit ? `${text.slice(0, limit)}…（共 ${text.length} 字符）` : text;
}

function makeChecker() {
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

async function openReady(page, server) {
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

async function waitEval(page, expr, value, meta) {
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

function assertCleanPage(t, page, server, origin, {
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

const TERNARY_AND_ROWS = [
  ["0", "0", "0"], ["1", "0", "0"], ["X", "0", "0"],
  ["0", "1", "0"], ["1", "1", "1"], ["X", "1", "X"],
  ["0", "X", "0"], ["1", "X", "X"], ["X", "X", "X"],
];

const BELNAP_AND_ROWS = [
  ["N", "N", "N"], ["F", "N", "F"], ["T", "N", "N"], ["B", "N", "F"],
  ["N", "F", "F"], ["F", "F", "F"], ["T", "F", "F"], ["B", "F", "F"],
  ["N", "T", "N"], ["F", "T", "F"], ["T", "T", "T"], ["B", "T", "B"],
  ["N", "B", "F"], ["F", "B", "F"], ["T", "B", "B"], ["B", "B", "B"],
];

function expectedTable(rows) {
  return ["a b | 值", ...rows.map(([a, b, value]) => `${a} ${b} | ${value}`)].join("\n");
}

function axSummary(tree) {
  const nodes = (tree.nodes || []).map((raw) => ({
    id: raw.nodeId,
    ignored: !!raw.ignored,
    role: raw.role?.value || "",
    name: (raw.name?.value || "").trim(),
    description: (raw.description?.value || "").trim(),
    props: Object.fromEntries((raw.properties || []).map((prop) => [prop.name, prop.value?.value])),
    childIds: raw.childIds || [],
  }));
  const byId = new Map(nodes.map((node) => [node.id, node]));
  const visible = nodes.filter((node) => !node.ignored);
  const textOf = (node, seen = new Set()) => {
    if (!node || seen.has(node.id)) return "";
    seen.add(node.id);
    const parts = [];
    if (node.name) parts.push(node.name);
    for (const childId of node.childIds) {
      const child = byId.get(childId);
      if (!child || child.ignored) continue;
      const text = textOf(child, seen);
      if (text) parts.push(text);
    }
    return parts.join(" ");
  };
  return { nodes, visible, byId, textOf };
}

function sortedNames(nodes) {
  return nodes.map((node) => node.name).sort();
}

export async function runCoreVerification({
  siteDir, page, corpus, oracleResults, fuzzCases = [], fuzzOracleResults = [],
}) {
  const failures = [];
  const metrics = {};
  let checks = 0;
  const server = await startStaticServer({ rootDir: siteDir });
  const failServer = await startStaticServer({ rootDir: siteDir, failWasm: true });
  const glueFailServer = await startStaticServer({ rootDir: siteDir, failGlue: true });
  const slowServer = await startStaticServer({ rootDir: siteDir, holdWasm: true });
  const origin = server.url.replace(/\/$/, "");
  const slowOrigin = slowServer.url.replace(/\/$/, "");

  const scenarios = [
    ["api-differential", async (t) => {
      await openReady(page, server);
      const browserResults = await page.apiBatch(corpus.map(({ op, args }) => ({ op, args })));
      t.eq(browserResults.length, oracleResults.length, "API 返回条数");
      for (let index = 0; index < corpus.length; index += 1) {
        const item = corpus[index];
        const expected = oracleResults[index];
        const actual = browserResults[index];
        if (expected.ok) {
          t.eq(actual.ok, true, `API 差分 [${item.id}] 应成功，实际 ${short(actual)}`);
          t.eq(actual.value, expected.value, `API 差分不一致 [${item.id}]`);
        } else {
          t.eq(actual.ok, false, `API 差分 [${item.id}] 应报错，实际 ${short(actual)}`);
          t.eq(actual.error, expected.error, `API 错误文案不一致 [${item.id}]`);
        }
      }
      assertCleanPage(t, page, server, origin);
    }],

    ...(fuzzCases.length > 0 ? [["api-fuzz", async (t) => {
      const selfTest = fuzzSelfTest();
      t.check(selfTest.ok, `模糊生成器自检失败：${short(selfTest)}`);
      t.eq(selfTest.cases, 35, "模糊自检用例数");
      await openReady(page, server);
      const browserResults = await page.apiBatch(fuzzCases.map(({ op, args }) => ({ op, args })));
      t.eq(browserResults.length, fuzzOracleResults.length, "FUZZ API 返回条数");
      const ops = {};
      let malformed = 0;
      let success = 0;
      let errors = 0;
      for (let index = 0; index < fuzzCases.length; index += 1) {
        const item = fuzzCases[index];
        const expected = fuzzOracleResults[index];
        const actual = browserResults[index];
        if (item.malformed) malformed += 1;
        ops[item.op] = (ops[item.op] ?? 0) + 1;
        if (expected.ok) {
          success += 1;
          t.eq(actual.ok, true, `FUZZ 差分不一致 [${item.id}] 应成功，实际 ${short(actual)}`);
          t.eq(actual.value, expected.value, `FUZZ 差分不一致 [${item.id}]`);
        } else {
          errors += 1;
          t.eq(actual.ok, false, `FUZZ 差分不一致 [${item.id}] 应报错，实际 ${short(actual)}`);
          t.eq(actual.error, expected.error, `FUZZ 差分不一致 [${item.id}] 错误文案`);
        }
      }
      t.record("fuzz", {
        cases: fuzzCases.length,
        malformed,
        success,
        errors,
        ops,
        generatorSelfTest: selfTest,
      });
      assertCleanPage(t, page, server, origin);
    }]] : []),

    ["load-ready", async (t) => {
      await openReady(page, server);
      const snap = await page.snapshot();
      t.eq(snap.bodyWasm, "ready", "加载完成后 body[data-wasm]");
      t.eq(snap.bodyMode, "ternary", "默认模式 body[data-mode]");
      t.eq(snap.status, "求值完成", "首次自动求值状态");
      t.eq(snap.statusClass, "ok", "状态样式");
      t.eq(snap.statusRole, "status", "状态元素 role");
      t.eq(snap.statusLive, "polite", "状态元素 aria-live");
      t.eq(snap.meta, "kleene", "默认语义");
      t.eq(snap.result, "a & (b | c)\n  = X", "默认表达式自动求值");
      t.eq(JSON.stringify(snap.buttonsDisabled), JSON.stringify([false, false, false, false]), "四个运行按钮应全部可用");
      t.eq(snap.algebraDisabled, false, "三值模式下语义下拉框应可用");
      t.eq(snap.exprA, "a & (b | c)", "默认表达式 A");
      t.eq(snap.exprB, "(a & b) | (a & c)", "默认表达式 B");
      t.eq(snap.assign, "a=1,b=X,c=0", "默认赋值");
      t.eq(snap.algebra, "kleene", "默认下拉值");
      t.eq(snap.netlist, "input a\ninput b\noutput y\ngate AND a b y", "默认网表");
      t.eq(snap.atpgAlgebra, "kleene", "默认 ATPG 语义");
      t.eq(snap.tab3Selected, "true", "默认选中三值页签");
      t.eq(snap.tab4Selected, "false", "默认未选中 Belnap 页签");
      assertCleanPage(t, page, server, origin);
    }],

    ["eval-algebras", async (t) => {
      await openReady(page, server);
      const cases = [
        ["a | b", "a=1,b=X", "kleene", "1"],
        ["a | b", "a=1,b=X", "lukasiewicz", "1"],
        ["a | b", "a=1,b=X", "bochvar", "X"],
        ["a => b", "a=X,b=X", "kleene", "X"],
        ["a => b", "a=X,b=X", "lukasiewicz", "1"],
        ["a => b", "a=X,b=X", "bochvar", "X"],
      ];
      for (const [expr, assign, algebra, value] of cases) {
        await page.fill("#exprA", expr);
        await page.fill("#assign", assign);
        await page.select("#algebra", algebra);
        await page.click("#btn-eval");
        await waitEval(page, expr, value, algebra);
        const snap = await page.snapshot();
        t.eq(snap.statusClass, "ok", `${algebra} 求值状态样式`);
        t.eq(snap.result, `${expr}\n  = ${value}`, `${algebra} 求值结果`);
      }
      assertCleanPage(t, page, server, origin);
    }],

    ["truth-table", async (t) => {
      await openReady(page, server);
      await page.fill("#exprA", "a & b");
      await page.click("#btn-table");
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "真值表"
        && document.getElementById("meta")?.textContent === "9 行"
      ), { description: "三值真值表渲染" });
      const snap = await page.snapshot();
      t.eq(snap.statusClass, "ok", "真值表状态样式");
      t.eq(snap.meta, "9 行", "三值真值表行数");
      t.eq(snap.result, expectedTable(TERNARY_AND_ROWS), "真值表渲染不一致");
      assertCleanPage(t, page, server, origin);
    }],

    ["equivalent", async (t) => {
      await openReady(page, server);
      await page.fill("#exprA", "!(a & b)");
      await page.fill("#exprB", "!a | !b");
      await page.click("#btn-equiv");
      await page.waitFor(() => document.getElementById("status")?.textContent === "等价", {
        description: "等价判定为真",
      });
      let snap = await page.snapshot();
      t.eq(snap.statusClass, "ok", "等价状态样式");
      t.eq(snap.meta, "2 个变量", "等价变量数");
      t.eq(snap.result, "A ≡ B 在 kleene 下逐点相等\n变量数 2", "等价判定渲染");

      await page.fill("#exprA", "a & b");
      await page.fill("#exprB", "a | b");
      await page.click("#btn-equiv");
      await page.waitFor(() => document.getElementById("status")?.textContent === "不等价", {
        description: "给出反例",
      });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "不等价状态样式");
      t.eq(snap.meta, "2 个变量", "不等价变量数");
      t.eq(snap.result, "反例：a=1，b=0", "反例渲染");
      assertCleanPage(t, page, server, origin);
    }],

    ["keyboard-shortcut", async (t) => {
      await openReady(page, server);
      await page.fill("#exprA", "a & b");
      await page.fill("#assign", "a=1,b=1");
      await page.pressCtrlEnter();
      await waitEval(page, "a & b", "1", "kleene");
      const snap = await page.snapshot();
      t.eq(snap.result, "a & b\n  = 1", "Ctrl+Enter 求值结果");
      assertCleanPage(t, page, server, origin);
    }],

    ["belnap-flow", async (t) => {
      await openReady(page, server);
      await page.click("#tab4");
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "切到 Belnap 模式",
      });
      let snap = await page.snapshot();
      t.eq(snap.bodyMode, "belnap", "Belnap 模式标记");
      t.eq(snap.tab3Selected, "false", "Belnap 页签状态 3");
      t.eq(snap.tab4Selected, "true", "Belnap 页签状态 4");
      t.eq(snap.algebraDisabled, true, "Belnap 模式禁用语义下拉框");
      t.eq(snap.exprA, "a & b", "Belnap 默认表达式 A");
      t.eq(snap.exprB, "b & a", "Belnap 默认表达式 B");
      t.eq(snap.assign, "a=N,b=B,c=T", "Belnap 默认赋值");

      await page.click("#btn-eval");
      await waitEval(page, "a & b", "F", "belnap");

      await page.click("#btn-table");
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "真值表"
        && document.getElementById("meta")?.textContent === "16 行"
      ), { description: "Belnap 真值表渲染" });
      snap = await page.snapshot();
      const belnapTable = snap.result;
      t.eq(snap.meta, "16 行", "Belnap 真值表行数");
      t.eq(belnapTable, expectedTable(BELNAP_AND_ROWS), "Belnap 真值表渲染不一致");

      await page.click("#btn-equiv");
      await page.waitFor(() => document.getElementById("status")?.textContent === "等价", {
        description: "Belnap 等价判定为真",
      });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "ok", "Belnap 等价状态样式");
      t.eq(snap.meta, "2 个变量", "Belnap 等价变量数");
      t.eq(snap.result, "A ≡ B 在 belnap 下逐点相等\n变量数 2", "Belnap 等价渲染");

      await page.fill("#exprA", "a & b");
      await page.fill("#exprB", "a | b");
      await page.click("#btn-equiv");
      await page.waitFor(() => document.getElementById("status")?.textContent === "不等价", {
        description: "Belnap 不等价给出反例",
      });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "Belnap 不等价状态样式");
      t.eq(snap.meta, "2 个变量", "Belnap 不等价变量数");
      t.eq(snap.result, "反例：a=F，b=N", "Belnap 反例渲染");

      await page.click("#tab3");
      await page.waitFor(() => document.body?.dataset.mode === "ternary", {
        description: "切回三值模式",
      });
      snap = await page.snapshot();
      t.eq(snap.algebraDisabled, false, "切回三值重新启用语义下拉框");
      t.eq(snap.exprA, "a & (b | c)", "切回三值恢复默认表达式 A");
      t.eq(snap.assign, "a=1,b=X,c=0", "切回三值恢复默认赋值");
      await page.click("#btn-eval");
      await waitEval(page, "a & (b | c)", "X", "kleene");
      assertCleanPage(t, page, server, origin);
    }],

    ["invalid-inputs", async (t) => {
      await openReady(page, server);
      const initial = await page.snapshot();

      await page.fill("#exprA", "a &");
      await page.click("#btn-eval");
      await page.waitFor(() => document.getElementById("status")?.textContent?.startsWith("解析失败："), {
        description: "语法错误提示",
      });
      let snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "语法错误样式");
      t.starts(snap.status, "解析失败：", "语法错误文案");
      t.eq(snap.result, initial.result, "语法错误不应覆盖上一次结果");

      await page.fill("#exprA", "a & b");
      await page.fill("#assign", "bad");
      await page.click("#btn-eval");
      await page.waitFor(() => document.getElementById("status")?.textContent?.startsWith("赋值应为 name=value"), {
        description: "赋值格式错误提示",
      });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "赋值格式错误样式");
      t.starts(snap.status, "赋值应为 name=value", "赋值格式错误文案");

      await page.fill("#assign", "a=1,b=Z");
      await page.click("#btn-eval");
      await page.waitFor(() => document.getElementById("status")?.textContent?.startsWith("未知取值"), {
        description: "未知取值提示",
      });
      snap = await page.snapshot();
      t.starts(snap.status, "未知取值", "未知取值文案");

      const eleven = "a & b & c & d & e & f & g & h & i & j & k";
      await page.fill("#assign", "a=1,b=X");
      await page.fill("#exprA", eleven);
      await page.click("#btn-table");
      await page.waitFor(() => document.getElementById("status")?.textContent?.includes("超过 10"), {
        description: "三值真值表变量数上限提示",
      });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "三值变量超限样式");
      t.includes(snap.status, "超过 10", "三值变量超限文案");

      await page.click("#tab4");
      await page.waitFor(() => document.body?.dataset.mode === "belnap", { description: "切到 Belnap" });
      await page.fill("#exprA", "a & b & c & d & e & f & g");
      await page.click("#btn-table");
      await page.waitFor(() => document.getElementById("status")?.textContent === "四值真值表最多 6 个变量", {
        description: "Belnap 真值表变量数上限提示",
      });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "Belnap 变量超限样式");

      await page.fill("#exprA", "a & b & c & d & e & f & g & h & i");
      await page.click("#btn-equiv");
      await page.waitFor(() => (
        document.getElementById("status")?.textContent
          === "Belnap 等价最多 8 个变量（4^9 = 262144 组），当前 9"
      ), { description: "Belnap 等价变量数上限提示" });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "Belnap 等价变量超限样式");

      await page.click("#tab3");
      await page.waitFor(() => document.body?.dataset.mode === "ternary", { description: "恢复三值" });
      await page.fill("#exprA", "a & b");
      await page.fill("#assign", "a=1,b=1");
      await page.click("#btn-eval");
      await waitEval(page, "a & b", "1", "kleene");
      assertCleanPage(t, page, server, origin);
    }],

    ["atpg-flow", async (t) => {
      await openReady(page, server);
      await page.click("#btn-atpg");
      await page.waitFor(() => document.getElementById("status")?.textContent === "ATPG 完成", {
        description: "ATPG 完成",
      });
      let snap = await page.snapshot();
      t.eq(snap.statusClass, "ok", "ATPG 状态样式");
      t.eq(snap.meta, "覆盖 100.0% · 3 个向量 · kleene", "ATPG 覆盖率与向量数");
      t.eq(snap.result, [
        "覆盖 100.0%（4/4 可测）",
        "测试向量 3 个（穷举：是；最优：是；不可测：0；X 覆盖：0.0%）",
        "  1. a=1，b=1 → 覆盖 [0,2]",
        "  2. a=0，b=1 → 覆盖 [1]",
        "  3. a=1，b=0 → 覆盖 [3]",
      ].join("\n"), "ATPG 结果渲染");

      await page.select("#atpg-algebra", "lukasiewicz");
      await page.click("#btn-atpg");
      await page.waitFor(() => (
        document.getElementById("meta")?.textContent === "覆盖 100.0% · 3 个向量 · lukasiewicz"
      ), { description: "ATPG 语义切换" });
      snap = await page.snapshot();
      t.eq(snap.atpgAlgebra, "lukasiewicz", "ATPG 语义选择");

      const okResult = snap.result;
      const okMeta = snap.meta;
      await page.fill("#netlist", "input a\noutput y\nbogus a y");
      await page.click("#btn-atpg");
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "第 3 行：未知指令 \"bogus\""
      ), { description: "ATPG 非法网表提示" });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "ATPG 非法网表样式");
      t.eq(snap.result, okResult, "ATPG 错误不覆盖旧结果");
      t.eq(snap.meta, okMeta, "ATPG 错误不覆盖旧 meta");

      const eleven = `${Array.from({ length: 11 }, (_, index) => `input i${index}`).join("\n")}\noutput y\ngate AND i0 i1 y`;
      await page.fill("#netlist", eleven);
      await page.click("#btn-atpg");
      await page.waitFor(() => document.getElementById("status")?.textContent === "ATPG 最多 10 个主输入", {
        description: "ATPG 主输入上限提示",
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["reload-resets-state", async (t) => {
      await openReady(page, server);
      await page.fill("#exprA", "a & b");
      await page.click("#btn-table");
      await page.waitFor(() => document.getElementById("status")?.textContent === "真值表", {
        description: "刷新前运行一次真值表",
      });
      await openReady(page, server);
      const snap = await page.snapshot();
      t.eq(snap.status, "求值完成", "刷新后自动求值");
      t.eq(snap.result, "a & (b | c)\n  = X", "刷新后恢复默认表达式");
      t.eq(snap.assign, "a=1,b=X,c=0", "刷新后恢复默认赋值");
      t.eq(snap.meta, "kleene", "刷新后恢复默认语义");
      assertCleanPage(t, page, server, origin);
    }],

    ["random-sequence", async (t) => {
      const selfTest = await shrinkSelfTest();
      t.check(selfTest.ok, `收缩器自检失败：${short(selfTest)}`);
      t.eq(selfTest.shrunk.length, 2, "收缩器应删除无关步骤");
      t.eq(JSON.stringify(selfTest.single), JSON.stringify(["boom"]), "收缩器应保留最小单步反例");
      const reset = async () => {
        await openReady(page, server);
      };
      const sequences = [];
      for (const seed of RANDOM_SEEDS) {
        const actions = generateActions(seed, SEQUENCE_LENGTH);
        const outcome = await replayActions(page, reset, actions);
        if (!outcome.ok) {
          let minimized = actions;
          let shrinkError = null;
          try {
            minimized = await shrinkSequence(
              actions,
              async (candidate) => !(await replayActions(page, reset, candidate)).ok,
            );
          } catch (error) {
            shrinkError = error.message || String(error);
          }
          t.credit(outcome.checks);
          const suffix = shrinkError ? `；收缩器异常：${shrinkError}` : "";
          t.check(false, `随机交互失败 seed=0x${seed.toString(16)}：${outcome.failure}；最小反例 ${minimized.length} 步：${short(minimized, 600)}${suffix}`);
          return;
        }
        t.credit(outcome.checks);
        sequences.push({ seed: `0x${seed.toString(16)}`, steps: actions.length });
      }
      assertCleanPage(t, page, server, origin);
      t.record("random", { seeds: RANDOM_SEEDS.length, steps: SEQUENCE_LENGTH, sequences });
    }],

    ["accessibility-keyboard", async (t) => {
      await openReady(page, server);
      const audit = await page.evaluate(() => {
        const fieldIds = ["exprA", "exprB", "assign", "algebra", "netlist", "atpg-algebra"];
        const fields = {};
        for (const id of fieldIds) {
          const element = document.getElementById(id);
          const label = element ? document.querySelector(`label[for="${id}"]`) : null;
          fields[id] = {
            present: !!element,
            label: label?.textContent?.trim() || "",
            ariaLabel: element?.getAttribute("aria-label")?.trim() || "",
          };
        }
        const buttons = [...document.querySelectorAll("button")].map((button) => ({
          id: button.id || "(无 id)",
          name: (button.getAttribute("aria-label") || button.textContent || "").trim(),
          type: button.getAttribute("type"),
        }));
        const tabs = [...document.querySelectorAll('[role="tab"]')].map((tab) => ({
          id: tab.id,
          role: tab.getAttribute("role"),
          controls: tab.getAttribute("aria-controls"),
          controlsExists: !!document.getElementById(tab.getAttribute("aria-controls") || ""),
        }));
        const ids = [...document.querySelectorAll("[id]")].map((element) => element.id);
        const status = document.getElementById("status");
        const panel = document.getElementById("mainGrid");
        return {
          lang: document.documentElement.lang,
          mainCount: document.querySelectorAll("main").length,
          h1Count: document.querySelectorAll("h1").length,
          h2Count: document.querySelectorAll("h2").length,
          duplicateIds: ids.length - new Set(ids).size,
          fields,
          buttons,
          tabs,
          statusRole: status?.getAttribute("role"),
          statusLive: status?.getAttribute("aria-live"),
          panelRole: panel?.getAttribute("role"),
          panelLabel: panel?.getAttribute("aria-labelledby"),
        };
      });
      t.eq(audit.lang, "zh-CN", "文档语言");
      t.eq(audit.mainCount, 1, "main 地标数量");
      t.eq(audit.h1Count, 1, "h1 数量");
      t.eq(audit.h2Count, 1, "h2 数量");
      t.eq(audit.duplicateIds, 0, "页面不应有重复 id");
      for (const [id, field] of Object.entries(audit.fields)) {
        t.check(field.present && (field.label.length > 0 || field.ariaLabel.length > 0),
          `表单控件 ${id} 应有可读的无障碍名称（label[for] 或 aria-label）`);
      }
      for (const button of audit.buttons) {
        t.check(button.name.length > 0, `按钮 ${button.id} 应有可读名称`);
        t.eq(button.type, "button", `按钮 ${button.id} 的 type`);
      }
      t.eq(audit.tabs.length, 2, "页签数量");
      for (const tab of audit.tabs) {
        t.eq(tab.role, "tab", `页签 ${tab.id} role`);
        t.eq(tab.controls, "mainGrid", `页签 ${tab.id} aria-controls`);
        t.check(tab.controlsExists, `页签 ${tab.id} aria-controls 应指向存在元素`);
      }
      t.eq(audit.statusRole, "status", "status 角色");
      t.eq(audit.statusLive, "polite", "status aria-live");
      t.eq(audit.panelRole, "tabpanel", "主面板 role");
      t.eq(audit.panelLabel, "tab3", "主面板初始 aria-labelledby");

      await page.evaluate(() => {
        document.activeElement?.blur?.();
        document.body?.focus?.();
      });
      const expectedOrder = [
        "tab3", "exprA", "exprB", "assign", "algebra",
        "btn-eval", "btn-table", "btn-equiv", "netlist", "atpg-algebra", "btn-atpg",
      ];
      const focusStates = [];
      for (let index = 0; index < expectedOrder.length; index += 1) {
        await page.pressTab();
        focusStates.push(await page.focusState());
      }
      const actualOrder = focusStates.map((state) => state?.id || null);
      t.eq(JSON.stringify(actualOrder), JSON.stringify(expectedOrder), "Tab 焦点顺序应覆盖全部可交互控件");
      for (let index = 0; index < focusStates.length; index += 1) {
        const state = focusStates[index];
        const visible = !!state && state.outlineStyle !== "none"
          && state.outlineWidth !== "0px" && parseFloat(state.outlineWidth) >= 1;
        t.check(visible, `键盘焦点 ${expectedOrder[index]} 应有可见轮廓（实际 ${short(state)}）`);
      }

      await openReady(page, server);
      await page.evaluate(() => {
        document.activeElement?.blur?.();
      });
      await page.pressTab();
      let focus = await page.focusState();
      t.eq(focus?.id, "tab3", "首个 Tab 应聚焦选中的三值页签");
      await page.pressEnter();
      await page.waitFor(() => document.body?.dataset.mode === "ternary", {
        description: "键盘 Enter 激活当前三值页签",
      });
      t.eq(await page.evaluate(() => document.activeElement?.id), "tab3", "Enter 激活页签后焦点应保留在当前页签");
      const roving = await page.evaluate(() => ({
        tab3: document.getElementById("tab3")?.tabIndex,
        tab4: document.getElementById("tab4")?.tabIndex,
        label: document.getElementById("mainGrid")?.getAttribute("aria-labelledby"),
      }));
      t.eq(roving.tab3, 0, "选中三值页签 tabindex");
      t.eq(roving.tab4, -1, "未选中 Belnap 页签 tabindex");
      t.eq(roving.label, "tab3", "主面板 aria-labelledby 保持三值页签");
      assertCleanPage(t, page, server, origin);
    }],

    ["accessibility-tree", async (t) => {
      await openReady(page, server);
      const tree = axSummary(await page.accessibilityTree());
      const byRole = (role, source = tree) => source.visible.filter((node) => node.role === role);

      const root = byRole("RootWebArea")[0];
      t.check(!!root && root.name === "trit playground", `无障碍树 RootWebArea 名称：${short(root)}`);
      t.eq(byRole("main").length, 1, "无障碍树 main 地标数量");
      t.eq(byRole("tablist").length, 1, "无障碍树 tablist 数量");

      const headings = byRole("heading");
      t.eq(headings.length, 2, "无障碍树 heading 数量");
      const h1 = headings.find((node) => Number(node.props.level) === 1);
      const h2 = headings.find((node) => Number(node.props.level) === 2);
      t.check(!!h1 && h1.name === "trit playground", `无障碍树 h1 名称与 level：${short(h1)}`);
      t.check(!!h2 && h2.name === "网表 ATPG", `无障碍树 h2 名称与 level：${short(h2)}`);

      const buttons = byRole("button");
      const expectedButtons = ["求值", "真值表", "等价", "生成测试向量"].sort();
      t.eq(JSON.stringify(sortedNames(buttons)), JSON.stringify(expectedButtons), "无障碍树按钮名称");
      for (const button of buttons) {
        t.check(button.props.disabled !== true, `无障碍树按钮 ${button.name} 在就绪后应可用`);
      }

      const textboxes = byRole("textbox");
      const expectedTextboxes = ["表达式 A", "表达式 B（等价判定用，可空）", "赋值", "网表"].sort();
      t.eq(JSON.stringify(sortedNames(textboxes)), JSON.stringify(expectedTextboxes), "无障碍树文本框名称");

      const comboboxes = byRole("combobox");
      const expectedComboboxes = ["三值语义", "网表语义"].sort();
      t.eq(JSON.stringify(sortedNames(comboboxes)), JSON.stringify(expectedComboboxes), "无障碍树下拉框名称应互不重名");
      for (const combo of comboboxes) {
        t.check(combo.props.disabled !== true, `无障碍树下拉框 ${combo.name} 初始应可用`);
      }

      const tabs = byRole("tab");
      t.eq(tabs.length, 2, "无障碍树 tab 数量");
      const tab3 = tabs.find((node) => node.name === "三值");
      const tab4 = tabs.find((node) => node.name === "四值 Belnap");
      t.check(!!tab3 && tab3.props.selected === true, `无障碍树三值页签 selected：${short(tab3)}`);
      t.check(!!tab4 && tab4.props.selected === false, `无障碍树 Belnap 页签 selected：${short(tab4)}`);
      for (const tab of tabs) {
        t.eq(tab.props.controls, "mainGrid", `无障碍树页签 ${tab.name} controls`);
      }
      const panel = byRole("tabpanel")[0];
      t.check(!!panel && panel.name === "三值", `无障碍树 tabpanel 名称：${short(panel)}`);

      const status = byRole("status")[0];
      t.check(!!status, "无障碍树应有 status 活区");
      t.eq(status?.props.live, "polite", "无障碍树 status live");
      t.includes(tree.textOf(status), "求值完成", "无障碍树 status 文本");
      const interactive = [...buttons, ...textboxes, ...comboboxes, ...tabs];
      t.check(interactive.every((node) => node.name.length > 0), "无障碍树不应有无名可交互控件");
      t.record("accessibilityTree", {
        visibleNodes: tree.visible.length,
        buttons: buttons.length,
        textboxes: textboxes.length,
        comboboxes: comboboxes.length,
        tabs: tabs.length,
      });

      await page.fill("#exprA", "a &");
      await page.click("#btn-eval");
      await page.waitFor(
        () => document.getElementById("status")?.textContent?.startsWith("解析失败："),
        { description: "语法错误状态（无障碍树更新）", timeoutMs: 5000 },
      );
      const errorTree = axSummary(await page.accessibilityTree());
      const errorStatus = errorTree.visible.find((node) => node.role === "status");
      t.check(!!errorStatus, "错误后无障碍树仍应有 status 角色");
      t.eq(errorStatus?.props.live, "polite", "错误后无障碍树 status live");
      t.includes(errorTree.textOf(errorStatus), "解析失败", "错误后无障碍树 status 文本");

      await page.click("#tab4");
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "切换到 Belnap（无障碍树审计）",
      });
      const belnapTree = axSummary(await page.accessibilityTree());
      const belnapTabs = belnapTree.visible.filter((node) => node.role === "tab");
      const belnapTab3 = belnapTabs.find((node) => node.name === "三值");
      const belnapTab4 = belnapTabs.find((node) => node.name === "四值 Belnap");
      t.check(!!belnapTab3 && belnapTab3.props.selected === false, "无障碍树三值页签 selected 跟随切换");
      t.check(!!belnapTab4 && belnapTab4.props.selected === true, "无障碍树 Belnap 页签 selected 跟随切换");
      const belnapPanel = belnapTree.visible.find((node) => node.role === "tabpanel");
      t.eq(belnapPanel?.name, "四值 Belnap", "无障碍树 tabpanel 名称跟随 Belnap 页签");
      const belnapCombos = belnapTree.visible.filter((node) => node.role === "combobox");
      const ternaryCombo = belnapCombos.find((node) => node.name === "三值语义");
      const netlistCombo = belnapCombos.find((node) => node.name === "网表语义");
      t.eq(ternaryCombo?.props.disabled, true, "无障碍树三值语义下拉框在 Belnap 模式禁用");
      t.check(!!netlistCombo && netlistCombo.props.disabled !== true, "无障碍树网表语义下拉框在 Belnap 模式仍可用");

      await page.click("#tab3");
      await page.waitFor(() => document.body?.dataset.mode === "ternary", {
        description: "无障碍树审计后切回三值",
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["keyboard-workflow", async (t) => {
      const pressKey = (key, code, windowsVirtualKeyCode, extra = {}) => page.pressKey({
        key, code, windowsVirtualKeyCode, ...extra,
      });
      const pressArrowRight = () => pressKey("ArrowRight", "ArrowRight", 39);
      const pressArrowLeft = () => pressKey("ArrowLeft", "ArrowLeft", 37);
      const pressHome = () => pressKey("Home", "Home", 36);
      const pressEnd = () => pressKey("End", "End", 35);
      const pressArrowDown = () => pressKey("ArrowDown", "ArrowDown", 40);
      const pressSpace = () => pressKey(" ", "Space", 32, { text: " " });
      const activeId = () => page.evaluate(() => document.activeElement?.id || null);
      const valueOf = (id) => page.evaluate(
        (elementId) => document.getElementById(elementId)?.value ?? null,
        id,
      );
      const replaceFocused = async (text) => {
        await pressKey("a", "KeyA", 65, { modifiers: 2 });
        await page.typeText(text);
      };
      const readTabs = () => page.evaluate(() => {
        const tab3 = document.getElementById("tab3");
        const tab4 = document.getElementById("tab4");
        return {
          active: document.activeElement?.id || null,
          tab3Index: tab3?.tabIndex,
          tab4Index: tab4?.tabIndex,
          selected3: tab3?.getAttribute("aria-selected"),
          selected4: tab4?.getAttribute("aria-selected"),
          mode: document.body?.dataset.mode ?? null,
          algebraDisabled: !!document.getElementById("algebra")?.disabled,
          label: document.getElementById("mainGrid")?.getAttribute("aria-labelledby"),
        };
      });

      await openReady(page, server);
      const initial = await readTabs();
      t.eq(initial.tab3Index, 0, "键盘页签：初始三值页签 tabindex");
      t.eq(initial.tab4Index, -1, "键盘页签：初始 Belnap 页签 tabindex");
      await page.evaluate(() => {
        document.activeElement?.blur?.();
      });
      await page.pressTab();
      t.eq(await activeId(), "tab3", "键盘页签：首个 Tab 应聚焦选中页签");

      await pressArrowRight();
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "键盘页签：ArrowRight 切到 Belnap",
      });
      let state = await readTabs();
      t.eq(state.active, "tab4", "键盘页签：ArrowRight 后焦点应在 Belnap 页签");
      t.eq(state.tab3Index, -1, "键盘页签：Belnap 激活后三值页签 tabindex");
      t.eq(state.tab4Index, 0, "键盘页签：Belnap 激活后 Belnap 页签 tabindex");
      t.eq(state.selected3, "false", "键盘页签：Belnap 激活后三值页签 aria-selected");
      t.eq(state.selected4, "true", "键盘页签：Belnap 激活后 Belnap 页签 aria-selected");
      t.eq(state.algebraDisabled, true, "键盘页签：Belnap 激活后禁用三值语义下拉框");
      t.eq(state.label, "tab4", "键盘页签：Belnap 激活后 tabpanel aria-labelledby");

      await pressArrowLeft();
      await page.waitFor(() => document.body?.dataset.mode === "ternary", {
        description: "键盘页签：ArrowLeft 切回三值",
      });
      state = await readTabs();
      t.eq(state.active, "tab3", "键盘页签：ArrowLeft 后焦点应在三值页签");
      t.eq(state.tab3Index, 0, "键盘页签：ArrowLeft 后三值页签 tabindex");
      t.eq(state.tab4Index, -1, "键盘页签：ArrowLeft 后 Belnap 页签 tabindex");

      await pressEnd();
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "键盘页签：End 切到 Belnap",
      });
      t.eq(await activeId(), "tab4", "键盘页签：End 后焦点应在末页签");
      await pressHome();
      await page.waitFor(() => document.body?.dataset.mode === "ternary", {
        description: "键盘页签：Home 切回三值",
      });
      state = await readTabs();
      t.eq(state.active, "tab3", "键盘页签：Home 后焦点应在首页签");
      t.eq(state.tab4Index, -1, "键盘页签：Home 后 Belnap 页签 tabindex");

      await pressArrowLeft();
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "键盘页签：ArrowLeft 从首页签循环到末页签",
      });
      t.eq(await activeId(), "tab4", "键盘页签：首页签 ArrowLeft 应循环到 Belnap");
      await pressArrowRight();
      await page.waitFor(() => document.body?.dataset.mode === "ternary", {
        description: "键盘页签：ArrowRight 从末页签循环到首页签",
      });
      t.eq(await activeId(), "tab3", "键盘页签：末页签 ArrowRight 应循环到三值");

      await pressArrowRight();
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "键盘页签：再次切到 Belnap 做纯键盘求值",
      });
      await page.pressTab();
      t.eq(await activeId(), "exprA", "键盘流程：从选中的 Belnap 页签 Tab 应进入表达式 A");
      await page.pressCtrlEnter();
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "求值完成"
        && document.getElementById("meta")?.textContent === "belnap"
        && document.getElementById("result")?.textContent === "a & b\n  = F"
      ), { description: "键盘流程：Belnap 模式 Ctrl+Enter 求值" });

      await openReady(page, server);
      await page.evaluate(() => {
        document.activeElement?.blur?.();
      });
      await page.pressTab();
      t.eq(await activeId(), "tab3", "键盘流程：页面首个 Tab 应聚焦选中页签");
      await page.pressTab();
      t.eq(await activeId(), "exprA", "键盘流程：未选中页签不在 Tab 序列，直接进入表达式 A");
      await replaceFocused("a => b");
      t.eq(await valueOf("exprA"), "a => b", "键盘流程：表达式 A 键盘全选替换");
      await page.pressTab();
      t.eq(await activeId(), "exprB", "键盘流程：Tab 进入表达式 B");
      await replaceFocused("a => b");
      t.eq(await valueOf("exprB"), "a => b", "键盘流程：表达式 B 键盘全选替换");
      await page.pressTab();
      t.eq(await activeId(), "assign", "键盘流程：Tab 进入赋值");
      await replaceFocused("a=X,b=X");
      t.eq(await valueOf("assign"), "a=X,b=X", "键盘流程：赋值键盘全选替换");
      await page.pressTab();
      t.eq(await activeId(), "algebra", "键盘流程：Tab 进入三值语义");
      await pressArrowDown();
      t.eq(await valueOf("algebra"), "lukasiewicz", "键盘流程：ArrowDown 切换三值语义");
      await page.pressTab();
      t.eq(await activeId(), "btn-eval", "键盘流程：Tab 进入求值按钮");
      await pressSpace();
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "求值完成"
        && document.getElementById("meta")?.textContent === "lukasiewicz"
        && document.getElementById("result")?.textContent === "a => b\n  = 1"
      ), { description: "键盘流程：Space 激活求值并得到 Łukasiewicz 结果" });
      t.eq(await activeId(), "btn-eval", "键盘流程：Space 激活后焦点应保留在求值按钮");
      await page.pressTab();
      t.eq(await activeId(), "btn-table", "键盘流程：Tab 进入真值表按钮");
      await page.pressEnter();
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "真值表"
        && document.getElementById("meta")?.textContent === "9 行"
        && (document.getElementById("result")?.textContent || "").startsWith("a b | 值")
      ), { description: "键盘流程：Enter 激活真值表" });
      t.eq(await activeId(), "btn-table", "键盘流程：Enter 激活后焦点应保留在真值表按钮");
      await page.pressTab();
      t.eq(await activeId(), "btn-equiv", "键盘流程：Tab 进入等价按钮");
      await pressSpace();
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "等价"
        && document.getElementById("meta")?.textContent === "2 个变量"
        && document.getElementById("result")?.textContent === "A ≡ B 在 lukasiewicz 下逐点相等\n变量数 2"
      ), { description: "键盘流程：Space 激活等价判定" });
      t.eq(await activeId(), "btn-equiv", "键盘流程：等价判定后焦点应保留在按钮");

      await openReady(page, server);
      await page.evaluate(() => {
        document.activeElement?.blur?.();
      });
      for (let index = 0; index < 2; index += 1) await page.pressTab();
      t.eq(await activeId(), "exprA", "键盘流程：错误恢复前 Tab 到表达式 A");
      await replaceFocused("a &");
      await page.pressCtrlEnter();
      await page.waitFor(
        () => document.getElementById("status")?.textContent?.startsWith("解析失败："),
        { description: "键盘流程：Ctrl+Enter 触发语法错误" },
      );
      let snap = await page.snapshot();
      t.eq(snap.statusClass, "bad", "键盘流程：错误态样式");
      t.eq(await activeId(), "exprA", "键盘焦点：Ctrl+Enter 报错后焦点应保留在表达式 A");
      await replaceFocused("a & b");
      await page.pressCtrlEnter();
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "求值完成"
        && document.getElementById("result")?.textContent === "a & b\n  = X"
      ), { description: "键盘流程：修正后用 Ctrl+Enter 恢复求值" });
      snap = await page.snapshot();
      t.eq(snap.statusClass, "ok", "键盘流程：恢复后状态样式");
      t.eq(await activeId(), "exprA", "键盘焦点：恢复求值后焦点应保留在表达式 A");

      t.record("keyboardWorkflow", {
        tabStops: 11,
        tablistKeys: ["ArrowRight", "ArrowLeft", "Home", "End"],
        rovingTabindex: true,
        actions: ["Ctrl+A 替换", "ArrowDown 选语义", "Space 求值", "Enter 真值表", "Space 等价", "Ctrl+Enter 错误与恢复"],
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["responsive-layout", async (t) => {
      await openReady(page, server);
      const viewports = [
        ["桌面", 1280, 900],
        ["平板", 768, 900],
        ["断点上", 561, 900],
        ["断点下", 560, 900],
        ["手机", 375, 812],
        ["窄屏", 320, 640],
      ];
      const recorded = [];
      try {
        for (const [name, width, height] of viewports) {
          await page.setViewport(width, height);
          await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
          const probe = await page.evaluate(() => {
            const round = (value) => Math.round(value * 10) / 10;
            const rect = (element) => {
              const box = element.getBoundingClientRect();
              return {
                left: round(box.left), right: round(box.right),
                top: round(box.top), bottom: round(box.bottom),
                width: round(box.width), height: round(box.height),
              };
            };
            const controls = [...document.querySelectorAll("button, input, select, textarea")]
              .filter((element) => {
                const box = element.getBoundingClientRect();
                return box.width > 0 && box.height > 0;
              })
              .map((element) => ({
                id: element.id || element.tagName.toLowerCase(),
                rect: rect(element),
                overflow: element.scrollWidth > element.clientWidth + 1,
              }));
            const rows = [...document.querySelectorAll(".row")].map((element) => ({
              columns: getComputedStyle(element).gridTemplateColumns.trim().split(/\s+/).filter(Boolean).length,
              rect: rect(element),
            }));
            const overlaps = [];
            for (let first = 0; first < controls.length; first += 1) {
              for (let second = first + 1; second < controls.length; second += 1) {
                const a = controls[first].rect;
                const b = controls[second].rect;
                const overlapX = Math.min(a.right, b.right) - Math.max(a.left, b.left);
                const overlapY = Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top);
                if (overlapX > 1 && overlapY > 1) {
                  overlaps.push([controls[first].id, controls[second].id]);
                }
              }
            }
            return {
              innerWidth,
              scrollWidth: document.documentElement.scrollWidth,
              bodyScrollWidth: document.body.scrollWidth,
              main: rect(document.querySelector("main")),
              controls,
              rows,
              overlaps,
            };
          });
          const label = `视口 ${name} ${width}x${height}`;
          t.eq(probe.innerWidth, width, `${label} innerWidth`);
          t.check(probe.scrollWidth <= width && probe.bodyScrollWidth <= width,
            `响应式布局：${label} 出现横向滚动（document=${probe.scrollWidth}, body=${probe.bodyScrollWidth}, 视口=${width}）`);
          t.check(probe.main.left >= -1 && probe.main.right <= width + 1,
            `响应式布局：${label} main 超出视口（${short(probe.main)}）`);
          t.eq(probe.controls.length, 12, `${label} 可见交互控件数量`);
          const outOfView = probe.controls.filter((control) => (
            control.rect.left < -1 || control.rect.right > width + 1
          ));
          t.eq(outOfView.length, 0, `响应式布局：${label} 控件超出视口：${short(outOfView)}`);
          const clipped = probe.controls.filter((control) => control.overflow);
          t.eq(clipped.length, 0, `响应式布局：${label} 控件内容被裁剪：${short(clipped)}`);
          t.eq(probe.overlaps.length, 0, `响应式布局：${label} 控件重叠：${short(probe.overlaps)}`);
          t.eq(probe.rows.length, 2, `${label} .row 数量`);
          const expectedColumns = width <= 560 ? 1 : 2;
          for (let index = 0; index < probe.rows.length; index += 1) {
            t.eq(probe.rows[index].columns, expectedColumns,
              `响应式布局：${label} 第 ${index + 1} 行应为 ${expectedColumns} 列`);
          }
          if (expectedColumns === 1) {
            const fields = ["exprA", "exprB", "assign", "algebra", "netlist", "atpg-algebra"];
            const byId = new Map(probe.controls.map((control) => [control.id, control]));
            for (const id of fields) {
              const control = byId.get(id);
              t.check(!!control && control.rect.width >= width - 60,
                `响应式布局：${label} 手机单列下控件 ${id} 应占满内容宽度（实际 ${short(control?.rect)}）`);
            }
          }
          recorded.push({
            name,
            width,
            height,
            scrollWidth: probe.scrollWidth,
            columns: probe.rows.map((row) => row.columns),
            controls: probe.controls.length,
          });
        }
      } finally {
        await page.resetViewport();
      }
      t.record("responsiveLayout", { viewports: recorded });
      assertCleanPage(t, page, server, origin);
    }],

    ["visual-and-contrast", async (t) => {
      const math = visualMathSelfTest();
      t.check(math.ok, `视觉数学自检失败：${short(math.checks)}`);
      t.eq(math.cases, 6, "视觉数学自检用例数");
      const waitPaint = () => page.evaluate(
        () => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))),
      );
      const checkTextAudit = (label, audit) => {
        t.eq(audit.wasm, "ready", `${label} 页面 WASM 状态`);
        const visible = audit.texts.filter((item) => !item.disabled && item.kind !== "pseudo");
        const generated = audit.texts.filter((item) => !item.disabled && item.kind === "pseudo");
        t.check(visible.length >= 20, `视觉对比度：${label} 可审计文本过少（实际 ${visible.length}）`);
        let minimum = null;
        for (const item of [...visible, ...generated]) {
          t.check(item.ratio >= item.threshold,
            `视觉对比度：${label} ${item.target} “${item.text}” 对比度 ${item.ratio}:1 低于 ${item.threshold}:1（前景 ${item.fg}，背景 ${item.bg}）`);
          if (item.kind === "text" && (!minimum || item.ratio < minimum.ratio)) {
            minimum = {
              target: item.target, text: item.text, ratio: item.ratio, threshold: item.threshold,
            };
          }
        }
        return {
          visibleTexts: visible.length,
          generatedTexts: generated.length,
          minimum,
          placeholder: generated.find((item) => item.target === "#result::before") ?? null,
        };
      };
      await openReady(page, server);
      const recorded = { states: {}, pixels: {} };
      try {
        await page.setViewport(1280, 900);
        await waitPaint();
        const auditReady = await page.evaluate(pageVisualAudit);
        recorded.states.ready = checkTextAudit("就绪态", auditReady);
        t.eq(auditReady.mode, "ternary", "视觉状态：就绪态模式");
        const readyStyles = auditReady.styles;
        t.check(!!readyStyles["btn-eval"] && readyStyles["btn-eval"].opacity === 1,
          "视觉状态：就绪后求值按钮应为可用样式（opacity=1）");
        t.check(!!readyStyles["algebra"] && readyStyles["algebra"].opacity === 1,
          "视觉状态：可用三值语义下拉框应为可用样式（opacity=1）");
        t.check(readyStyles["tab3"].backgroundColor !== readyStyles["tab4"].backgroundColor,
          "视觉状态：选中的三值页签背景应与未选中不同");
        t.check(readyStyles["tab3"].color !== readyStyles["tab4"].color,
          "视觉状态：选中的三值页签文字色应与未选中不同");
        const placeholder = recorded.states.ready.placeholder;
        t.check(!!placeholder && placeholder.text === "运行一次看结果",
          `视觉对比度：应审计到空结果占位符（实际 ${short(placeholder)}）`);
        t.check(!!placeholder && placeholder.ratio >= 4.5,
          `视觉对比度：空结果占位符对比度不足（${short(placeholder)}）`);

        const desktopShot = await page.captureScreenshot();
        const desktopStats = analyzePng(desktopShot);
        t.eq(desktopStats.width, 1280, "渲染像素：桌面截图宽度");
        t.eq(desktopStats.height, 900, "渲染像素：桌面截图高度");
        t.check(desktopStats.distinctColors >= 32,
          `渲染像素：桌面截图颜色数过少（${desktopStats.distinctColors}），疑似未绘制`);
        t.check(desktopStats.stdLuminance >= 0.02,
          `渲染像素：桌面截图亮度标准差过低（${desktopStats.stdLuminance}），疑似空白`);
        t.check(desktopStats.brightFraction >= 0.004,
          `渲染像素：桌面截图亮像素占比过低（${desktopStats.brightFraction}），疑似文字未绘制`);
        recorded.pixels.desktop = desktopStats;

        await page.setViewport(375, 812);
        await waitPaint();
        const mobileShot = await page.captureScreenshot();
        const mobileStats = analyzePng(mobileShot);
        t.eq(mobileStats.width, 375, "渲染像素：手机截图宽度");
        t.eq(mobileStats.height, 812, "渲染像素：手机截图高度");
        t.check(mobileStats.distinctColors >= 32,
          `渲染像素：手机截图颜色数过少（${mobileStats.distinctColors}），疑似未绘制`);
        t.check(mobileStats.stdLuminance >= 0.02,
          `渲染像素：手机截图亮度标准差过低（${mobileStats.stdLuminance}），疑似空白`);
        t.check(mobileStats.brightFraction >= 0.008,
          `渲染像素：手机截图亮像素占比过低（${mobileStats.brightFraction}），疑似文字未绘制`);
        recorded.pixels.mobile = mobileStats;

        await page.setViewport(1280, 900);
        await waitPaint();
        const headRect = await page.evaluate(() => {
          const rect = document.querySelector(".out-head").getBoundingClientRect();
          return {
            x: Math.max(0, Math.floor(rect.left)),
            y: Math.max(0, Math.floor(rect.top)),
            width: Math.ceil(rect.width),
            height: Math.ceil(rect.height),
          };
        });
        t.check(headRect.width > 200 && headRect.height >= 24
          && headRect.x + headRect.width <= 1280 && headRect.y + headRect.height <= 900,
        `视觉状态：状态区应完整落在桌面视口内（${short(headRect)}）`);
        const clip = {
          x: headRect.x, y: headRect.y, width: headRect.width, height: headRect.height,
        };
        const okHeadShot = await page.captureScreenshot({ clip });

        await page.evaluate(() => {
          document.activeElement?.blur?.();
        });
        const focusOrder = [
          "tab3", "exprA", "exprB", "assign", "algebra",
          "btn-eval", "btn-table", "btn-equiv", "netlist", "atpg-algebra", "btn-atpg",
        ];
        const focusRecords = [];
        for (const expectedId of focusOrder) {
          await page.pressTab();
          const focus = await page.evaluate(pageFocusedControlAudit);
          t.eq(focus?.id, expectedId, "视觉焦点：Tab 聚焦顺序");
          t.check(focus?.outlineStyle !== "none" && focus?.outlineWidth >= 2,
            `视觉对比度：焦点控件 ${expectedId} 应有可见轮廓（实际 ${short(focus)}）`);
          t.check((focus?.ratio ?? 0) >= 3,
            `视觉对比度：焦点控件 ${expectedId} 轮廓对比度 ${focus?.ratio}:1 低于 3:1（${focus?.outlineColor} / ${focus?.adjacentBackground}）`);
          focusRecords.push({ id: expectedId, ratio: focus?.ratio, outlineColor: focus?.outlineColor });
        }
        recorded.focus = {
          controls: focusRecords.length,
          minimum: Math.min(...focusRecords.map((item) => item.ratio ?? 0)),
          records: focusRecords,
        };

        await page.fill("#exprA", "a &");
        await page.click("#btn-eval");
        await page.waitFor(
          () => document.getElementById("status")?.textContent?.startsWith("解析失败："),
          { description: "视觉审计：语法错误状态" },
        );
        await waitPaint();
        const auditError = await page.evaluate(pageVisualAudit);
        recorded.states.error = checkTextAudit("错误态", auditError);
        const errorStatus = auditError.texts.find((item) => item.target === "#status");
        t.check(!!errorStatus && errorStatus.ratio >= 4.5,
          `视觉对比度：错误态状态文本未通过审计（${short(errorStatus)}）`);
        t.check(auditError.styles["status"].color !== readyStyles["status"].color,
          "视觉状态：错误态状态颜色应与成功态不同");
        const badHeadShot = await page.captureScreenshot({ clip });
        const stateDiff = diffPng(okHeadShot, badHeadShot);
        t.eq(stateDiff.width, clip.width, "视觉状态：状态区裁剪宽度");
        t.eq(stateDiff.height, clip.height, "视觉状态：状态区裁剪高度");
        t.check(stateDiff.changed >= 100 && stateDiff.ratio >= 0.002,
          `视觉状态：成功态与错误态状态区截图像素差过少（${stateDiff.changed} 像素，占比 ${stateDiff.ratio}）`);
        recorded.pixels.stateDiff = stateDiff;

        await openReady(page, server);
        await page.setViewport(1280, 900);
        await waitPaint();
        await page.click("#tab4");
        await page.waitFor(() => document.body?.dataset.mode === "belnap", {
          description: "视觉审计：切到 Belnap 模式",
        });
        await waitPaint();
        const auditBelnap = await page.evaluate(pageVisualAudit);
        recorded.states.belnap = checkTextAudit("Belnap 态", auditBelnap);
        const belnapStyles = auditBelnap.styles;
        t.eq(belnapStyles["algebra"].disabled, true, "视觉状态：Belnap 模式禁用三值语义下拉框");
        t.check(belnapStyles["algebra"].opacity < 0.9,
          `视觉状态：禁用的三值语义下拉框应视觉变淡（opacity=${belnapStyles["algebra"].opacity}）`);
        t.eq(belnapStyles["algebra"].cursor, "not-allowed", "视觉状态：禁用的三值语义下拉框光标");
        t.check(belnapStyles["atpg-algebra"].opacity === 1 && belnapStyles["atpg-algebra"].cursor === "default",
          `视觉状态：网表语义下拉框应保持可用样式（${short(belnapStyles["atpg-algebra"])}）`);
        t.check(belnapStyles["tab4"].backgroundColor !== belnapStyles["tab3"].backgroundColor,
          "视觉状态：Belnap 选中页签背景应与未选中不同");
        recorded.disabledAffordance = {
          opacity: belnapStyles["algebra"].opacity, cursor: belnapStyles["algebra"].cursor,
        };
      } finally {
        await page.resetViewport();
      }
      t.record("visual", { mathCases: math.cases, ...recorded });
      assertCleanPage(t, page, server, origin);
    }],

    ["text-spacing-reflow", async (t) => {
      await openReady(page, server);
      const spacingAudit = () => page.evaluate(() => {
        const round = (value) => Math.round(value * 10) / 10;
        const rect = (element) => {
          const box = element.getBoundingClientRect();
          return {
            left: round(box.left), right: round(box.right),
            top: round(box.top), bottom: round(box.bottom),
            width: round(box.width), height: round(box.height),
          };
        };
        const visible = (element) => {
          const style = getComputedStyle(element);
          const box = element.getBoundingClientRect();
          return style.display !== "none" && style.visibility !== "hidden" && box.width > 0 && box.height > 0;
        };
        const describe = (element) => element.id
          ? `#${element.id}`
          : `${element.tagName.toLowerCase()}${element.className ? `.${String(element.className).split(/\s+/)[0]}` : ""}`;
        const clipped = [];
        for (const element of document.querySelectorAll("main *")) {
          if (element.closest("pre, option, select, textarea")) continue;
          if (!visible(element)) continue;
          const ownText = [...element.childNodes].some((node) => node.nodeType === 3 && node.textContent.trim());
          if (!ownText) continue;
          const style = getComputedStyle(element);
          let reason = null;
          if (["hidden", "clip"].includes(style.overflowX) && element.scrollWidth > element.clientWidth + 1) {
            reason = "own-x";
          }
          if (["hidden", "clip"].includes(style.overflowY) && element.scrollHeight > element.clientHeight + 1) {
            reason = "own-y";
          }
          if (!reason) {
            const box = element.getBoundingClientRect();
            let ancestor = element.parentElement;
            while (ancestor && ancestor !== document.body) {
              const parentStyle = getComputedStyle(ancestor);
              const clips = ["hidden", "clip"].includes(parentStyle.overflowX)
                || ["hidden", "clip"].includes(parentStyle.overflowY);
              if (clips) {
                const parentBox = ancestor.getBoundingClientRect();
                if (box.left < parentBox.left - 1 || box.right > parentBox.right + 1
                  || box.top < parentBox.top - 1 || box.bottom > parentBox.bottom + 1) {
                  reason = `ancestor:${describe(ancestor)}`;
                  break;
                }
              }
              if (["auto", "scroll"].includes(parentStyle.overflowY)
                || ["auto", "scroll"].includes(parentStyle.overflowX)) break;
              ancestor = ancestor.parentElement;
            }
          }
          if (reason) {
            clipped.push({
              target: describe(element),
              text: element.textContent.trim().slice(0, 40),
              reason,
            });
          }
        }
        const controls = [...document.querySelectorAll("button, input, select, textarea")]
          .filter(visible)
          .map((element) => ({ id: element.id || element.tagName.toLowerCase(), rect: rect(element) }));
        const overlaps = [];
        for (let first = 0; first < controls.length; first += 1) {
          for (let second = first + 1; second < controls.length; second += 1) {
            const a = controls[first].rect;
            const b = controls[second].rect;
            const overlapX = Math.min(a.right, b.right) - Math.max(a.left, b.left);
            const overlapY = Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top);
            if (overlapX > 1 && overlapY > 1) overlaps.push([controls[first].id, controls[second].id]);
          }
        }
        const status = document.getElementById("status");
        const meta = document.getElementById("meta");
        const head = document.querySelector(".out-head");
        const statusBox = status.getBoundingClientRect();
        const metaBox = meta.getBoundingClientRect();
        const headBox = head.getBoundingClientRect();
        const inside = (child, parent) => (
          child.left >= parent.left - 1 && child.right <= parent.right + 1
          && child.top >= parent.top - 1 && child.bottom <= parent.bottom + 1
        );
        return {
          innerWidth,
          documentWidth: document.documentElement.scrollWidth,
          bodyWidth: document.body.scrollWidth,
          controls,
          overlaps,
          clipped,
          statusMetaOverlap: (
            Math.min(statusBox.right, metaBox.right) - Math.max(statusBox.left, metaBox.left) > 1
            && Math.min(statusBox.bottom, metaBox.bottom) - Math.max(statusBox.top, metaBox.top) > 1
          ),
          statusInsideHead: inside(statusBox, headBox),
          metaInsideHead: inside(metaBox, headBox),
        };
      });
      const auditState = async (label, width) => {
        await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
        const audit = await spacingAudit();
        t.eq(audit.innerWidth, width, `文本间距：${label} innerWidth`);
        t.check(audit.documentWidth <= width && audit.bodyWidth <= width,
          `文本间距：${label} 页面出现横向滚动（document=${audit.documentWidth}, body=${audit.bodyWidth}, 视口=${width}）`);
        t.eq(audit.controls.length, 12, `文本间距：${label} 可见交互控件数量`);
        const outOfView = audit.controls.filter((control) => (
          control.rect.left < -1 || control.rect.right > width + 1
        ));
        t.eq(outOfView.length, 0, `文本间距：${label} 控件超出视口：${short(outOfView)}`);
        t.eq(audit.overlaps.length, 0, `文本间距：${label} 控件重叠：${short(audit.overlaps)}`);
        t.eq(audit.clipped.length, 0, `文本间距：${label} 文本被裁剪：${short(audit.clipped)}`);
        t.eq(audit.statusMetaOverlap, false, `文本间距：${label} 状态与 meta 重叠`);
        t.check(audit.statusInsideHead && audit.metaInsideHead, `文本间距：${label} 状态栏文本超出容器`);
        return audit;
      };
      try {
        await page.setViewport(320, 640);
        await page.evaluate(() => {
          const style = document.createElement("style");
          style.id = "wcag-text-spacing";
          style.textContent = "* { line-height: 1.5 !important; letter-spacing: 0.12em !important; word-spacing: 0.16em !important; } p { margin-bottom: 2em !important; }";
          document.head.appendChild(style);
        });
        await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
        const computed = await page.evaluate(() => ({
          letterSpacing: getComputedStyle(document.body).letterSpacing,
          lineHeight: getComputedStyle(document.body).lineHeight,
          wordSpacing: getComputedStyle(document.body).wordSpacing,
          ledeMargin: getComputedStyle(document.querySelector(".lede")).marginBottom,
        }));
        t.eq(computed.letterSpacing, "1.8px", "文本间距：WCAG 字距覆盖生效");
        t.eq(computed.lineHeight, "22.5px", "文本间距：WCAG 行高覆盖生效");
        t.eq(computed.wordSpacing, "2.4px", "文本间距：WCAG 词距覆盖生效");
        t.eq(computed.ledeMargin, "28px", "文本间距：段落段后距覆盖生效");

        const ready = await auditState("320 就绪", 320);
        await page.click("#btn-atpg");
        await page.waitFor(() => document.getElementById("status")?.textContent === "ATPG 完成", {
          description: "文本间距：ATPG 完成",
        });
        const atpg = await auditState("320 ATPG 长状态栏", 320);
        await page.fill("#assign", "a=THIS_IS_A_LONG_INVALID_ASSIGNMENT_VALUE_FOR_TEXT_SPACING");
        await page.click("#btn-eval");
        await page.waitFor(() => document.getElementById("status")?.className === "bad", {
          description: "文本间距：触发错误长文案",
        });
        const error = await auditState("320 错误长文案", 320);

        await page.setViewport(1280, 900);
        const desktop = await auditState("1280 错误长文案", 1280);
        await page.click("#tab4");
        await page.waitFor(() => document.body?.dataset.mode === "belnap", {
          description: "文本间距：切换 Belnap",
        });
        await page.click("#btn-eval");
        await page.waitFor(() => (
          document.getElementById("status")?.textContent === "求值完成"
          && document.getElementById("meta")?.textContent === "belnap"
          && document.getElementById("result")?.textContent === "a & b\n  = F"
        ), { description: "文本间距：Belnap 求值完成" });
        await page.setViewport(375, 812);
        const mobile = await auditState("375 Belnap", 375);
        t.record("textSpacing", {
          injected: { letterSpacing: computed.letterSpacing, lineHeight: computed.lineHeight, wordSpacing: computed.wordSpacing, paragraphMargin: computed.ledeMargin },
          states: [
            { label: "320 就绪", controls: ready.controls.length, clipped: ready.clipped.length },
            { label: "320 ATPG", controls: atpg.controls.length, clipped: atpg.clipped.length },
            { label: "320 错误", controls: error.controls.length, clipped: error.clipped.length },
            { label: "1280 错误", controls: desktop.controls.length, clipped: desktop.clipped.length },
            { label: "375 Belnap", controls: mobile.controls.length, clipped: mobile.clipped.length },
          ],
        });
      } finally {
        await page.resetViewport();
      }
      assertCleanPage(t, page, server, origin);
    }],

    ["untrusted-content", async (t) => {
      await openReady(page, server);
      const before = await page.snapshot();
      const domAudit = () => page.evaluate(() => ({
        status: document.getElementById("status").textContent,
        statusHtml: document.getElementById("status").innerHTML,
        statusChildren: document.getElementById("status").childElementCount,
        result: document.getElementById("result").textContent,
        resultChildren: document.getElementById("result").childElementCount,
        statusClass: document.getElementById("status").className,
        mainInjected: document.querySelectorAll("main img, main svg, main script, main iframe, main object, main embed").length,
        xss: window.__xss ?? null,
      }));
      const attack = async ({ label, target, value, button, reflected, encoded }) => {
        await page.fill(`#${target}`, value);
        const seq = await page.evaluate(() => document.body.dataset.seq);
        await page.click(button);
        await page.waitFor((previous) => document.body.dataset.seq !== previous, {
          description: `未受信内容：${label} 操作完成`,
          args: [seq],
        });
        const audit = await domAudit();
        t.eq(audit.statusClass, "bad", `未受信内容：${label} 错误状态样式`);
        t.includes(audit.status, reflected, `未受信内容：${label} 原文应作为文本显示`);
        t.check(!audit.statusHtml.includes(reflected), `未受信内容：${label} status innerHTML 不应含未转义标记`);
        t.includes(audit.statusHtml, encoded, `未受信内容：${label} status innerHTML 应含转义实体`);
        t.eq(audit.statusChildren, 0, `未受信内容：${label} status 不应插入子元素`);
        t.eq(audit.resultChildren, 0, `未受信内容：${label} result 不应插入子元素`);
        t.eq(audit.result, before.result, `未受信内容：${label} 错误不应覆盖旧结果`);
        t.eq(audit.mainInjected, 0, `未受信内容：${label} main 内不应出现注入元素`);
        t.eq(audit.xss, null, `未受信内容：${label} 不应执行注入脚本`);
        t.eq(page.exceptions.length, 0, `未受信内容：${label} 不应有未捕获异常：${short(page.exceptions)}`);
      };

      await attack({
        label: "赋值里的 img 载荷",
        target: "assign",
        value: 'a=<img src= onerror=window.__xss=1>',
        button: "#btn-eval",
        reflected: "<img src= onerror=window.__xss=1>",
        encoded: "&lt;img src= onerror=window.__xss=1&gt;",
      });
      await attack({
        label: "网表里的 script 载荷",
        target: "netlist",
        value: 'input a\noutput y\n<script>window.__xss=2</script>',
        button: "#btn-atpg",
        reflected: "<script>window.__xss=2</script>",
        encoded: "&lt;script&gt;window.__xss=2&lt;/script&gt;",
      });
      await attack({
        label: "赋值里的实体载荷",
        target: "assign",
        value: 'a=&lt;img src=x onerror="window.__xss=3"&gt;',
        button: "#btn-eval",
        reflected: "&lt;img src=x",
        encoded: "&amp;lt;img src=x",
      });

      await page.fill("#assign", "a=1,b=0,c=0");
      const seq = await page.evaluate(() => document.body.dataset.seq);
      await page.click("#btn-eval");
      await page.waitFor((previous) => (
        document.body.dataset.seq !== previous
        && document.getElementById("status")?.textContent === "求值完成"
        && document.getElementById("result")?.textContent === "a & (b | c)\n  = 0"
      ), { description: "未受信内容：合法输入恢复求值", args: [seq] });
      const recovered = await domAudit();
      t.eq(recovered.statusClass, "ok", "未受信内容：恢复后状态样式");
      t.eq(recovered.statusChildren, 0, "未受信内容：恢复后 status 无子元素");
      t.eq(recovered.resultChildren, 0, "未受信内容：恢复后 result 无子元素");
      t.eq(recovered.mainInjected, 0, "未受信内容：恢复后 main 无注入元素");
      t.eq(recovered.xss, null, "未受信内容：恢复后仍无脚本执行");
      t.record("untrustedContent", {
        attacks: 3,
        reflectedAsText: 3,
        injectedNodes: recovered.mainInjected,
        scriptExecuted: recovered.xss !== null,
        recoveryResult: recovered.result,
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["ime-composition-guard", async (t) => {
      await openReady(page, server);
      await page.evaluate(() => {
        window.__ime = { starts: 0, updates: 0, ends: 0, composing: false, field: null, keydowns: [] };
        for (const element of document.querySelectorAll("input, textarea")) {
          element.addEventListener("compositionstart", () => {
            window.__ime.starts += 1;
            window.__ime.composing = true;
            window.__ime.field = element.id;
          });
          element.addEventListener("compositionupdate", () => {
            window.__ime.updates += 1;
          });
          element.addEventListener("compositionend", () => {
            window.__ime.ends += 1;
            window.__ime.composing = false;
          });
        }
        document.addEventListener("keydown", (event) => {
          if (event.key === "Enter") {
            window.__ime.keydowns.push({
              key: event.key,
              isComposing: !!event.isComposing,
              ctrlKey: !!event.ctrlKey,
              target: event.target?.id || null,
            });
          }
        }, true);
      });
      const baseline = await page.snapshot();
      const fields = [
        { id: "exprA", text: "a | b", original: baseline.exprA },
        { id: "exprB", text: "b", original: baseline.exprB },
        { id: "assign", text: "a=1,b=0", original: baseline.assign },
        { id: "netlist", text: "input a", original: baseline.netlist },
      ];
      let blockedKeydowns = 0;
      for (const [index, field] of fields.entries()) {
        const prefix = `输入法：${field.id}`;
        await page.evaluate((id) => {
          const element = document.getElementById(id);
          element.focus();
          element.select();
          window.__ime.keydowns.length = 0;
        }, field.id);
        await page.cdp.send("Input.imeSetComposition", {
          text: field.text,
          selectionStart: field.text.length,
          selectionEnd: field.text.length,
        });
        const composing = await page.evaluate(({ id, text }) => ({
          activeId: document.activeElement?.id || null,
          value: document.getElementById(id).value,
          starts: window.__ime.starts,
          ends: window.__ime.ends,
          composing: window.__ime.composing,
          field: window.__ime.field,
        }), { id: field.id, text: field.text });
        t.eq(composing.activeId, field.id, `${prefix} 组合输入焦点应留在当前输入框`);
        t.eq(composing.value, field.text, `${prefix} 组合输入中间文本应写入当前输入框`);
        t.eq(composing.starts, index + 1, `${prefix} 应触发真实 compositionstart`);
        t.eq(composing.ends, index, `${prefix} 组合期间不应提前触发 compositionend`);
        t.eq(composing.composing, true, `${prefix} 组合状态应为 active`);
        t.eq(composing.field, field.id, `${prefix} 组合事件来源字段`);

        await page.pressCtrlEnter();
        await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
        const during = await page.snapshot();
        const ime = await page.evaluate(() => ({
          starts: window.__ime.starts,
          ends: window.__ime.ends,
          composing: window.__ime.composing,
          keydowns: [...window.__ime.keydowns],
          activeId: document.activeElement?.id || null,
          activeValue: document.getElementById(window.__ime.field)?.value ?? null,
        }));
        t.eq(during.seq, baseline.seq, `${prefix} 组合期间 Ctrl+Enter 不应推进 data-seq`);
        t.eq(during.status, baseline.status, `${prefix} 组合期间 Ctrl+Enter 不应改写状态`);
        t.eq(during.meta, baseline.meta, `${prefix} 组合期间 Ctrl+Enter 不应改写 meta`);
        t.eq(during.result, baseline.result, `${prefix} 组合期间 Ctrl+Enter 不应覆盖旧结果`);
        t.eq(ime.keydowns.length >= 1, true, `${prefix} 应记录到 Ctrl+Enter 的 keydown`);
        t.eq(ime.keydowns.every((entry) => entry.key === "Enter" && entry.isComposing && entry.ctrlKey), true,
          `${prefix} 组合期间 keydown 应带真实 isComposing 标记：${short(ime.keydowns)}`);
        t.eq(ime.activeId, field.id, `${prefix} 组合期间 Ctrl+Enter 后焦点应留在当前输入框`);
        t.eq(ime.activeValue, field.text, `${prefix} 组合期间 Ctrl+Enter 不应提交或清空组合文本`);
        t.eq(ime.composing, true, `${prefix} 组合期间 Ctrl+Enter 不应结束当前组合`);
        t.eq(ime.starts, index + 1, `${prefix} 组合期间不应重新开始组合`);
        t.eq(ime.ends, index, `${prefix} 组合期间不应触发 compositionend`);
        blockedKeydowns += ime.keydowns.filter((entry) => entry.isComposing && entry.ctrlKey).length;

        await page.cdp.send("Input.imeSetComposition", { text: "", selectionStart: 0, selectionEnd: 0 });
        const ended = await page.evaluate((id) => ({
          composing: window.__ime.composing,
          ends: window.__ime.ends,
          value: document.getElementById(id).value,
        }), field.id);
        t.eq(ended.composing, false, `${prefix} 取消组合后应触发 compositionend`);
        t.eq(ended.ends, index + 1, `${prefix} compositionend 次数`);
        await page.fill(`#${field.id}`, field.original);
        t.eq(await page.evaluate((id) => document.getElementById(id).value, field.id), field.original,
          `${prefix} 取消组合后应可恢复原值`);
      }

      const restored = await page.snapshot();
      t.eq(restored.seq, baseline.seq, "输入法：恢复字段后 data-seq 应保持不变");
      t.eq(restored.status, baseline.status, "输入法：恢复字段后状态应保持不变");
      t.eq(restored.meta, baseline.meta, "输入法：恢复字段后 meta 应保持不变");
      t.eq(restored.result, baseline.result, "输入法：恢复字段后结果应保持不变");
      t.eq(restored.exprA, baseline.exprA, "输入法：exprA 应恢复原值");
      t.eq(restored.exprB, baseline.exprB, "输入法：exprB 应恢复原值");
      t.eq(restored.assign, baseline.assign, "输入法：assign 应恢复原值");
      t.eq(restored.netlist, baseline.netlist, "输入法：netlist 应恢复原值");

      await page.fill("#exprA", "a | b");
      const seqBefore = (await page.snapshot()).seq;
      await page.pressCtrlEnter();
      await page.waitFor((previous) => (
        document.body.dataset.seq !== previous
        && document.getElementById("status")?.textContent === "求值完成"
        && document.getElementById("result")?.textContent === "a | b\n  = 1"
      ), { description: "输入法：组合结束后 Ctrl+Enter 正常求值", args: [seqBefore] });
      const after = await page.snapshot();
      t.eq(after.status, "求值完成", "输入法：组合结束后 Ctrl+Enter 正常求值状态");
      t.eq(after.meta, "kleene", "输入法：组合结束后 Ctrl+Enter 正常求值 meta");
      t.eq(after.result, "a | b\n  = 1", "输入法：组合结束后 Ctrl+Enter 正常求值结果");
      t.eq(after.exprA, "a | b", "输入法：组合结束后表达式应保留");
      t.eq(Number(after.seq), Number(seqBefore) + 1, "输入法：组合结束后一次 Ctrl+Enter 只推进一次 data-seq");
      t.record("imeComposition", {
        fields: fields.map((field) => field.id),
        compositionStarts: 4,
        compositionEnds: 4,
        blockedKeydowns,
        seqBeforeNormalShortcut: seqBefore,
        normalShortcutResult: after.result,
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["print-media-readability", async (t) => {
      await openReady(page, server);
      let readyStats;
      let readyAudit;
      let errorAudit;
      let errorStatus;
      let longResult;
      let pdfBytes;
      let readyMin;
      try {
        await page.setViewport(794, 1123);
        await page.cdp.send("Emulation.setEmulatedMedia", { media: "print" });
        await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
        const media = await page.evaluate(() => ({
          print: matchMedia("print").matches,
          screen: matchMedia("screen").matches,
        }));
        t.eq(media.print, true, "打印媒体：print 媒体查询应命中");
        t.eq(media.screen, false, "打印媒体：screen 媒体查询不应命中");
        const colors = await page.evaluate(() => {
          const read = (selector) => {
            const element = document.querySelector(selector);
            const style = getComputedStyle(element);
            return {
              color: style.color,
              background: style.backgroundColor,
              border: style.borderTopColor,
            };
          };
          return {
            body: read("body"),
            out: read(".out"),
            pre: read("#result"),
            input: read("#assign"),
            tabSelected: read("#tab3"),
            tabUnselected: read("#tab4"),
            button: read("#btn-table"),
            buttonPrimary: read("#btn-eval"),
            status: read("#status"),
          };
        });
        t.eq(colors.body.color, "rgb(17, 17, 17)", "打印媒体：body 文字应为深色");
        t.eq(colors.body.background, "rgb(255, 255, 255)", "打印媒体：body 背景应为白底");
        t.eq(colors.out.background, "rgb(255, 255, 255)", "打印媒体：输出区背景应为白底");
        t.eq(colors.pre.color, "rgb(17, 17, 17)", "打印媒体：输出正文应为深色");
        t.eq(colors.input.background, "rgb(255, 255, 255)", "打印媒体：输入框背景应为白底");
        t.eq(colors.input.color, "rgb(17, 17, 17)", "打印媒体：输入框文字应为深色");
        t.eq(colors.button.background, "rgb(255, 255, 255)", "打印媒体：按钮背景应为白底");
        t.eq(colors.button.color, "rgb(17, 17, 17)", "打印媒体：按钮文字应为深色");
        t.eq(colors.buttonPrimary.background, "rgb(255, 255, 255)", "打印媒体：主按钮背景应为白底");
        t.eq(colors.buttonPrimary.color, "rgb(107, 78, 0)", "打印媒体：主按钮文字应为深色强调色");
        t.check(
          colors.tabSelected.color !== colors.tabUnselected.color
          || colors.tabSelected.background !== colors.tabUnselected.background,
          "打印媒体：选中与未选中页签应可区分",
        );

        readyAudit = await page.evaluate(pageVisualAudit);
        const readyBad = readyAudit.texts.filter((item) => item.ratio < item.threshold);
        t.check(readyAudit.texts.length >= 20, `打印媒体：就绪态可读文本数量异常（${readyAudit.texts.length}）`);
        t.eq(readyBad.length, 0, `打印媒体：就绪态文本对比度不足：${short(readyBad)}`);
        readyMin = Math.min(...readyAudit.texts.map((item) => item.ratio));
        t.check(readyMin >= 4.5, `打印媒体：就绪态最低对比度应 ≥ 4.5（实际 ${readyMin}）`);

        const readyShot = await page.captureScreenshot();
        readyStats = analyzePng(readyShot);
        t.check(readyStats.width === 794 && readyStats.height === 1123,
          `打印媒体：A4 视口截图尺寸异常（${readyStats.width}x${readyStats.height}）`);
        t.check(readyStats.meanLuminance >= 0.8,
          `打印媒体：打印截图平均亮度应接近白底（${readyStats.meanLuminance}）`);
        t.check(readyStats.brightFraction >= 0.7,
          `打印媒体：打印截图亮像素占比应高（${readyStats.brightFraction}）`);
        t.check(readyStats.stdLuminance >= 0.02,
          `打印媒体：打印截图应有可读文字像素差（${readyStats.stdLuminance}）`);
        t.check(readyStats.distinctColors >= 8,
          `打印媒体：打印截图颜色数过少（${readyStats.distinctColors}）`);

        const pdf = await page.cdp.send("Page.printToPDF", { printBackground: false, preferCSSPageSize: true });
        pdfBytes = Buffer.from(pdf.data || "", "base64");
        t.check(pdfBytes.length > 2000 && pdfBytes.subarray(0, 5).toString("latin1") === "%PDF-",
          `打印媒体：printToPDF 应生成有效 PDF（${pdfBytes.length} 字节）`);

        await page.fill("#assign", "a=THIS_IS_A_LONG_INVALID_ASSIGNMENT_VALUE_FOR_PRINT");
        await page.click("#btn-eval");
        await page.waitFor(() => document.getElementById("status")?.className === "bad", {
          description: "打印媒体：错误态",
        });
        await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
        errorAudit = await page.evaluate(pageVisualAudit);
        errorStatus = errorAudit.texts.find((item) => item.target === "#status");
        t.check(!!errorStatus && errorStatus.ratio >= 4.5,
          `打印媒体：错误态状态文本对比度不足（${short(errorStatus)}）`);
        const errorBad = errorAudit.texts.filter((item) => item.ratio < item.threshold);
        t.eq(errorBad.length, 0, `打印媒体：错误态文本对比度不足：${short(errorBad)}`);
        const errorOverflow = await page.evaluate(() => ({
          doc: document.documentElement.scrollWidth,
          body: document.body.scrollWidth,
          innerWidth,
        }));
        t.check(
          errorOverflow.doc <= errorOverflow.innerWidth && errorOverflow.body <= errorOverflow.innerWidth,
          `打印媒体：错误态在 A4 宽度出现横向溢出（${short(errorOverflow)}）`,
        );

        await page.fill("#assign", "a=1,b=X,c=0");
        await page.fill("#exprA", `a${"|a".repeat(120)}`);
        await page.click("#btn-eval");
        await page.waitFor(() => (
          document.getElementById("status")?.textContent === "求值完成"
          && (document.getElementById("result")?.textContent.length ?? 0) > 240
        ), { description: "打印媒体：长结果求值" });
        await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
        longResult = await page.evaluate(() => {
          const pre = document.getElementById("result");
          return {
            scrollWidth: pre.scrollWidth,
            clientWidth: pre.clientWidth,
            length: pre.textContent.length,
            docWidth: document.documentElement.scrollWidth,
            innerWidth,
          };
        });
        t.check(longResult.length > 240, `打印媒体：长结果未渲染（${longResult.length} 字符）`);
        t.check(longResult.scrollWidth <= longResult.clientWidth + 1,
          `打印媒体：长结果未在打印宽度内换行（scroll=${longResult.scrollWidth}, client=${longResult.clientWidth}）`);
        t.check(longResult.docWidth <= longResult.innerWidth,
          `打印媒体：长结果导致页面横向溢出（doc=${longResult.docWidth}, viewport=${longResult.innerWidth}）`);
        t.record("printMedia", {
          viewport: "794x1123",
          readyTexts: readyAudit.texts.length,
          readyMinContrast: readyMin,
          meanLuminance: readyStats.meanLuminance,
          brightFraction: readyStats.brightFraction,
          stdLuminance: readyStats.stdLuminance,
          distinctColors: readyStats.distinctColors,
          errorMinContrast: Math.min(...errorAudit.texts.map((item) => item.ratio)),
          errorStatusContrast: errorStatus?.ratio ?? null,
          longResult: {
            length: longResult.length,
            scrollWidth: longResult.scrollWidth,
            clientWidth: longResult.clientWidth,
          },
          pdfBytes: pdfBytes.length,
        });
      } finally {
        await page.cdp.send("Emulation.setEmulatedMedia", {});
        await page.resetViewport();
      }
      const restored = await page.evaluate(() => ({
        print: matchMedia("print").matches,
        bodyBg: getComputedStyle(document.body).backgroundColor,
        bodyColor: getComputedStyle(document.body).color,
      }));
      t.eq(restored.print, false, "打印媒体：重置后退出打印媒体");
      t.eq(restored.bodyBg, "rgb(11, 13, 16)", "打印媒体：重置后恢复屏幕深色背景");
      t.eq(restored.bodyColor, "rgb(231, 233, 236)", "打印媒体：重置后恢复屏幕浅色文字");
      assertCleanPage(t, page, server, origin);
    }],

    ["forced-colors-readability", async (t) => {
      const held = await startStaticServer({ rootDir: siteDir, holdWasm: true });
      let loadingStyles;
      let readyStyles;
      let readyAudit;
      let errorAudit;
      let errorStatusStyle;
      let tabDiff;
      let focusDiff;
      let focusInfo;
      const raf2 = () => page.evaluate(() => new Promise((resolve) => {
        requestAnimationFrame(() => requestAnimationFrame(resolve));
      }));
      const tabClip = async () => page.evaluate(() => {
        const rects = [...document.querySelectorAll(".tab")].map((element) => element.getBoundingClientRect());
        const left = Math.min(...rects.map((rect) => rect.left));
        const top = Math.min(...rects.map((rect) => rect.top));
        const right = Math.max(...rects.map((rect) => rect.right));
        const bottom = Math.max(...rects.map((rect) => rect.bottom));
        return {
          x: Math.floor(left - 6),
          y: Math.floor(top - 6),
          width: Math.ceil(right - left + 12),
          height: Math.ceil(bottom - top + 12),
        };
      });
      try {
        await page.cdp.send("Emulation.setEmulatedMedia", {
          features: [{ name: "forced-colors", value: "active" }],
        });
        let navigationError = null;
        const navigation = page.goto(held.url).catch((error) => {
          navigationError = error;
        });
        await held.wasmRequested;
        await page.waitFor(() => document.body?.dataset.wasm === "loading", {
          description: "高对比度：进入 WASM 加载中",
        });
        await raf2();
        loadingStyles = await page.evaluate(() => {
          const readDisabled = (id) => {
            const element = document.getElementById(id);
            const style = getComputedStyle(element);
            return {
              id,
              disabled: !!element.disabled,
              opacity: Number(style.opacity),
              borderStyle: style.borderTopStyle,
              color: style.color,
              background: style.backgroundColor,
            };
          };
          return {
            active: matchMedia("(forced-colors: active)").matches,
            buttons: ["btn-eval", "btn-table", "btn-equiv", "btn-atpg"].map(readDisabled),
            selects: ["algebra", "atpg-algebra"].map(readDisabled),
          };
        });
        t.eq(loadingStyles.active, true, "高对比度：forced-colors: active 媒体查询应命中");
        t.check(
          loadingStyles.buttons.every((item) => item.disabled && item.opacity === 1 && item.borderStyle === "dashed"),
          `高对比度：加载中禁用按钮应使用虚线边框且不以透明度弱化：${short(loadingStyles.buttons)}`,
        );

        held.releaseWasm();
        await navigation;
        t.eq(navigationError, null, `高对比度：放开响应后导航应完成：${short(navigationError?.message || "")}`);
        await page.waitFor(() => (
          document.body?.dataset.wasm === "ready"
          && document.getElementById("status")?.textContent === "求值完成"
        ), { description: "高对比度：放开响应后进入就绪并完成首次求值", timeoutMs: 10000 });
        await raf2();
        readyStyles = await page.evaluate(() => {
          const read = (selector) => {
            const element = document.querySelector(selector);
            const style = getComputedStyle(element);
            return {
              color: style.color,
              background: style.backgroundColor,
              borderColor: style.borderTopColor,
              borderStyle: style.borderTopStyle,
              borderWidth: style.borderTopWidth,
              fontWeight: style.fontWeight,
              textDecorationLine: style.textDecorationLine,
              opacity: Number(style.opacity),
            };
          };
          return {
            active: matchMedia("(forced-colors: active)").matches,
            body: read("body"),
            tabSelected: read("#tab3"),
            tabUnselected: read("#tab4"),
            input: read("#assign"),
            button: read("#btn-table"),
            buttonPrimary: read("#btn-eval"),
            status: read("#status"),
            out: read(".out"),
            docWidth: document.documentElement.scrollWidth,
            innerWidth,
          };
        });
        const colorContrast = (style) => {
          const foreground = parseCssColor(style.color);
          const background = parseCssColor(style.background);
          if (!foreground || !background || background.a < 1) return 0;
          return contrastRatio(foreground, background);
        };
        const bodyContrast = colorContrast(readyStyles.body);
        const selectedTabContrast = colorContrast(readyStyles.tabSelected);
        const unselectedTabContrast = colorContrast(readyStyles.tabUnselected);
        const inputContrast = colorContrast(readyStyles.input);
        const buttonContrast = colorContrast(readyStyles.button);
        const primaryContrast = colorContrast(readyStyles.buttonPrimary);
        const meets = (ratio, threshold) => +ratio.toFixed(2) >= threshold;
        t.eq(readyStyles.active, true, "高对比度：就绪态仍处于强制颜色模式");
        t.check(meets(bodyContrast, 7), `高对比度：body 文本对比度应 ≥ 7（实际 ${bodyContrast.toFixed(2)}）`);
        t.check(meets(selectedTabContrast, 4.5),
          `高对比度：选中页签文本对比度应 ≥ 4.5（实际 ${selectedTabContrast.toFixed(2)}）`);
        t.check(meets(unselectedTabContrast, 4.5),
          `高对比度：未选中页签文本对比度应 ≥ 4.5（实际 ${unselectedTabContrast.toFixed(2)}）`);
        t.eq(readyStyles.tabSelected.fontWeight, "700", "高对比度：选中页签应有粗体非颜色线索");
        t.check(
          readyStyles.tabSelected.borderStyle === "solid" && parseFloat(readyStyles.tabSelected.borderWidth) >= 2,
          `高对比度：选中页签应有 ≥2px 实线边框非颜色线索：${short(readyStyles.tabSelected)}`,
        );
        t.check(readyStyles.tabSelected.textDecorationLine.includes("underline"),
          `高对比度：选中页签应有下划线非颜色线索（${readyStyles.tabSelected.textDecorationLine}）`);
        t.eq(readyStyles.tabUnselected.fontWeight, "400", "高对比度：未选中页签不应与选中态同样加粗");
        t.check(
          readyStyles.tabUnselected.borderStyle === "solid"
          && parseFloat(readyStyles.tabUnselected.borderWidth) < parseFloat(readyStyles.tabSelected.borderWidth)
          && !readyStyles.tabUnselected.textDecorationLine.includes("underline"),
          `高对比度：未选中页签应与选中态在边框宽度/下划线上可区分：${short(readyStyles.tabUnselected)}`,
        );
        t.check(meets(inputContrast, 4.5), `高对比度：输入框文本对比度应 ≥ 4.5（实际 ${inputContrast.toFixed(2)}）`);
        t.eq(readyStyles.input.borderStyle, "solid", "高对比度：输入框边框应为实线");
        t.check(meets(buttonContrast, 4.5), `高对比度：按钮文本对比度应 ≥ 4.5（实际 ${buttonContrast.toFixed(2)}）`);
        t.eq(readyStyles.button.borderStyle, "solid", "高对比度：启用按钮边框应为实线");
        t.eq(readyStyles.button.opacity, 1, "高对比度：启用按钮不应被透明度弱化");
        t.check(meets(primaryContrast, 4.5),
          `高对比度：主按钮文本对比度应 ≥ 4.5（实际 ${primaryContrast.toFixed(2)}）`);
        t.eq(readyStyles.status.fontWeight, "600", "高对比度：成功状态应有字重线索");
        t.check(readyStyles.docWidth <= readyStyles.innerWidth,
          `高对比度：强制颜色模式出现横向溢出（doc=${readyStyles.docWidth}, viewport=${readyStyles.innerWidth}）`);

        readyAudit = await page.evaluate(pageVisualAudit);
        const readyBad = readyAudit.texts.filter((item) => item.ratio < item.threshold);
        t.check(readyAudit.texts.length >= 20, `高对比度：就绪态可读文本数量异常（${readyAudit.texts.length}）`);
        t.eq(readyBad.length, 0, `高对比度：就绪态文本对比度不足：${short(readyBad)}`);
        const readyMin = Math.min(...readyAudit.texts.map((item) => item.ratio));
        t.check(readyMin >= 4.5, `高对比度：就绪态最低对比度应 ≥ 4.5（实际 ${readyMin}）`);

        await page.evaluate(() => document.activeElement?.blur());
        await page.pressTab();
        focusInfo = await page.evaluate(() => {
          const element = document.activeElement;
          const style = getComputedStyle(element);
          return {
            id: element.id,
            focusVisible: element.matches(":focus-visible"),
            outlineStyle: style.outlineStyle,
            outlineWidth: style.outlineWidth,
            outlineColor: style.outlineColor,
            outlineOffset: style.outlineOffset,
          };
        });
        t.eq(focusInfo.id, "tab3", "高对比度：Tab 应聚焦当前选中页签");
        t.eq(focusInfo.focusVisible, true, "高对比度：键盘焦点应匹配 :focus-visible");
        t.eq(focusInfo.outlineStyle, "solid", "高对比度：焦点轮廓应为实线");
        t.check(parseFloat(focusInfo.outlineWidth) >= 2,
          `高对比度：焦点轮廓宽度应 ≥ 2px（实际 ${focusInfo.outlineWidth}）`);
        const outlineContrast = contrastRatio(
          parseCssColor(focusInfo.outlineColor),
          parseCssColor(readyStyles.body.background),
        );
        t.check(outlineContrast >= 3,
          `高对比度：焦点轮廓相对页面背景对比度应 ≥ 3（实际 ${outlineContrast.toFixed(2)}）`);
        const clip = await tabClip();
        const focusedShot = await page.captureScreenshot({ clip });
        await page.evaluate(() => document.activeElement?.blur());
        const blurredShot = await page.captureScreenshot({ clip });
        focusDiff = diffPng(focusedShot, blurredShot);
        t.check(focusDiff.changed >= 100,
          `高对比度：焦点轮廓应在渲染像素上可见（changed=${focusDiff.changed}）`);

        const tabShotA = await page.captureScreenshot({ clip });
        await page.click("#tab4");
        await page.waitFor(() => document.body?.dataset.mode === "belnap", {
          description: "高对比度：切换到四值 Belnap 页签",
        });
        await page.evaluate(() => document.activeElement?.blur());
        await raf2();
        const tabShotB = await page.captureScreenshot({ clip });
        tabDiff = diffPng(tabShotA, tabShotB);
        t.check(tabDiff.ratio >= 0.05 && tabDiff.maxDelta >= 50,
          `高对比度：选中页签切换应在渲染像素上明显可见（${short(tabDiff)}）`);
        const switched = await page.evaluate(() => {
          const read = (selector) => {
            const style = getComputedStyle(document.querySelector(selector));
            return {
              background: style.backgroundColor,
              color: style.color,
              borderWidth: style.borderTopWidth,
              fontWeight: style.fontWeight,
              textDecorationLine: style.textDecorationLine,
            };
          };
          return { tab3: read("#tab3"), tab4: read("#tab4") };
        });
        t.check(switched.tab4.fontWeight === "700" && switched.tab4.textDecorationLine.includes("underline")
          && parseFloat(switched.tab4.borderWidth) >= 2
          && switched.tab3.fontWeight === "400" && !switched.tab3.textDecorationLine.includes("underline")
          && parseFloat(switched.tab3.borderWidth) < parseFloat(switched.tab4.borderWidth),
        `高对比度：切换后非颜色选中态应迁移到新页签：${short(switched)}`);

        await page.fill("#assign", "a=bad");
        await page.click("#btn-eval");
        await page.waitFor(() => document.getElementById("status")?.className === "bad", {
          description: "高对比度：错误态",
        });
        await raf2();
        errorStatusStyle = await page.evaluate(() => {
          const style = getComputedStyle(document.getElementById("status"));
          return {
            color: style.color, fontWeight: style.fontWeight, textDecorationLine: style.textDecorationLine,
          };
        });
        t.eq(errorStatusStyle.fontWeight, "700", "高对比度：错误状态应有粗体非颜色线索");
        t.check(errorStatusStyle.textDecorationLine.includes("underline"),
          `高对比度：错误状态应有下划线非颜色线索（${errorStatusStyle.textDecorationLine}）`);
        errorAudit = await page.evaluate(pageVisualAudit);
        const errorBad = errorAudit.texts.filter((item) => item.ratio < item.threshold);
        t.eq(errorBad.length, 0, `高对比度：错误态文本对比度不足：${short(errorBad)}`);
        const errorStatus = errorAudit.texts.find((item) => item.target === "#status");
        t.check(!!errorStatus && errorStatus.ratio >= 4.5,
          `高对比度：错误态状态文本对比度不足（${short(errorStatus)}）`);

        t.record("forcedColors", {
          palette: {
            canvas: readyStyles.body.background,
            canvasText: readyStyles.body.color,
            primaryBorder: readyStyles.buttonPrimary.borderColor,
            linkText: readyStyles.buttonPrimary.color,
            focusOutline: focusInfo.outlineColor,
          },
          readyTexts: readyAudit.texts.length,
          readyMinContrast: readyMin,
          errorMinContrast: Math.min(...errorAudit.texts.map((item) => item.ratio)),
          tabContrast: +selectedTabContrast.toFixed(2),
          unselectedTabContrast: +unselectedTabContrast.toFixed(2),
          disabledStyling: {
            buttonOpacity: loadingStyles.buttons[0].opacity,
            buttonBorderStyle: loadingStyles.buttons[0].borderStyle,
          },
          tabDiff: {
            changed: tabDiff.changed, ratio: +tabDiff.ratio.toFixed(4), maxDelta: tabDiff.maxDelta,
          },
          focus: {
            outlineStyle: focusInfo.outlineStyle,
            outlineWidth: focusInfo.outlineWidth,
            outlineColor: focusInfo.outlineColor,
            contrast: +outlineContrast.toFixed(2),
            diffChanged: focusDiff.changed,
            diffRatio: +focusDiff.ratio.toFixed(4),
          },
          errorStatus: errorStatusStyle,
        });
        await page.cdp.send("Emulation.setEmulatedMedia", { media: "", features: [] });
        const restored = await page.evaluate(() => {
          const style = getComputedStyle(document.body);
          const tab = getComputedStyle(document.getElementById("tab4"));
          return {
            active: matchMedia("(forced-colors: active)").matches,
            bodyBg: style.backgroundColor,
            bodyColor: style.color,
            tab4Bg: tab.backgroundColor,
          };
        });
        t.eq(restored.active, false, "高对比度：重置后退出强制颜色模式");
        t.eq(restored.bodyBg, "rgb(11, 13, 16)", "高对比度：重置后恢复屏幕深色背景");
        t.eq(restored.bodyColor, "rgb(231, 233, 236)", "高对比度：重置后恢复屏幕浅色文字");
        t.eq(restored.tab4Bg, "rgb(23, 28, 34)", "高对比度：重置后恢复屏幕选中页签背景");
      } finally {
        await page.cdp.send("Emulation.setEmulatedMedia", { media: "", features: [] });
        await page.goto(server.url).catch(() => {});
        await held.close();
      }
      assertCleanPage(t, page, server, origin);
    }],

    ["accessible-error-fields", async (t) => {
      await openReady(page, server);
      const fieldIds = ["exprA", "exprB", "assign", "netlist"];
      const fieldAttrs = () => page.evaluate((ids) => Object.fromEntries(ids.map((id) => {
        const element = document.getElementById(id);
        return [id, {
          invalid: element.getAttribute("aria-invalid"),
          describedby: element.getAttribute("aria-describedby"),
        }];
      })), fieldIds);
      const assertOnlyInvalid = async (label, expectedId) => {
        const attrs = await fieldAttrs();
        for (const id of fieldIds) {
          if (id === expectedId) {
            t.eq(attrs[id].invalid, "true", `字段错误语义：${label} 应标记 #${id} aria-invalid=true`);
            t.eq(attrs[id].describedby, "status", `字段错误语义：${label} 应把 #${id} 关联到 #status`);
          } else {
            t.eq(attrs[id].invalid, null, `字段错误语义：${label} 不应标记 #${id} aria-invalid`);
            t.eq(attrs[id].describedby, null, `字段错误语义：${label} 不应给 #${id} 设置 aria-describedby`);
          }
        }
        return attrs;
      };
      const assertAllClean = async (label) => {
        const attrs = await fieldAttrs();
        for (const id of fieldIds) {
          t.eq(attrs[id].invalid, null, `字段错误语义：${label} 后 #${id} aria-invalid 应清除`);
          t.eq(attrs[id].describedby, null, `字段错误语义：${label} 后 #${id} aria-describedby 应清除`);
        }
        return attrs;
      };
      const axField = async (selector) => {
        const { root } = await page.cdp.send("DOM.getDocument", { depth: 0 });
        const { nodeId } = await page.cdp.send("DOM.querySelector", { nodeId: root.nodeId, selector });
        const { nodes } = await page.cdp.send("Accessibility.getPartialAXTree", { nodeId, fetchRelatives: false });
        const node = nodes.find((entry) => !entry.ignored) || nodes[0];
        return {
          role: node?.role?.value || "",
          name: node?.name?.value || "",
          description: node?.description?.value || "",
          invalid: (node?.properties || []).find((prop) => prop.name === "invalid")?.value?.value,
        };
      };
      const clickAndWaitError = async (button, prefix) => {
        await page.click(button);
        await page.waitFor((expected) => (
          document.getElementById("status")?.className === "bad"
          && (document.getElementById("status")?.textContent || "").startsWith(expected)
        ), { description: `字段错误语义：错误状态 ${prefix}`, args: [prefix] });
        return page.evaluate(() => document.getElementById("status").textContent);
      };
      const clickAndWaitOk = async (button, text) => {
        await page.click(button);
        await page.waitFor((expected) => (
          document.getElementById("status")?.className === "ok"
          && document.getElementById("status")?.textContent === expected
        ), { description: `字段错误语义：成功状态 ${text}`, args: [text] });
      };

      await assertAllClean("初始就绪");
      for (const selector of ["#exprA", "#exprB", "#assign", "#netlist"]) {
        const node = await axField(selector);
        t.eq(node.role, "textbox", `字段错误语义：AX 初始 ${selector} 角色`);
        t.eq(node.invalid, "false", `字段错误语义：AX 初始 ${selector} invalid=false`);
        t.eq(node.description, "", `字段错误语义：AX 初始 ${selector} 不应有 description`);
      }

      const resultBefore = await page.evaluate(() => document.getElementById("result").textContent);
      await page.fill("#assign", "a=bad");
      const assignmentStatus = await clickAndWaitError("#btn-eval", "赋值");
      await assertOnlyInvalid("赋值错误", "assign");
      const assignmentAX = await axField("#assign");
      t.eq(assignmentAX.invalid, "true", "字段错误语义：AX 赋值错误 invalid=true");
      t.eq(assignmentAX.description, assignmentStatus, "字段错误语义：AX 赋值错误 description 应等于状态错误文案");
      const exprAOnAssignmentError = await axField("#exprA");
      t.eq(exprAOnAssignmentError.invalid, "false", "字段错误语义：AX 赋值错误时 exprA invalid=false");
      t.eq(exprAOnAssignmentError.description, "", "字段错误语义：AX 赋值错误时 exprA description 为空");
      t.eq(
        await page.evaluate(() => document.getElementById("result").textContent),
        resultBefore,
        "字段错误语义：赋值错误不应覆盖旧结果",
      );
      await page.fill("#assign", "a=1,b=0,c=0");
      await page.fill("#exprA", "a & (b | c)");
      await page.fill("#exprB", "(a & b) | (a & c)");
      await clickAndWaitOk("#btn-eval", "求值完成");
      await assertAllClean("赋值错误修复后成功求值");
      const fixedAssignmentAX = await axField("#assign");
      t.eq(fixedAssignmentAX.invalid, "false", "字段错误语义：AX 成功求值后 assign invalid=false");
      t.eq(fixedAssignmentAX.description, "", "字段错误语义：AX 成功求值后 assign description 为空");

      await page.fill("#exprA", "a &");
      const parseStatus = await clickAndWaitError("#btn-eval", "解析失败：");
      await assertOnlyInvalid("表达式 A 解析错误", "exprA");
      const parseAX = await axField("#exprA");
      t.eq(parseAX.invalid, "true", "字段错误语义：AX 表达式 A 解析错误 invalid=true");
      t.eq(parseAX.description, parseStatus, "字段错误语义：AX 表达式 A 解析错误 description 应等于状态错误文案");
      const assignOnParseError = await axField("#assign");
      t.eq(assignOnParseError.invalid, "false", "字段错误语义：AX 表达式 A 解析错误时 assign invalid=false");
      await page.fill("#exprA", "a | b");
      await clickAndWaitOk("#btn-eval", "求值完成");
      await assertAllClean("表达式 A 解析错误修复后成功求值");

      await page.fill("#exprA", "a");
      await page.fill("#exprB", "b &");
      const rightStatus = await clickAndWaitError("#btn-equiv", "右式解析失败：");
      await assertOnlyInvalid("等价右式解析错误", "exprB");
      const rightAX = await axField("#exprB");
      t.eq(rightAX.invalid, "true", "字段错误语义：AX 右式解析错误 invalid=true");
      t.eq(rightAX.description, rightStatus, "字段错误语义：AX 右式解析错误 description 应等于状态错误文案");
      const leftOnRightErrorAX = await axField("#exprA");
      t.eq(leftOnRightErrorAX.invalid, "false", "字段错误语义：AX 右式解析错误时 exprA invalid=false");

      await page.fill("#exprA", "a &");
      await page.fill("#exprB", "b");
      await clickAndWaitError("#btn-equiv", "左式解析失败：");
      await assertOnlyInvalid("等价左式解析错误", "exprA");
      const leftAX = await axField("#exprA");
      t.eq(leftAX.invalid, "true", "字段错误语义：AX 左式解析错误 invalid=true");
      const rightOnLeftErrorAX = await axField("#exprB");
      t.eq(rightOnLeftErrorAX.invalid, "false", "字段错误语义：AX 左式解析错误时 exprB invalid=false");

      await page.fill("#exprA", "a");
      await page.fill("#exprB", "a");
      await clickAndWaitOk("#btn-equiv", "等价");
      await assertAllClean("等价解析错误修复后成功等价");

      await page.fill("#netlist", "input a\noutput y\ngate FOO a a y");
      const netlistStatus = await clickAndWaitError("#btn-atpg", "第 3 行：");
      await assertOnlyInvalid("网表未知门错误", "netlist");
      const netlistAX = await axField("#netlist");
      t.eq(netlistAX.invalid, "true", "字段错误语义：AX 网表未知门 invalid=true");
      t.eq(netlistAX.description, netlistStatus, "字段错误语义：AX 网表未知门 description 应等于状态错误文案");

      const manyInputs = Array.from({ length: 11 }, (_, index) => `input v${index}`).join("\n");
      await page.fill("#netlist", `${manyInputs}\noutput y\ngate AND v0 v1 y`);
      const limitStatus = await clickAndWaitError("#btn-atpg", "ATPG 最多 10 个主输入");
      await assertOnlyInvalid("网表 11 输入超限", "netlist");
      const limitAX = await axField("#netlist");
      t.eq(limitAX.invalid, "true", "字段错误语义：AX 网表超限 invalid=true");
      t.eq(limitAX.description, limitStatus, "字段错误语义：AX 网表超限 description 应等于状态错误文案");

      await page.fill("#netlist", "input a\ninput b\noutput y\ngate AND a b y");
      await clickAndWaitOk("#btn-atpg", "ATPG 完成");
      await assertAllClean("网表错误修复后成功 ATPG");

      await page.fill("#exprA", "a &");
      await clickAndWaitError("#btn-eval", "解析失败：");
      await assertOnlyInvalid("切换模式前表达式 A 解析错误", "exprA");
      await page.click("#tab4");
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "字段错误语义：切换到 Belnap",
      });
      await assertAllClean("切到 Belnap 后");
      const switchedAX = await axField("#exprA");
      t.eq(switchedAX.invalid, "false", "字段错误语义：切到 Belnap 后 AX exprA invalid=false");
      t.eq(switchedAX.description, "", "字段错误语义：切到 Belnap 后 AX exprA description 为空");

      t.record("accessibleErrors", {
        fields: fieldIds,
        cases: [
          "assignment", "exprA-parse", "equiv-left", "equiv-right",
          "atpg-unknown-gate", "atpg-input-limit", "mode-switch-clear",
        ],
        domInvalidAndDescribedby: true,
        axInvalidAndDescription: true,
        clearedOnSuccess: true,
        clearedOnModeSwitch: true,
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["tab-activation-semantics", async (t) => {
      const settle = () => page.evaluate(
        () => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))),
      );
      const readState = () => page.evaluate(() => {
        const byId = (id) => document.getElementById(id);
        return {
          active: document.activeElement?.id || null,
          mode: document.body?.dataset.mode ?? null,
          exprA: byId("exprA").value,
          exprB: byId("exprB").value,
          assign: byId("assign").value,
          algebra: byId("algebra").value,
          atpgAlgebra: byId("atpg-algebra").value,
          netlist: byId("netlist").value,
          status: byId("status").textContent,
          statusClass: byId("status").className,
          meta: byId("meta").textContent,
          result: byId("result").textContent,
          seq: document.body?.dataset.seq ?? null,
          tab3Selected: byId("tab3").getAttribute("aria-selected"),
          tab4Selected: byId("tab4").getAttribute("aria-selected"),
          tab3Index: byId("tab3").tabIndex,
          tab4Index: byId("tab4").tabIndex,
          panelLabel: byId("mainGrid").getAttribute("aria-labelledby"),
          algebraDisabled: byId("algebra").disabled,
          exprAInvalid: byId("exprA").getAttribute("aria-invalid"),
          exprADescribedby: byId("exprA").getAttribute("aria-describedby"),
          exprBInvalid: byId("exprB").getAttribute("aria-invalid"),
          assignInvalid: byId("assign").getAttribute("aria-invalid"),
          netlistInvalid: byId("netlist").getAttribute("aria-invalid"),
          resultEmpty: byId("result").textContent === "",
        };
      });
      const preservedKeys = [
        "mode", "exprA", "exprB", "assign", "algebra", "atpgAlgebra", "netlist",
        "status", "statusClass", "meta", "result", "seq", "tab3Selected", "tab4Selected",
        "tab3Index", "tab4Index", "panelLabel", "algebraDisabled",
        "exprAInvalid", "exprADescribedby", "exprBInvalid", "assignInvalid", "netlistInvalid", "resultEmpty",
      ];
      const assertPreserved = (actual, expected, label) => {
        for (const key of preservedKeys) {
          t.eq(actual[key], expected[key], `页签激活：${label} 应保持 ${key} 不变`);
        }
      };
      const pressSpace = () => page.pressKey({
        key: " ", code: "Space", windowsVirtualKeyCode: 32, text: " ",
      });

      await openReady(page, server);
      await page.fill("#exprA", "a & b");
      await page.fill("#exprB", "a");
      await page.fill("#assign", "a=1,b=1");
      await page.select("#algebra", "lukasiewicz");
      await page.fill("#netlist", "input a\ninput b\noutput y\ngate XOR a b y");
      await page.select("#atpg-algebra", "bochvar");
      await page.click("#btn-eval");
      await page.waitFor(() => (
        document.getElementById("status")?.textContent === "求值完成"
        && document.getElementById("meta")?.textContent === "lukasiewicz"
        && document.getElementById("result")?.textContent === "a & b\n  = 1"
      ), { description: "页签激活：准备草稿与求值结果" });
      const draft = await readState();
      t.eq(draft.exprA, "a & b", "页签激活：草稿表达式 A");
      t.eq(draft.result, "a & b\n  = 1", "页签激活：草稿求值结果");
      t.eq(draft.netlist, "input a\ninput b\noutput y\ngate XOR a b y", "页签激活：草稿网表");

      await page.click("#tab3");
      await settle();
      const afterMouseReselect = await readState();
      assertPreserved(afterMouseReselect, draft, "鼠标重选当前页签");
      t.eq(afterMouseReselect.tab3Selected, "true", "页签激活：鼠标重选后仍选中三值页签");
      t.eq(afterMouseReselect.tab4Selected, "false", "页签激活：鼠标重选后 Belnap 页签仍未选中");

      await page.evaluate(() => document.getElementById("tab3").focus());
      t.eq(await page.evaluate(() => document.activeElement?.id || null), "tab3", "页签激活：聚焦当前页签");
      await page.pressEnter();
      await settle();
      const afterEnterReselect = await readState();
      assertPreserved(afterEnterReselect, draft, "Enter 重选当前页签");
      await pressSpace();
      await settle();
      const afterSpaceReselect = await readState();
      assertPreserved(afterSpaceReselect, draft, "Space 重选当前页签");
      t.eq(afterSpaceReselect.active, "tab3", "页签激活：Space 重选后焦点仍在当前页签");

      const seqBeforeError = draft.seq;
      await page.fill("#exprA", "a &");
      await page.click("#btn-eval");
      await page.waitFor(
        (previous) => (
          document.getElementById("status")?.className === "bad"
          && (document.getElementById("status")?.textContent || "").startsWith("解析失败：")
          && Number(document.body?.dataset.seq || 0) > Number(previous)
        ),
        { description: "页签激活：触发字段错误并推进序号", args: [seqBeforeError] },
      );
      const errorState = await readState();
      t.eq(errorState.statusClass, "bad", "页签激活：错误状态样式");
      t.eq(errorState.exprAInvalid, "true", "页签激活：错误时 exprA aria-invalid");
      t.eq(errorState.exprADescribedby, "status", "页签激活：错误时 exprA aria-describedby");
      t.eq(errorState.assignInvalid, null, "页签激活：错误时 assign 不应标记");
      t.eq(errorState.result, draft.result, "页签激活：错误保留旧结果");
      t.eq(errorState.meta, draft.meta, "页签激活：错误保留旧 meta");

      await page.click("#tab3");
      await settle();
      const afterErrorReselect = await readState();
      assertPreserved(afterErrorReselect, errorState, "错误态鼠标重选当前页签");
      t.eq(afterErrorReselect.exprAInvalid, "true", "页签激活：错误态重选仍保留 exprA aria-invalid");
      t.eq(afterErrorReselect.exprADescribedby, "status", "页签激活：错误态重选仍保留 aria-describedby");
      t.eq(afterErrorReselect.statusClass, "bad", "页签激活：错误态重选仍为错误样式");

      const beforeSwitch = await readState();
      await page.click("#tab4");
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "页签激活：切到四值 Belnap",
      });
      await settle();
      const afterSwitch = await readState();
      t.eq(afterSwitch.mode, "belnap", "页签激活：切换后模式为 belnap");
      t.eq(afterSwitch.exprA, "a & b", "页签激活：切换后恢复 Belnap 表达式 A 默认值");
      t.eq(afterSwitch.exprB, "b & a", "页签激活：切换后恢复 Belnap 表达式 B 默认值");
      t.eq(afterSwitch.assign, "a=N,b=B,c=T", "页签激活：切换后恢复 Belnap 赋值默认值");
      t.eq(afterSwitch.algebra, draft.algebra, "页签激活：切换后保留三值语义选择值");
      t.eq(afterSwitch.algebraDisabled, true, "页签激活：切换后禁用三值语义下拉框");
      t.eq(afterSwitch.atpgAlgebra, "bochvar", "页签激活：切换后保留网表语义选择值");
      t.eq(afterSwitch.netlist, draft.netlist, "页签激活：切换后保留网表草稿");
      t.eq(afterSwitch.status, "已切换到四值 Belnap 模式", "页签激活：切换后状态文案");
      t.eq(afterSwitch.statusClass, "ok", "页签激活：切换后状态样式");
      t.eq(afterSwitch.meta, "", "页签激活：切换后清空旧 meta");
      t.eq(afterSwitch.result, "", "页签激活：切换后清空旧结果");
      t.eq(afterSwitch.resultEmpty, true, "页签激活：切换后结果区为空");
      t.eq(afterSwitch.seq, beforeSwitch.seq, "页签激活：切换页签不推进操作序号");
      t.eq(afterSwitch.exprAInvalid, null, "页签激活：切换后清除 exprA aria-invalid");
      t.eq(afterSwitch.exprADescribedby, null, "页签激活：切换后清除 exprA aria-describedby");
      t.eq(afterSwitch.exprBInvalid, null, "页签激活：切换后清除 exprB aria-invalid");
      t.eq(afterSwitch.assignInvalid, null, "页签激活：切换后清除 assign aria-invalid");
      t.eq(afterSwitch.netlistInvalid, null, "页签激活：切换后清除 netlist aria-invalid");
      t.eq(afterSwitch.tab3Selected, "false", "页签激活：切换后三值页签未选中");
      t.eq(afterSwitch.tab4Selected, "true", "页签激活：切换后 Belnap 页签选中");
      t.eq(afterSwitch.tab3Index, -1, "页签激活：切换后三值页签 tabindex=-1");
      t.eq(afterSwitch.tab4Index, 0, "页签激活：切换后 Belnap 页签 tabindex=0");
      t.eq(afterSwitch.panelLabel, "tab4", "页签激活：切换后 tabpanel 关联 Belnap 页签");

      await page.evaluate(() => document.getElementById("tab4").focus());
      await page.pressKey({ key: "ArrowLeft", code: "ArrowLeft", windowsVirtualKeyCode: 37 });
      await page.waitFor(() => document.body?.dataset.mode === "ternary", {
        description: "页签激活：ArrowLeft 切回三值",
      });
      await settle();
      const afterBack = await readState();
      t.eq(afterBack.active, "tab3", "页签激活：键盘切回后焦点在三值页签");
      t.eq(afterBack.mode, "ternary", "页签激活：切回后模式为 ternary");
      t.eq(afterBack.exprA, "a & (b | c)", "页签激活：切回后恢复三值表达式 A 默认值");
      t.eq(afterBack.exprB, "(a & b) | (a & c)", "页签激活：切回后恢复三值表达式 B 默认值");
      t.eq(afterBack.assign, "a=1,b=X,c=0", "页签激活：切回后恢复三值赋值默认值");
      t.eq(afterBack.algebraDisabled, false, "页签激活：切回后启用三值语义下拉框");
      t.eq(afterBack.status, "已切换到三值模式", "页签激活：切回后状态文案");
      t.eq(afterBack.statusClass, "ok", "页签激活：切回后状态样式");
      t.eq(afterBack.meta, "", "页签激活：切回后清空旧 meta");
      t.eq(afterBack.result, "", "页签激活：切回后清空旧结果");
      t.eq(afterBack.seq, afterSwitch.seq, "页签激活：键盘切换页签不推进操作序号");
      t.eq(afterBack.tab3Selected, "true", "页签激活：切回后三值页签选中");
      t.eq(afterBack.tab3Index, 0, "页签激活：切回后三值页签 tabindex=0");
      t.eq(afterBack.tab4Index, -1, "页签激活：切回后 Belnap 页签 tabindex=-1");
      t.eq(afterBack.panelLabel, "tab3", "页签激活：切回后 tabpanel 关联三值页签");

      await page.fill("#exprA", "!a");
      const beforeFinalReselect = await readState();
      await page.click("#tab3");
      await settle();
      const afterFinalReselect = await readState();
      assertPreserved(afterFinalReselect, beforeFinalReselect, "切回后重选当前页签");
      t.eq(afterFinalReselect.exprA, "!a", "页签激活：切回后重选仍保留新草稿");

      t.record("tabActivation", {
        activeReselectMouse: true,
        activeReselectKeyboard: ["Enter", "Space"],
        activeReselectDuringError: true,
        switchClearsOutput: true,
        switchStatus: ["已切换到四值 Belnap 模式", "已切换到三值模式"],
        seqUnchangedOnTabActivation: true,
        fieldsPreservedOnSameTab: true,
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["result-live-region", async (t) => {
      const resultSnapshot = () => page.evaluate(() => {
        const result = document.getElementById("result");
        const status = document.getElementById("status");
        return {
          role: result.getAttribute("role"),
          label: result.getAttribute("aria-label"),
          live: result.getAttribute("aria-live"),
          atomic: result.getAttribute("aria-atomic"),
          describedby: result.getAttribute("aria-describedby"),
          text: result.textContent,
          meta: document.getElementById("meta").textContent,
          status: status.textContent,
          statusRole: status.getAttribute("role"),
          statusLive: status.getAttribute("aria-live"),
        };
      });
      const axRegion = async () => {
        const tree = axSummary(await page.accessibilityTree());
        const region = tree.visible.find((node) => node.role === "region" && node.name === "求值结果");
        const status = tree.visible.find((node) => node.role === "status");
        return { tree, region, status };
      };
      const assertDom = (snap, label) => {
        t.eq(snap.role, "region", `结果活区：${label} #result role=region`);
        t.eq(snap.label, "求值结果", `结果活区：${label} #result aria-label`);
        t.eq(snap.live, "polite", `结果活区：${label} #result aria-live=polite`);
        t.eq(snap.atomic, "true", `结果活区：${label} #result aria-atomic=true`);
        t.eq(snap.describedby, "meta", `结果活区：${label} #result aria-describedby=meta`);
        t.eq(snap.statusRole, "status", `结果活区：${label} #status role=status`);
        t.eq(snap.statusLive, "polite", `结果活区：${label} #status aria-live=polite`);
      };
      const assertAx = async (snap, label, { textFragment, metaText }) => {
        const { tree, region, status } = await axRegion();
        t.check(!!region, `结果活区：${label} 无障碍树应存在命名 region「求值结果」`);
        t.eq(region?.props.live, "polite", `结果活区：${label} 无障碍树 region live=polite`);
        t.eq(region?.props.atomic, true, `结果活区：${label} 无障碍树 region atomic=true`);
        t.eq(region?.description, metaText, `结果活区：${label} 无障碍树 region description 跟随 meta`);
        if (textFragment) {
          t.includes(tree.textOf(region), textFragment, `结果活区：${label} 无障碍树 region 文本包含结果`);
        } else {
          t.eq(tree.textOf(region), "求值结果", `结果活区：${label} 无障碍树 region 文本为空`);
        }
        t.check(!!status, `结果活区：${label} 无障碍树应存在 status 活区`);
        t.eq(status?.props.live, "polite", `结果活区：${label} 无障碍树 status live=polite`);
        t.includes(tree.textOf(status), snap.status, `结果活区：${label} 无障碍树 status 文本跟随状态`);
      };

      await openReady(page, server);
      const initialDom = await resultSnapshot();
      assertDom(initialDom, "就绪");
      t.check(initialDom.text.length > 0, "结果活区：就绪自动求值后 #result 应有文本");
      await assertAx(initialDom, "就绪", { textFragment: initialDom.text, metaText: initialDom.meta });

      await page.fill("#exprA", "a & b");
      await page.fill("#assign", "a=1,b=1");
      await page.select("#algebra", "kleene");
      await page.click("#btn-eval");
      await waitEval(page, "a & b", "1", "kleene");
      const evalDom = await resultSnapshot();
      assertDom(evalDom, "求值");
      t.eq(evalDom.text, "a & b\n  = 1", "结果活区：求值结果文本");
      t.eq(evalDom.meta, "kleene", "结果活区：求值 meta");
      await assertAx(evalDom, "求值", { textFragment: "= 1", metaText: "kleene" });

      const tableText = expectedTable(TERNARY_AND_ROWS);
      await page.click("#btn-table");
      await page.waitFor(
        (expected) => (
          document.getElementById("status")?.textContent === "真值表"
          && document.getElementById("meta")?.textContent === "9 行"
          && document.getElementById("result")?.textContent === expected
        ),
        { description: "结果活区：真值表完成", args: [tableText] },
      );
      const tableDom = await resultSnapshot();
      assertDom(tableDom, "真值表");
      t.eq(tableDom.meta, "9 行", "结果活区：真值表 meta");
      await assertAx(tableDom, "真值表", { textFragment: "| 值", metaText: "9 行" });

      const beforeErrorSeq = await page.evaluate(() => document.body.dataset.seq);
      await page.fill("#exprA", "a &");
      await page.click("#btn-eval");
      await page.waitFor(
        (previous) => (
          (document.getElementById("status")?.textContent || "").startsWith("解析失败：")
          && Number(document.body?.dataset.seq || 0) > Number(previous)
        ),
        { description: "结果活区：解析错误状态", args: [beforeErrorSeq] },
      );
      const errorDom = await resultSnapshot();
      assertDom(errorDom, "错误态");
      t.eq(errorDom.text, tableDom.text, "结果活区：错误后旧结果保留");
      t.eq(errorDom.meta, tableDom.meta, "结果活区：错误后旧 meta 保留");
      await assertAx(errorDom, "错误态", { textFragment: "| 值", metaText: "9 行" });

      await page.click("#tab4");
      await page.waitFor(() => (
        document.body?.dataset.mode === "belnap"
        && document.getElementById("status")?.textContent === "已切换到四值 Belnap 模式"
        && document.getElementById("meta")?.textContent === ""
        && document.getElementById("result")?.textContent === ""
      ), { description: "结果活区：切到 Belnap 并清空输出" });
      const switchedDom = await resultSnapshot();
      assertDom(switchedDom, "切换后");
      t.eq(switchedDom.text, "", "结果活区：切换后结果文本为空");
      t.eq(switchedDom.meta, "", "结果活区：切换后 meta 为空");
      await assertAx(switchedDom, "切换后", { textFragment: null, metaText: "" });

      await page.click("#btn-eval");
      await waitEval(page, "a & b", "F", "belnap");
      const belnapDom = await resultSnapshot();
      assertDom(belnapDom, "Belnap 求值");
      t.eq(belnapDom.meta, "belnap", "结果活区：Belnap 求值 meta");
      await assertAx(belnapDom, "Belnap 求值", { textFragment: "= F", metaText: "belnap" });

      t.record("resultLiveRegion", {
        domAttributes: true,
        axLivePolite: true,
        axAtomic: true,
        descriptionTracksMeta: true,
        updatesOnEvalTableErrorSwitch: true,
        statusLivePolite: true,
      });
      assertCleanPage(t, page, server, origin);
    }],

    ["performance-budget", async (t) => {
      await openReady(page, server);
      const netlist = "input a\ninput b\noutput y\ngate AND a b y";
      const measured = await page.evaluate(async (defaultNetlist) => {
        const moduleUrl = new URL("./pkg/trit_wasm.js", document.baseURI).href;
        const wasm = await import(moduleUrl);
        const measure = (fn) => {
          const started = performance.now();
          const value = fn();
          return { ms: +(performance.now() - started).toFixed(3), length: String(value).length };
        };
        const evalSingle = measure(() => wasm.evalExpr("a & (b | c)", "a=1,b=X,c=0", "kleene"));
        const loopStart = performance.now();
        for (let index = 0; index < 50; index += 1) {
          wasm.evalExpr("a & (b | c)", "a=1,b=X,c=0", "kleene");
        }
        const evalAvgMs = +((performance.now() - loopStart) / 50).toFixed(3);
        const table = measure(() => wasm.truthTable("a & b & c & d & e & f", "kleene"));
        const equiv = measure(() => wasm.equivalent("!(a & b)", "!a | !b", "kleene"));
        const belnapTable = measure(() => wasm.belnapTable("a & b & c & d & e & f"));
        const belnapEquiv = measure(() => wasm.belnapEquiv("!(a & b)", "!a | !b"));
        const atpg = measure(() => wasm.atpg_js(defaultNetlist, "kleene"));
        return {
          readyMs: window.__tritReadyMs ?? null,
          evalMs: evalSingle.ms,
          evalAvgMs,
          tableMs: table.ms,
          equivMs: equiv.ms,
          belnapTableMs: belnapTable.ms,
          belnapEquivMs: belnapEquiv.ms,
          atpgMs: atpg.ms,
        };
      }, netlist);
      const budgets = {
        readyMs: 5000,
        evalMs: 200,
        evalAvgMs: 50,
        tableMs: 1000,
        equivMs: 1000,
        belnapTableMs: 2000,
        belnapEquivMs: 1000,
        atpgMs: 1000,
      };
      for (const [key, budget] of Object.entries(budgets)) {
        const value = measured[key];
        t.check(Number.isFinite(value) && value >= 0 && value <= budget,
          `性能预算 ${key}=${value}ms 超过上限 ${budget}ms（或非有限数）`);
      }
      t.record("performance", { measured, budgets });
      assertCleanPage(t, page, server, origin);
    }],

    ["slow-wasm-load", async (t) => {
      slowServer.resetRequests();
      let navigationError = null;
      const navigation = page.goto(slowServer.url).catch((error) => {
        navigationError = error;
      });
      await slowServer.wasmRequested;
      await page.waitFor(() => (
        document.body?.dataset.wasm === "loading"
        && (document.getElementById("status")?.textContent || "").includes("正在加载 WASM")
      ), { description: "慢加载：进入 WASM 加载中且状态提示加载" });
      const paused = await page.snapshot();
      t.eq(paused.bodyWasm, "loading", "慢加载：请求暂停期间 body[data-wasm]");
      t.starts(paused.status, "正在加载 WASM", "慢加载：初始状态文案");
      t.eq(paused.statusClass, "", "慢加载：加载中状态不应显示成功/错误样式");
      t.eq(JSON.stringify(paused.buttonsDisabled), JSON.stringify([true, true, true, true]), "慢加载：加载中四个运行按钮应禁用");
      t.eq(paused.result, "", "慢加载：加载中结果区应为空");
      const seqBefore = paused.seq;

      await page.pressCtrlEnter();
      await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      const afterShortcut = await page.snapshot();
      t.eq(afterShortcut.seq, seqBefore, "慢加载：WASM 未就绪时 Ctrl+Enter 不应触发执行");
      t.starts(afterShortcut.status, "正在加载 WASM", "慢加载：就绪前快捷键不应改写状态");
      t.eq(afterShortcut.result, "", "慢加载：就绪前快捷键不应写入结果");
      t.eq(page.exceptions.length, 0, `慢加载：就绪前快捷键不应抛出未捕获异常：${short(page.exceptions)}`);

      await page.click("#tab4");
      await page.waitFor(() => document.body?.dataset.mode === "belnap", {
        description: "慢加载：加载中可切换 Belnap 页签",
      });
      await page.fill("#exprA", "a | b");
      const edited = await page.snapshot();
      t.eq(edited.bodyWasm, "loading", "慢加载：早交互后仍处于加载中");
      t.eq(JSON.stringify(edited.buttonsDisabled), JSON.stringify([true, true, true, true]), "慢加载：早交互后运行按钮仍禁用");
      t.eq(edited.seq, seqBefore, "慢加载：早交互不应触发求值");
      t.starts(edited.status, "正在加载 WASM", "慢加载：早交互后仍显示加载状态");

      slowServer.releaseWasm();
      await navigation;
      t.eq(navigationError, null, `慢加载：放开响应后导航应完成：${short(navigationError?.message || "")}`);
      await page.waitFor(() => (
        document.body?.dataset.wasm === "ready"
        && document.getElementById("status")?.textContent === "求值完成"
      ), { description: "慢加载：放开响应后进入就绪并完成首次求值", timeoutMs: 10000 });
      const ready = await page.snapshot();
      t.eq(ready.bodyWasm, "ready", "慢加载：就绪后 body[data-wasm]");
      t.eq(ready.bodyMode, "belnap", "慢加载：就绪后保留加载中切换的 Belnap 模式");
      t.eq(ready.meta, "belnap", "慢加载：就绪后求值指标跟随 Belnap");
      t.eq(ready.result, "a | b\n  = T", "慢加载：就绪后首次求值使用加载中编辑的表达式与模式");
      t.eq(ready.statusClass, "ok", "慢加载：就绪后状态样式");
      t.eq(JSON.stringify(ready.buttonsDisabled), JSON.stringify([false, false, false, false]), "慢加载：就绪后四个运行按钮启用");
      t.check(Number(ready.seq) > Number(seqBefore), "慢加载：就绪后的首次求值应推进操作序号");
      t.record("slowWasmLoad", {
        pausedButtonsDisabled: true,
        prematureShortcutIgnored: true,
        modeSwitchWhileLoading: "ternary→belnap",
        editedExpression: "a | b",
        resultAfterRelease: ready.result,
      });
      assertCleanPage(t, page, slowServer, slowOrigin);
    }],

    ["wasm-load-failure", async (t) => {
      failServer.resetRequests();
      await page.goto(failServer.url);
      await page.waitFor(() => document.body?.dataset.wasm === "error", {
        description: "WASM 加载失败状态",
        timeoutMs: 10000,
      });
      await page.waitFor(
        () => document.getElementById("status")?.textContent?.startsWith("WASM 加载失败："),
        { description: "WASM 加载失败提示", timeoutMs: 5000 },
      );
      const snap = await page.snapshot();
      t.eq(snap.bodyWasm, "error", "加载失败后的 body[data-wasm]");
      t.starts(snap.status, "WASM 加载失败：", "加载失败状态文案");
      t.eq(snap.statusClass, "bad", "加载失败状态样式");
      t.eq(JSON.stringify(snap.buttonsDisabled), JSON.stringify([true, true, true, true]), "加载失败应禁用四个运行按钮");
      t.eq(page.exceptions.length, 0, `加载失败不应泄漏未捕获异常：${short(page.exceptions)}`);
      const blocked = failServer.requests.find((entry) => entry.path.endsWith(".wasm") && entry.status === 404);
      t.check(!!blocked, `故障注入应真的拦住 wasm 请求：${short(failServer.requests)}`);
      assertCleanPage(t, page, failServer, failServer.url.replace(/\/$/, ""), {
        allowConsoleErrors: true,
        allowLogErrors: true,
        allowFailedRequests: true,
      });
    }],

    ["glue-load-failure", async (t) => {
      glueFailServer.resetRequests();
      await page.goto(glueFailServer.url);
      await page.waitFor(() => document.body?.dataset.wasm === "error", {
        description: "JS 胶水加载失败状态",
        timeoutMs: 10000,
      });
      await page.waitFor(
        () => document.getElementById("status")?.textContent?.startsWith("JS 胶水加载失败："),
        { description: "JS 胶水加载失败提示", timeoutMs: 5000 },
      );
      const snap = await page.snapshot();
      t.eq(snap.bodyWasm, "error", "JS 胶水加载失败后的 body[data-wasm]");
      t.starts(snap.status, "JS 胶水加载失败：", "JS 胶水加载失败状态文案");
      t.eq(snap.statusClass, "bad", "JS 胶水加载失败状态样式");
      t.eq(JSON.stringify(snap.buttonsDisabled), JSON.stringify([true, true, true, true]), "JS 胶水加载失败应禁用四个运行按钮");
      t.eq(page.exceptions.length, 0, `JS 胶水加载失败不应泄漏未捕获异常：${short(page.exceptions)}`);
      const blocked = glueFailServer.requests.find((entry) => entry.path.endsWith("trit_wasm.js") && entry.status === 404);
      t.check(!!blocked, `故障注入应真的拦住 JS 胶水请求：${short(glueFailServer.requests)}`);
      const requestedWasm = glueFailServer.requests.some((entry) => entry.path.endsWith(".wasm"));
      t.eq(requestedWasm, false, "JS 胶水加载失败后不应再请求 WASM 二进制");
      t.record("glueLoadFailure", {
        bodyWasm: snap.bodyWasm,
        statusPrefix: "JS 胶水加载失败：",
        buttonsDisabled: [true, true, true, true],
        requestedWasm,
      });
      assertCleanPage(t, page, glueFailServer, glueFailServer.url.replace(/\/$/, ""), {
        allowConsoleErrors: true,
        allowLogErrors: true,
        allowFailedRequests: true,
      });
    }],
  ];

  try {
    for (const [id, run] of scenarios) {
      const t = makeChecker();
      try {
        await run(t);
        checks += t.count;
        Object.assign(metrics, t.metrics);
      } catch (error) {
        checks += t.count;
        Object.assign(metrics, t.metrics);
        failures.push(`[${id}] ${error.message || error}`);
      }
    }
  } finally {
    await server.close();
    await failServer.close();
    await glueFailServer.close();
    await slowServer.close();
  }
  return { passed: failures.length === 0, checks, failures, metrics };
}