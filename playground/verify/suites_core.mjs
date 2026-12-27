// 前端验证核心场景：API 差分/模糊、加载、求值代数、真值表、等价、快捷键、Belnap、非法输入、ATPG、重载与随机序列。
import { fuzzSelfTest } from "./fuzz.mjs";
import { RANDOM_SEEDS, SEQUENCE_LENGTH, generateActions } from "./property.mjs";
import { replayActions } from "./interaction.mjs";
import { shrinkSelfTest, shrinkSequence } from "./shrink.mjs";
import { assertCleanPage, short } from "./suite_checks.mjs";
import { openReady, waitEval } from "./suite_page.mjs";
import { BELNAP_AND_ROWS, TERNARY_AND_ROWS, expectedTable } from "./suite_tables.mjs";

export function coreScenarios({ page, server, origin, corpus, oracleResults, fuzzCases, fuzzOracleResults }) {
  return [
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
  ];
}
