// 视觉层验证：浏览器内计算样式审计（WCAG 对比度/状态样式/焦点环/禁用态）
// 与 Node 侧零依赖 PNG 解码、像素统计与截图差分。
import zlib from "node:zlib";

export function parseCssColor(value) {
  const text = String(value ?? "").trim();
  const match = text.match(/^rgba?\(([^)]+)\)$/i);
  if (!match) return null;
  const parts = match[1].trim().split(/[\s,/]+/).filter(Boolean).map(Number);
  if (parts.length < 3 || parts.length > 4 || parts.some((part) => !Number.isFinite(part))) return null;
  const [r, g, b, a = 1] = parts;
  if ([r, g, b].some((part) => part < 0 || part > 255) || a < 0 || a > 1) return null;
  return { r, g, b, a };
}

function channelToLinear(value) {
  const normalized = value / 255;
  return normalized <= 0.04045 ? normalized / 12.92 : ((normalized + 0.055) / 1.055) ** 2.4;
}

export function relativeLuminance({ r, g, b }) {
  return 0.2126 * channelToLinear(r) + 0.7152 * channelToLinear(g) + 0.0722 * channelToLinear(b);
}

export function contrastRatio(foreground, background) {
  const first = relativeLuminance(foreground);
  const second = relativeLuminance(background);
  return (Math.max(first, second) + 0.05) / (Math.min(first, second) + 0.05);
}

export function colorToHex({ r, g, b, a = 1 }) {
  const toHex = (value) => Math.round(value).toString(16).padStart(2, "0");
  const alpha = a >= 0.999 ? "" : toHex(Math.round(a * 255));
  return `#${toHex(r)}${toHex(g)}${toHex(b)}${alpha}`;
}

// 自检只验证纯数学与颜色解析，不依赖浏览器，防止对比度公式或解析器本身漂移。
export function visualMathSelfTest() {
  const cases = [];
  const check = (name, condition) => cases.push({ name, ok: !!condition });
  const black = { r: 0, g: 0, b: 0 };
  const white = { r: 255, g: 255, b: 255 };
  check("黑白对比度为 21", Math.abs(contrastRatio(white, black) - 21) < 1e-9);
  check("对比度与前后景顺序无关", Math.abs(contrastRatio(black, white) - contrastRatio(white, black)) < 1e-9);
  check("解析 rgb()", colorToHex(parseCssColor("rgb(11, 13, 16)")) === "#0b0d10");
  check("解析 rgba()", parseCssColor("rgba(123, 135, 150, 0.5)")?.a === 0.5);
  const panel = parseCssColor("rgb(18, 22, 27)");
  const oldPlaceholder = parseCssColor("rgb(93, 102, 115)");
  const newPlaceholder = parseCssColor("rgb(123, 135, 150)");
  check("旧占位符色低于 4.5:1", contrastRatio(oldPlaceholder, panel) < 4.5);
  check("新占位符色达到 4.5:1", contrastRatio(newPlaceholder, panel) >= 4.5);
  return { ok: cases.every((entry) => entry.ok), cases: cases.length, checks: cases };
}

