// 前端验证无障碍与交互场景：键盘可达、无障碍树、纯键盘工作流与响应式布局。
import { assertCleanPage, short } from "./suite_checks.mjs";
import { openReady } from "./suite_page.mjs";
import { axSummary, sortedNames } from "./suite_tables.mjs";
export function a11yScenarios({ page, server, origin }) {
  return [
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
  ];
}
