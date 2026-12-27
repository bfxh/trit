// 前端验证呈现模式场景：打印媒体、强制颜色模式与字段级错误语义。
import { startStaticServer } from "./server.mjs";
import { analyzePng, contrastRatio, diffPng, pageVisualAudit, parseCssColor } from "./visual.mjs";
import { assertCleanPage, short } from "./suite_checks.mjs";
import { openReady } from "./suite_page.mjs";
export function modeScenarios({ siteDir, page, server, origin }) {
  return [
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
  ];
}