// 在浏览器里执行：审计可见文本（含生成内容伪元素）、状态样式与禁用态；函数需完全自包含以便 CDP 序列化。
export function pageVisualAudit() {
  const parse = (value) => {
    const match = String(value || "").trim().match(/^rgba?\(([^)]+)\)$/i);
    if (!match) return null;
    const parts = match[1].trim().split(/[\s,/]+/).filter(Boolean).map(Number);
    if (parts.length < 3 || parts.length > 4 || parts.some((part) => !Number.isFinite(part))) return null;
    return { r: parts[0], g: parts[1], b: parts[2], a: parts.length > 3 ? parts[3] : 1 };
  };
  const blend = (foreground, background) => {
    const alpha = Math.max(0, Math.min(1, foreground.a));
    return {
      r: foreground.r * alpha + background.r * (1 - alpha),
      g: foreground.g * alpha + background.g * (1 - alpha),
      b: foreground.b * alpha + background.b * (1 - alpha),
      a: 1,
    };
  };
  const backgroundOf = (element) => {
    const layers = [];
    for (let node = element; node; node = node.parentElement) {
      const color = parse(getComputedStyle(node).backgroundColor);
      if (color && color.a > 0) layers.push(color);
      if (color && color.a >= 1) break;
    }
    let result = { r: 255, g: 255, b: 255, a: 1 };
    for (let index = layers.length - 1; index >= 0; index -= 1) {
      result = blend(layers[index], result);
    }
    return result;
  };
  const luminance = ({ r, g, b }) => {
    const linear = (value) => {
      const normalized = value / 255;
      return normalized <= 0.04045 ? normalized / 12.92 : ((normalized + 0.055) / 1.055) ** 2.4;
    };
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b);
  };
  const ratio = (foreground, background) => {
    const first = luminance(foreground);
    const second = luminance(background);
    return (Math.max(first, second) + 0.05) / (Math.min(first, second) + 0.05);
  };
  const hex = ({ r, g, b }) => `#${[r, g, b].map((value) => Math.round(value).toString(16).padStart(2, "0")).join("")}`;
  const cumulativeOpacity = (element) => {
    let opacity = 1;
    for (let node = element; node; node = node.parentElement) {
      const value = Number(getComputedStyle(node).opacity);
      if (Number.isFinite(value)) opacity *= value;
    }
    return opacity;
  };
  const describe = (element) => {
    if (element.id) return `#${element.id}`;
    const cls = (element.getAttribute("class") || "").trim().split(/\s+/).filter(Boolean)[0];
    return `${element.tagName.toLowerCase()}${cls ? `.${cls}` : ""}`;
  };
  const skipTags = new Set(["SCRIPT", "STYLE", "TEMPLATE", "NOSCRIPT", "OPTION", "OPTGROUP"]);
  const texts = [];
  for (const element of document.querySelectorAll("body *")) {
    if (skipTags.has(element.tagName)) continue;
    const style = getComputedStyle(element);
    if (style.display === "none" || style.visibility === "hidden" || Number(style.opacity) === 0) continue;
    const ownText = [...element.childNodes]
      .filter((node) => node.nodeType === 3)
      .map((node) => node.textContent.trim())
      .join(" ")
      .trim();
    if (!ownText || element.getClientRects().length === 0) continue;
    const background = backgroundOf(element);
    const opacity = cumulativeOpacity(element);
    const foreground = parse(style.color) || { r: 0, g: 0, b: 0, a: 1 };
    const effective = blend({ ...foreground, a: foreground.a * opacity }, background);
    const fontSize = parseFloat(style.fontSize);
    const fontWeight = Number(style.fontWeight) || (style.fontWeight === "bold" ? 700 : 400);
    const large = fontSize >= 24 || (fontSize >= 18.66 && fontWeight >= 700);
    const disabled = !!element.closest(":disabled") || !!element.closest('[aria-disabled="true"]');
    texts.push({
      kind: "text",
      target: describe(element),
      text: ownText.replace(/\s+/g, " ").slice(0, 32),
      ratio: +ratio(effective, background).toFixed(2),
      threshold: large ? 3 : 4.5,
      fg: hex(effective),
      bg: hex(background),
      fontSize,
      fontWeight,
      disabled,
    });
  }
  const placeholderHost = document.getElementById("result");
  if (placeholderHost) {
    const saved = placeholderHost.textContent;
    let snapshot = null;
    try {
      placeholderHost.textContent = "";
      const before = getComputedStyle(placeholderHost, "::before");
      snapshot = { content: before.content, color: before.color, fontSize: parseFloat(before.fontSize) };
    } finally {
      placeholderHost.textContent = saved;
    }
    const content = String(snapshot?.content || "");
    if (snapshot && content && content !== "none" && content !== "normal" && content !== '""') {
      const background = backgroundOf(placeholderHost);
      const raw = parse(snapshot.color) || { r: 0, g: 0, b: 0, a: 1 };
      const opacity = cumulativeOpacity(placeholderHost);
      const effective = blend({ ...raw, a: raw.a * opacity }, background);
      texts.push({
        kind: "pseudo",
        target: "#result::before",
        text: content.replace(/^"|"$/g, ""),
        ratio: +ratio(effective, background).toFixed(2),
        threshold: 4.5,
        fg: hex(effective),
        bg: hex(background),
        fontSize: snapshot.fontSize || 13.5,
        fontWeight: 400,
        disabled: false,
      });
    }
  }
  const styleOf = (id) => {
    const element = document.getElementById(id);
    if (!element) return null;
    const style = getComputedStyle(element);
    return {
      id,
      color: style.color,
      backgroundColor: style.backgroundColor,
      borderColor: style.borderTopColor,
      opacity: Number(style.opacity),
      cursor: style.cursor,
      disabled: !!element.disabled,
    };
  };
  const styleIds = ["algebra", "atpg-algebra", "btn-eval", "btn-table", "btn-equiv", "btn-atpg", "tab3", "tab4", "status"];
  return {
    viewport: { width: innerWidth, height: innerHeight },
    wasm: document.body.dataset.wasm ?? null,
    mode: document.body.dataset.mode ?? null,
    texts,
    styles: Object.fromEntries(styleIds.map((id) => [id, styleOf(id)])),
  };
}

