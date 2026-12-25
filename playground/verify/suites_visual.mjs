// 前端验证视觉与内容安全场景：视觉对比度、文本间距、未受信内容渲染与输入法组合输入。
import {
  analyzePng, diffPng, pageFocusedControlAudit, pageVisualAudit, visualMathSelfTest,
} from "./visual.mjs";
import { assertCleanPage, short } from "./suite_checks.mjs";
import { openReady } from "./suite_page.mjs";
export function visualScenarios({ page, server, origin }) {
  return [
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
  ];
}
