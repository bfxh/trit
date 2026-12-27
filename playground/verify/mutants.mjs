// 反向证明/变异门：原站必须绿；每个单点缺陷必须被指定检查杀死；注入错误 oracle 也必须被差分抓到；
// 最后恢复原站再次变绿（加条件后证明）。
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

import { runCoreVerification } from "./suites.mjs";

function short(value, limit = 500) {
  const text = typeof value === "string" ? value : JSON.stringify(value);
  return text.length > limit ? `${text.slice(0, limit)}…` : text;
}

const MUTANTS = [
  {
    id: "default-algebra",
    description: "默认语义下拉框被换成 lukasiewicz",
    find: '<option value="kleene">Kleene</option>',
    replace: '<option value="lukasiewicz">Kleene</option>',
    expectFailure: "默认语义",
  },
  {
    id: "truth-table-row-value",
    description: "真值表每行结果被固定写成 0",
    find: "lines.push(vars.length ? `${cells.join(\" \")} | ${row.value}` : row.value);",
    replace: "lines.push(vars.length ? `${cells.join(\" \")} | 0` : row.value);",
    expectFailure: "真值表渲染不一致",
  },
  {
    id: "equiv-always-true",
    description: "不等价也走等价分支（不展示反例）",
    find: "if (data.equivalent) {",
    replace: "if (true) {",
    expectFailure: "给出反例",
  },
  {
    id: "error-message-swallowed",
    description: "异常提示被吞掉，状态总显示 ok",
    find: 'setStatus(message, "bad");',
    replace: 'setStatus("ok", "ok");',
    expectFailure: "语法错误提示",
  },
  {
    id: "belnap-tab-reset",
    description: "切到 Belnap 时恢复成错误默认赋值",
    find: '$("assign").value = next === "ternary" ? "a=1,b=X,c=0" : "a=N,b=B,c=T";',
    replace: '$("assign").value = next === "ternary" ? "a=1,b=X,c=0" : "a=T,b=F,c=T";',
    expectFailure: "Belnap 默认赋值",
  },
  {
    id: "belnap-equiv-mode-confusion",
    description: "Belnap 等价误走三值实现",
    find: 'mode === "ternary" ? equivalent(left, right, algebra) : belnapEquiv(left, right),',
    replace: "equivalent(left, right, algebra),",
    expectFailure: "Belnap 等价判定为真",
  },
  {
    id: "belnap-equiv-label",
    description: "Belnap 等价结果误标为 kleene",
    find: 'const algebra = mode === "ternary" ? $("algebra").value : "belnap";',
    replace: 'const algebra = mode === "ternary" ? $("algebra").value : "kleene";',
    expectFailure: "Belnap 等价渲染",
  },
  {
    id: "ctrl-enter-off",
    description: "Ctrl+Enter 快捷键失效",
    find: 'if ((event.ctrlKey || event.metaKey) && event.key === "Enter") {',
    replace: "if (false) {",
    expectFailure: "求值结果",
  },
  {
    id: "wasm-failure-status",
    description: "WASM 加载失败却显示就绪",
    find: 'setStatus(`WASM 加载失败：${message}`, "bad");',
    replace: 'setStatus("WASM 已就绪", "ok");',
    expectFailure: "WASM 加载失败提示",
  },
  {
    id: "glue-failure-status-ready",
    description: "JS 胶水加载失败却显示就绪",
    find: 'setStatus(`JS 胶水加载失败：${message}`, "bad");',
    replace: 'setStatus("WASM 已就绪", "ok");',
    expectFailure: "JS 胶水加载失败提示",
  },
  {
    id: "button-stays-disabled",
    description: "WASM 就绪后运行按钮仍被禁用",
    find: "button.disabled = !ready;",
    replace: "button.disabled = true;",
    expectFailure: "四个运行按钮应全部可用",
  },
  {
    id: "atpg-algebra-ignored",
    description: "ATPG 语义选择没有传给引擎",
    find: "const data = JSON.parse(atpg_js($(\"netlist\").value, algebra));",
    replace: "const data = JSON.parse(atpg_js($(\"netlist\").value, \"bogus\"));",
    expectFailure: "ATPG 完成",
  },
  {
    id: "atpg-result-dropped",
    description: "ATPG 结果不渲染",
    find: "resultEl.textContent = renderAtpg(data);",
    replace: 'resultEl.textContent = "";',
    expectFailure: "ATPG 结果渲染",
  },
  {
    id: "mode-data-not-updated",
    description: "模式切换不写 body[data-mode]",
    find: "document.body.dataset.mode = next;",
    replace: "void next;",
    expectFailure: "切到 Belnap 模式",
  },
  {
    id: "exprb-mode-default",
    description: "切回三值模式时 exprB 默认值不恢复",
    find: '$("exprB").value = next === "ternary" ? "(a & b) | (a & c)" : "b & a";',
    replace: '$("exprB").value = "b & a";',
    expectFailure: "默认值 exprB",
  },
  {
    id: "focus-outline-removed",
    description: "键盘焦点可见轮廓被关掉",
    find: ":focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }",
    replace: ":focus-visible { outline: 0; outline-offset: 0; }",
    expectFailure: "键盘焦点",
  },
  {
    id: "aria-hidden-main",
    description: "主内容区被 aria-hidden 从无障碍树整体隐藏",
    find: "<main>",
    replace: '<main aria-hidden="true">',
    expectFailure: "无障碍树",
  },
  {
    id: "mobile-row-no-stack",
    description: "窄屏媒体查询失效，语义行仍保持双列",
    find: "@media (max-width: 560px) {",
    replace: "@media (max-width: 1px) {",
    expectFailure: "响应式布局",
  },
  {
    id: "placeholder-low-contrast",
    description: "空结果占位符颜色退回低对比度灰",
    find: '#result:empty::before { content: "运行一次看结果"; color: #7b8796; }',
    replace: '#result:empty::before { content: "运行一次看结果"; color: #5d6673; }',
    expectFailure: "视觉对比度",
  },
  {
    id: "error-status-low-contrast",
    description: "错误状态文字被改成与面板背景近乎同色",
    find: "#status.bad { color: var(--bad); }",
    replace: "#status.bad { color: #3b2020; }",
    expectFailure: "视觉对比度",
  },
  {
    id: "focus-ring-low-contrast",
    description: "键盘焦点轮廓仍在但颜色接近背景",
    find: ":focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; }",
    replace: ":focus-visible { outline: 2px solid #1f2833; outline-offset: 2px; }",
    expectFailure: "视觉对比度",
  },
  {
    id: "disabled-select-looks-enabled",
    description: "禁用的三值语义下拉框恢复不透明并显示可点击光标",
    find: "</style>",
    replace: "select:disabled { opacity: 1; cursor: pointer; }\n</style>",
    expectFailure: "视觉状态",
  },
  {
    id: "paint-overlay-erases-page",
    description: "主内容被同背景色全屏覆盖层遮住（计算样式不变，渲染像素空白）",
    find: "</style>",
    replace: 'main::after { content: ""; position: fixed; inset: 0; background: #0b0d10; pointer-events: none; }\n</style>',
    expectFailure: "渲染像素",
  },
  {
    id: "tablist-arrow-right-off",
    description: "页签 ArrowRight 键盘切换失效",
    find: 'if (event.key === "ArrowRight") next = TABS[(index + 1) % TABS.length];',
    replace: 'if (false) next = TABS[(index + 1) % TABS.length];',
    expectFailure: "键盘页签",
  },
  {
    id: "tablist-home-off",
    description: "页签 Home 键盘跳转首页签失效",
    find: 'else if (event.key === "Home") next = TABS[0];',
    replace: 'else if (false) next = TABS[0];',
    expectFailure: "键盘页签",
  },
  {
    id: "tablist-roving-tabindex-off",
    description: "页签切换不更新 roving tabindex，非选中页签仍可 Tab 到达",
    find: '$("tab3").tabIndex = next === "ternary" ? 0 : -1;',
    replace: "void next;",
    expectFailure: "键盘页签",
  },
  {
    id: "error-blur-focus",
    description: "运行报错时把键盘焦点从输入框移走",
    find: 'setStatus(message, "bad");',
    replace: 'setStatus(message, "bad"); document.activeElement?.blur?.();',
    expectFailure: "键盘焦点",
  },
  {
    id: "loading-status-premature-ready",
    description: "WASM 仍在校验/加载时初始状态就写“就绪”",
    find: '<span id="status" role="status" aria-live="polite">正在加载 WASM…</span>',
    replace: '<span id="status" role="status" aria-live="polite">就绪</span>',
    expectFailure: "慢加载",
  },
  {
    id: "shortcut-before-wasm-ready",
    description: "WASM 未就绪时 Ctrl+Enter 不做门控直接尝试求值",
    find: "if (!wasmReady) return;",
    replace: "if (false) return;",
    expectFailure: "慢加载",
  },
  {
    id: "ready-state-announced-early",
    description: "WASM 响应尚未返回就宣布 ready 并启用运行按钮",
    find: 'await init();\n    wasmReady = true;\n    setWasmState("ready");',
    replace: 'wasmReady = true;\n    setWasmState("ready");\n    await init();',
    expectFailure: "慢加载",
  },
  {
    id: "out-head-fixed-height",
    description: "状态栏固定高度并在换行时裁剪文本",
    find: '.out-head {\n    display: flex; justify-content: space-between; align-items: center;\n    padding: 8px 12px; border-bottom: 1px solid var(--line);\n    gap: 4px 12px;\n    color: var(--muted); font-size: 12px;\n  }',
    replace: '.out-head {\n    display: flex; justify-content: space-between; align-items: center;\n    padding: 8px 12px; border-bottom: 1px solid var(--line);\n    gap: 4px 12px;\n    color: var(--muted); font-size: 12px;\n    height: 34px; overflow: hidden;\n  }',
    expectFailure: "文本间距",
  },
  {
    id: "status-nowrap-clipped",
    description: "状态文案强制不换行并截断溢出部分",
    find: "#status.ok { color: var(--ok); }",
    replace: "#status { white-space: nowrap; overflow: hidden; max-width: 80px; }\n  #status.ok { color: var(--ok); }",
    expectFailure: "文本间距",
  },
  {
    id: "status-inner-html",
    description: "状态文案改用 innerHTML 渲染，允许未受信输入注入 DOM",
    find: "statusEl.textContent = text;",
    replace: "statusEl.innerHTML = text;",
    expectFailure: "未受信内容",
  },
  {
    id: "guard-error-inner-html",
    description: "异常提示改用 innerHTML 直出，允许错误文案里的载荷注入 DOM",
    find: 'setStatus(message, "bad");',
    replace: 'statusEl.innerHTML = message; statusEl.className = "bad";',
    expectFailure: "未受信内容",
  },
  {
    id: "ime-shortcut-no-guard",
    description: "输入法组合期间 Ctrl+Enter 缺少 composition 守卫直接求值",
    find: 'if (event.isComposing || event.keyCode === 229) return;\n  if ((event.ctrlKey || event.metaKey) && event.key === "Enter") {',
    replace: 'if ((event.ctrlKey || event.metaKey) && event.key === "Enter") {',
    expectFailure: "输入法",
  },
  {
    id: "ime-shortcut-wrong-key",
    description: "快捷键守卫只拦截 Process 键，真实组合态 Enter 仍触发求值",
    find: 'if (event.isComposing || event.keyCode === 229) return;',
    replace: 'if (event.key === "Process") return;',
    expectFailure: "输入法",
  },
  {
    id: "ime-shortcut-exprA-only",
    description: "只在 exprA 上拦截组合期快捷键，其他输入框组合期间仍误触发求值",
    find: 'if (event.isComposing || event.keyCode === 229) return;',
    replace: 'if (event.isComposing && event.target?.id === "exprA") return;',
    expectFailure: "输入法",
  },
  {
    id: "print-theme-disabled",
    description: "打印媒体主题规则失效，打印时仍使用深色主题浅色文字",
    find: "@media print {",
    replace: "@media print and (min-width: 99999px) {",
    expectFailure: "打印媒体",
  },
  {
    id: "print-pre-no-wrap",
    description: "打印结果区不换行，长结果在纸张宽度上被截断/横向溢出",
    find: "white-space: pre-wrap; overflow-wrap: anywhere;",
    replace: "white-space: pre; overflow-wrap: normal;",
    expectFailure: "打印媒体",
  },
  {
    id: "print-button-dark-background",
    description: "打印按钮仍保留深色背景，深色文字在白底/深底间不可读",
    find: "button.run { background: #ffffff; color: #111111; border-color: #666666; }",
    replace: "button.run { border-color: #666666; }",
    expectFailure: "打印媒体",
  },
  {
    id: "print-selected-tab-theme-missing",
    description: "打印选中页签保留深色背景但文字改为深色，对比度不足",
    find: ".tab[aria-selected=\"true\"] { color: #111111; border-color: #555555; background: #f2f2f2; }",
    replace: ".tab[aria-selected=\"true\"] { color: #111111; }",
    expectFailure: "打印媒体",
  },
  {
    id: "forced-tab-selected-style-missing",
    description: "强制颜色模式选中页签退化为与未选中相同的边框/字重/下划线",
    find: '    .tab[aria-selected="true"] {\n      background: Canvas; color: CanvasText; border: 2px solid CanvasText; font-weight: 700; text-decoration: underline;\n    }',
    replace: '    .tab[aria-selected="true"] {\n      background: ButtonFace; color: ButtonText; border: 1px solid ButtonText; font-weight: 400; text-decoration: none;\n    }',
    expectFailure: "高对比度",
  },
  {
    id: "forced-tab-color-only",
    description: "强制颜色模式选中页签只靠 Highlight 填色区分，没有粗体/加粗边框/下划线非颜色线索",
    find: "background: Canvas; color: CanvasText; border: 2px solid CanvasText; font-weight: 700; text-decoration: underline;",
    replace: "background: Highlight; color: HighlightText; border: 1px solid ButtonText; font-weight: 400; text-decoration: none;",
    expectFailure: "高对比度",
  },
  {
    id: "forced-focus-outline-none",
    description: "强制颜色模式移除焦点轮廓，键盘焦点不可见",
    find: ":focus-visible { outline: 2px solid Highlight; outline-offset: 2px; }",
    replace: ":focus-visible { outline: none; outline-offset: 2px; }",
    expectFailure: "高对比度",
  },
  {
    id: "forced-disabled-opacity",
    description: "强制颜色模式禁用控件仍以透明度弱化，虚线非颜色线索失效",
    find: "color: GrayText; border-color: GrayText; border-style: dashed; opacity: 1;",
    replace: "color: GrayText; border-color: GrayText; border-style: dashed; opacity: .35;",
    expectFailure: "高对比度",
  },
  {
    id: "error-invalid-attr-missing",
    description: "出错字段不再设置 aria-invalid，辅助技术无法获知字段无效",
    find: 'field.setAttribute("aria-invalid", "true");',
    replace: "void field;",
    expectFailure: "字段错误语义",
  },
  {
    id: "error-describedby-missing",
    description: "出错字段不再关联 aria-describedby，无障碍树 description 为空",
    find: 'field.setAttribute("aria-describedby", "status");',
    replace: "void field;",
    expectFailure: "字段错误语义",
  },
  {
    id: "error-field-misattributed",
    description: "赋值错误被标记到表达式 A 而不是赋值输入框",
    find: 'if (text.startsWith("赋值") || text.startsWith("未知取值") || text.startsWith("未知四值")) return ["assign"];',
    replace: 'if (text.startsWith("赋值") || text.startsWith("未知取值") || text.startsWith("未知四值")) return ["exprA"];',
    expectFailure: "字段错误语义",
  },
  {
    id: "error-stale-invalid",
    description: "下一次操作开始前不清除旧 aria-invalid，成功修复后错误标记仍残留",
    find: "    if (!wasmReady) return;\n    clearFieldErrors();\n    try {",
    replace: "    if (!wasmReady) return;\n    try {",
    expectFailure: "字段错误语义",
  },
  {
    id: "tab-reselect-resets-fields",
    description: "重选当前页签不再提前返回，重置用户草稿并清除错误态",
    find: "  if (next === mode) return;\n",
    replace: "",
    expectFailure: "页签激活",
  },
  {
    id: "tab-reselect-clears-field-errors",
    description: "重选当前页签仍清除字段错误标记，破坏错误态幂等",
    find: "  if (next === mode) return;\n",
    replace: "  if (next === mode) { clearFieldErrors(); return; }\n",
    expectFailure: "页签激活",
  },
  {
    id: "mode-switch-stale-result",
    description: "切换模式后不清空旧结果，显示与当前模式不一致的过期输出",
    find: '    metaEl.textContent = "";\n    resultEl.textContent = "";',
    replace: '    metaEl.textContent = "";',
    expectFailure: "页签激活",
  },
  {
    id: "mode-switch-stale-meta",
    description: "切换模式后不清空旧 meta，过期语义标记残留",
    find: '    metaEl.textContent = "";\n    resultEl.textContent = "";',
    replace: '    resultEl.textContent = "";',
    expectFailure: "页签激活",
  },
  {
    id: "result-live-missing",
    description: "结果区缺少 aria-live，结果更新不进入活区播报",
    find: ' aria-live="polite" aria-atomic="true" aria-describedby="meta">',
    replace: ' aria-atomic="true" aria-describedby="meta">',
    expectFailure: "结果活区",
  },
  {
    id: "result-live-off",
    description: "结果区活区被关闭（aria-live=off），更新不播报",
    find: ' aria-live="polite" aria-atomic="true"',
    replace: ' aria-live="off" aria-atomic="true"',
    expectFailure: "结果活区",
  },
  {
    id: "result-atomic-missing",
    description: "结果区缺少 aria-atomic，整块结果更新只播报局部",
    find: ' aria-live="polite" aria-atomic="true" aria-describedby="meta">',
    replace: ' aria-live="polite" aria-describedby="meta">',
    expectFailure: "结果活区",
  },
  {
    id: "result-context-unlinked",
    description: "结果区不再关联 meta，无障碍树 description 丢失语义上下文",
    find: ' aria-atomic="true" aria-describedby="meta">',
    replace: ' aria-atomic="true">',
    expectFailure: "结果活区",
  },
  {
    id: "result-name-missing",
    description: "结果区失去可访问名称，活区 region 无可读标签",
    find: ' aria-label="求值结果" aria-live="polite"',
    replace: ' aria-live="polite"',
    expectFailure: "结果活区",
  },
  {
    id: "result-role-plain",
    description: "结果区不再是 region 角色，命名地标消失",
    find: '<pre id="result" role="region"',
    replace: '<pre id="result" role="group"',
    expectFailure: "结果活区",
  },
];