// 在浏览器里执行：读取当前键盘焦点控件的可见轮廓，并计算轮廓色相对相邻背景的对比度。
export function pageFocusedControlAudit() {
  const parse = (value) => {
    const match = String(value || "").trim().match(/^rgba?\(([^)]+)\)$/i);
    if (!match) return null;
    const parts = match[1].trim().split(/[\s,/]+/).filter(Boolean).map(Number);
    if (parts.length < 3 || parts.length > 4 || parts.some((part) => !Number.isFinite(part))) return null;
    return { r: parts[0], g: parts[1], b: parts[2], a: parts.length > 3 ? parts[3] : 1 };
  };
  const blend = (foreground, background) => {
    const alpha = Math.max(0, Math.min(1, foreground.a));
    return {
      r: foreground.r * alpha + background.r * (1 - alpha),
      g: foreground.g * alpha + background.g * (1 - alpha),
      b: foreground.b * alpha + background.b * (1 - alpha),
      a: 1,
    };
  };
  const backgroundOf = (element) => {
    const layers = [];
    for (let node = element; node; node = node.parentElement) {
      const color = parse(getComputedStyle(node).backgroundColor);
      if (color && color.a > 0) layers.push(color);
      if (color && color.a >= 1) break;
    }
    let result = { r: 255, g: 255, b: 255, a: 1 };
    for (let index = layers.length - 1; index >= 0; index -= 1) {
      result = blend(layers[index], result);
    }
    return result;
  };
  const luminance = ({ r, g, b }) => {
    const linear = (value) => {
      const normalized = value / 255;
      return normalized <= 0.04045 ? normalized / 12.92 : ((normalized + 0.055) / 1.055) ** 2.4;
    };
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b);
  };
  const ratio = (foreground, background) => {
    const first = luminance(foreground);
    const second = luminance(background);
    return (Math.max(first, second) + 0.05) / (Math.min(first, second) + 0.05);
  };
  const hex = ({ r, g, b }) => `#${[r, g, b].map((value) => Math.round(value).toString(16).padStart(2, "0")).join("")}`;
  const element = document.activeElement;
  if (!element) return null;
  const style = getComputedStyle(element);
  const adjacent = backgroundOf(element.parentElement || element);
  const raw = parse(style.outlineColor) || { r: 0, g: 0, b: 0, a: 1 };
  const outline = blend(raw, adjacent);
  return {
    id: element.id || null,
    tag: element.tagName,
    outlineStyle: style.outlineStyle,
    outlineWidth: parseFloat(style.outlineWidth) || 0,
    outlineColor: hex(outline),
    adjacentBackground: hex(adjacent),
    ratio: +ratio(outline, adjacent).toFixed(2),
  };
}

