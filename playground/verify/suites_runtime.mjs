// 前端验证运行态场景：页签激活、结果活区、性能预算与 WASM/胶水加载故障。
import { assertCleanPage, short } from "./suite_checks.mjs";
import { openReady, waitEval } from "./suite_page.mjs";
import { TERNARY_AND_ROWS, axSummary, expectedTable } from "./suite_tables.mjs";

export function runtimeScenarios({ page, server, failServer, glueFailServer, slowServer, origin, slowOrigin }) {
  return [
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
}