function materializeSite(siteDir, targetDir) {
  fs.copyFileSync(path.join(siteDir, "index.html"), path.join(targetDir, "index.html"));
  fs.cpSync(path.join(siteDir, "pkg"), path.join(targetDir, "pkg"), { recursive: true });
}

export async function runMutationGate({
  siteDir, page, corpus, oracleResults, fuzzCases = [], fuzzOracleResults = [], tempBase, log = () => {},
}) {
  const base = tempBase || process.env.TRIT_VERIFY_TMP || os.tmpdir();
  fs.mkdirSync(base, { recursive: true });
  const tempDir = fs.mkdtempSync(path.join(base, "mut-"));
  const originalHtml = fs.readFileSync(path.join(siteDir, "index.html"), "utf8");
  const tempIndex = path.join(tempDir, "index.html");
  const results = { baseline: null, mutants: [], controls: [] };
  try {
    materializeSite(siteDir, tempDir);

    const runArgs = {
      siteDir: tempDir, page, corpus, oracleResults, fuzzCases, fuzzOracleResults,
    };
    log("正控：原站在临时目录先跑一遍完整套件");
    const baseline = await runCoreVerification(runArgs);
    if (!baseline.passed) {
      throw new Error(`基线未通过，不能进入变异门：\n${baseline.failures.join("\n")}`);
    }
    results.baseline = { checks: baseline.checks };

    log("反控：篡改一条原生 oracle 结果，差分必须报错");
    const tamperedOracle = oracleResults.map((entry) => ({ ...entry }));
    if (!tamperedOracle[0]?.ok) throw new Error("首条 oracle 结果不是成功值，无法构造篡改控制");
    tamperedOracle[0] = { ok: true, value: `${tamperedOracle[0].value}!` };
    const tampered = await runCoreVerification({ ...runArgs, oracleResults: tamperedOracle });
    const tamperedText = tampered.failures.join("\n");
    if (tampered.passed || !tamperedText.includes("API 差分不一致")) {
      throw new Error(`反向控制失败：被篡改的 oracle 没有被 API 差分抓到。failures=${short(tamperedText)}`);
    }
    results.controls.push({ id: "oracle-tamper", killed: true, failure: tampered.failures[0] });

    if (fuzzCases.length > 0) {
      log("反控：篡改一条模糊 oracle 结果，FUZZ 差分必须报错");
      const tamperedFuzz = fuzzOracleResults.map((entry) => ({ ...entry }));
      const fuzzIndex = tamperedFuzz.findIndex((entry) => entry.ok);
      if (fuzzIndex < 0) throw new Error("模糊 oracle 没有成功结果，无法构造篡改控制");
      tamperedFuzz[fuzzIndex] = { ok: true, value: `${tamperedFuzz[fuzzIndex].value}!` };
      const fuzzOutcome = await runCoreVerification({ ...runArgs, fuzzOracleResults: tamperedFuzz });
      const fuzzText = fuzzOutcome.failures.join("\n");
      if (fuzzOutcome.passed || !fuzzText.includes("FUZZ 差分不一致")) {
        throw new Error(`反向控制失败：被篡改的模糊 oracle 没有被 FUZZ 差分抓到。failures=${short(fuzzText)}`);
      }
      results.controls.push({
        id: "fuzz-oracle-tamper",
        killed: true,
        failure: fuzzOutcome.failures.find((entry) => entry.includes("FUZZ 差分不一致")) || fuzzOutcome.failures[0],
      });
    }

    let index = 0;
    for (const mutant of MUTANTS) {
      index += 1;
      if (!originalHtml.includes(mutant.find)) {
        throw new Error(`变异 ${mutant.id} 找不到注入点：${short(mutant.find)}`);
      }
      const mutatedHtml = originalHtml.replace(mutant.find, mutant.replace);
      if (mutatedHtml === originalHtml) {
        throw new Error(`变异 ${mutant.id} 未改变 HTML`);
      }
      fs.writeFileSync(tempIndex, mutatedHtml, "utf8");
      log(`变异 ${index}/${MUTANTS.length}：${mutant.id}（${mutant.description}）`);
      let outcome;
      try {
        outcome = await runCoreVerification(runArgs);
      } finally {
        fs.writeFileSync(tempIndex, originalHtml, "utf8");
      }
      if (outcome.passed) {
        throw new Error(`变异存活：${mutant.id}（${mutant.description}）`);
      }
      const joined = outcome.failures.join("\n");
      if (!joined.includes(mutant.expectFailure)) {
        throw new Error(
          `变异 ${mutant.id} 被杀但未命中预期检查（期望包含 ${short(mutant.expectFailure)}）：${short(joined)}`,
        );
      }
      results.mutants.push({ id: mutant.id, killed: true, failure: outcome.failures[0] });
    }

    log("正控：恢复原站后再跑一遍，必须回到全绿");
    fs.writeFileSync(tempIndex, originalHtml, "utf8");
    const restored = await runCoreVerification(runArgs);
    if (!restored.passed) {
      throw new Error(`恢复原站后未通过：\n${restored.failures.join("\n")}`);
    }
    results.after = { checks: restored.checks };
    return { passed: true, ...results };
  } finally {
    try {
      fs.rmSync(tempDir, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 });
    } catch {
      // Windows 文件句柄偶尔延迟释放，临时目录留给系统清理。
    }
  }
}