function paeth(a, b, c) {
  const p = a + b - c;
  const pa = Math.abs(p - a);
  const pb = Math.abs(p - b);
  const pc = Math.abs(p - c);
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

// 零依赖 PNG 解码：只接受 8-bit RGB/RGBA、非隔行（CDP Page.captureScreenshot 的实际输出）。
export function decodePng(buffer) {
  if (!Buffer.isBuffer(buffer)) buffer = Buffer.from(buffer);
  const signature = [137, 80, 78, 71, 13, 10, 26, 10];
  if (buffer.length < 8 || signature.some((byte, index) => buffer[index] !== byte)) {
    throw new Error("PNG 签名不正确");
  }
  let offset = 8;
  let header = null;
  const idat = [];
  while (offset + 12 <= buffer.length) {
    const length = buffer.readUInt32BE(offset);
    const type = buffer.toString("ascii", offset + 4, offset + 8);
    const dataStart = offset + 8;
    if (dataStart + length + 4 > buffer.length) throw new Error(`PNG 块 ${type} 长度越界`);
    if (type === "IHDR") {
      header = {
        width: buffer.readUInt32BE(dataStart),
        height: buffer.readUInt32BE(dataStart + 4),
        bitDepth: buffer[dataStart + 8],
        colorType: buffer[dataStart + 9],
        compression: buffer[dataStart + 10],
        filter: buffer[dataStart + 11],
        interlace: buffer[dataStart + 12],
      };
    } else if (type === "IDAT") {
      idat.push(buffer.subarray(dataStart, dataStart + length));
    } else if (type === "IEND") {
      break;
    }
    offset = dataStart + length + 4;
  }
  if (!header) throw new Error("PNG 缺少 IHDR");
  if (header.bitDepth !== 8) throw new Error(`不支持的 PNG 位深：${header.bitDepth}`);
  if (header.colorType !== 2 && header.colorType !== 6) throw new Error(`不支持的 PNG 颜色类型：${header.colorType}`);
  if (header.compression !== 0 || header.filter !== 0) throw new Error("不支持的 PNG 压缩/过滤方式");
  if (header.interlace !== 0) throw new Error("不支持隔行 PNG");
  if (header.width <= 0 || header.height <= 0) throw new Error("PNG 尺寸无效");
  const channels = header.colorType === 6 ? 4 : 3;
  const stride = header.width * channels;
  const raw = zlib.inflateSync(Buffer.concat(idat));
  if (raw.length < header.height * (stride + 1)) {
    throw new Error(`PNG 数据长度不足：期望至少 ${header.height * (stride + 1)}，实际 ${raw.length}`);
  }
  const data = Buffer.alloc(header.height * stride);
  for (let y = 0; y < header.height; y += 1) {
    const rowStart = y * (stride + 1);
    const filter = raw[rowStart];
    const source = raw.subarray(rowStart + 1, rowStart + 1 + stride);
    const row = data.subarray(y * stride, (y + 1) * stride);
    const previous = y > 0 ? data.subarray((y - 1) * stride, y * stride) : null;
    for (let x = 0; x < stride; x += 1) {
      const left = x >= channels ? row[x - channels] : 0;
      const up = previous ? previous[x] : 0;
      const upLeft = previous && x >= channels ? previous[x - channels] : 0;
      let value;
      if (filter === 0) value = source[x];
      else if (filter === 1) value = source[x] + left;
      else if (filter === 2) value = source[x] + up;
      else if (filter === 3) value = source[x] + ((left + up) >> 1);
      else if (filter === 4) value = source[x] + paeth(left, up, upLeft);
      else throw new Error(`不支持的 PNG 行过滤类型：${filter}`);
      row[x] = value & 0xff;
    }
  }
  return { width: header.width, height: header.height, channels, data };
}

// 像素统计：颜色数（量化到 12-bit）、亮度均值/方差、亮像素占比；用于证明页面真的被绘制且不是空白。
export function analyzePng(buffer) {
  const image = decodePng(buffer);
  const { width, height, channels, data } = image;
  const pixels = width * height;
  const colors = new Set();
  let sum = 0;
  let sumSquares = 0;
  let bright = 0;
  for (let index = 0; index < pixels; index += 1) {
    const offset = index * channels;
    const r = data[offset];
    const g = data[offset + 1];
    const b = data[offset + 2];
    colors.add(((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4));
    const luminance = relativeLuminance({ r, g, b });
    sum += luminance;
    sumSquares += luminance * luminance;
    if (luminance > 0.15) bright += 1;
  }
  const mean = sum / pixels;
  const variance = Math.max(0, sumSquares / pixels - mean * mean);
  return {
    width,
    height,
    channels,
    pixels,
    distinctColors: colors.size,
    meanLuminance: +mean.toFixed(4),
    stdLuminance: +Math.sqrt(variance).toFixed(4),
    brightFraction: +(bright / pixels).toFixed(4),
  };
}

// 两张同尺寸截图的像素差：逐像素比较 RGB 最大通道差，超过阈值的计入 changed。
export function diffPng(firstPng, secondPng, threshold = 16) {
  const first = decodePng(firstPng);
  const second = decodePng(secondPng);
  if (first.width !== second.width || first.height !== second.height) {
    throw new Error(`截图尺寸不一致：${first.width}x${first.height} vs ${second.width}x${second.height}`);
  }
  const pixels = first.width * first.height;
  let changed = 0;
  let maxDelta = 0;
  for (let index = 0; index < pixels; index += 1) {
    const a = index * first.channels;
    const b = index * second.channels;
    const delta = Math.max(
      Math.abs(first.data[a] - second.data[b]),
      Math.abs(first.data[a + 1] - second.data[b + 1]),
      Math.abs(first.data[a + 2] - second.data[b + 2]),
    );
    if (delta > maxDelta) maxDelta = delta;
    if (delta > threshold) changed += 1;
  }
  return {
    width: first.width,
    height: first.height,
    pixels,
    changed,
    ratio: +(changed / pixels).toFixed(4),
    maxDelta,
  };
}