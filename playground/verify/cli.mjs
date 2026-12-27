#!/usr/bin/env node
// Trit 前端验证入口：真实浏览器 + WASM 产物差分 + DOM 场景 + 变异门。
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

import { discoverBrowsers, launchBrowser } from "./cdp.mjs";
import { buildCorpus } from "./corpus.mjs";
import { PageDriver } from "./driver.mjs";
import { buildFuzzCorpus, DEFAULT_FUZZ_COUNT, FUZZ_SEEDS } from "./fuzz.mjs";
import { runMutationGate } from "./mutants.mjs";
import { runNativeOracle } from "./oracle.mjs";
import { runCoreVerification } from "./suites.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(HERE, "..", "..");

function usage() {
  return `用法：node playground/verify/cli.mjs [选项]

选项：
  --build            先调用 wasm-pack 构建 crates/trit-wasm 到 playground/pkg
  --site <dir>       指定要验证的站点目录（默认：playground）
  --browser <path>   指定浏览器可执行文件，可重复传入组成矩阵（默认自动发现全部 Edge/Chrome）
  --repeat <n>       同一套件重复跑 n 轮（默认 1；CI 用 2）
  --fuzz <n>         固定种子差分模糊用例数（默认 ${DEFAULT_FUZZ_COUNT}；0 关闭）
  --mutation         追加反向证明：单点缺陷变异门 + oracle 篡改控制
  --report <file>    把结果写成 JSON 报告
  --work-dir <dir>   浏览器 profile 与变异临时目录（默认仓库内 .frontend-verify-tmp）
  --help             显示本帮助

退出码：0 通过；1 验证失败；2 用法/环境错误。`;
}

function parseArgs(argv) {
  const options = {
    build: false,
    site: path.join(REPO_ROOT, "playground"),
    browsers: [],
    repeat: 1,
    fuzz: DEFAULT_FUZZ_COUNT,
    mutation: false,
    report: undefined,
    workDir: path.join(REPO_ROOT, ".frontend-verify-tmp"),
    help: false,
  };
  const needValue = (index, flag) => {
    const value = argv[index + 1];
    if (value === undefined || value.startsWith("--")) {
      throw new Error(`${flag} 缺少参数`);
    }
    return value;
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--build") options.build = true;
    else if (arg === "--mutation") options.mutation = true;
    else if (arg === "--help" || arg === "-h") options.help = true;
    else if (arg === "--site") {
      options.site = path.resolve(process.cwd(), needValue(i, arg));
      i += 1;
    } else if (arg === "--browser") {
      options.browsers.push(needValue(i, arg));
      i += 1;
    } else if (arg === "--repeat") {
      options.repeat = Number(needValue(i, arg));
      i += 1;
    } else if (arg === "--fuzz") {
      options.fuzz = Number(needValue(i, arg));
      i += 1;
    } else if (arg === "--report") {
      options.report = path.resolve(process.cwd(), needValue(i, arg));
      i += 1;
    } else if (arg === "--work-dir") {
      options.workDir = path.resolve(process.cwd(), needValue(i, arg));
      i += 1;
    } else {
      throw new Error(`未知参数：${arg}`);
    }
  }
  if (!Number.isInteger(options.repeat) || options.repeat < 1 || options.repeat > 20) {
    throw new Error("--repeat 需要 1..20 的整数");
  }
  if (!Number.isInteger(options.fuzz) || options.fuzz < 0 || options.fuzz > 5000) {
    throw new Error("--fuzz 需要 0..5000 的整数");
  }
  return options;
}

function requirePrerequisites(siteDir) {
  const required = [
    path.join(siteDir, "index.html"),
    path.join(siteDir, "pkg", "trit_wasm.js"),
    path.join(siteDir, "pkg", "trit_wasm_bg.wasm"),
  ];
  const missing = required.filter((file) => !fs.existsSync(file));
  if (missing.length > 0) {
    throw new Error(`站点缺少文件：${missing.join("、")}。先运行 --build，或执行 wasm-pack build crates/trit-wasm --target web --release --out-dir playground/pkg。`);
  }
}

function buildWasm() {
  console.log("[frontend-verify] 构建 WASM 包（wasm-pack --target web --release）");
  const outDir = path.join(REPO_ROOT, "playground", "pkg");
  const result = spawnSync(
    "wasm-pack",
    ["build", "--target", "web", "--release", "--out-dir", outDir],
    {
      cwd: path.join(REPO_ROOT, "crates", "trit-wasm"),
      stdio: "inherit",
      env: process.env,
      shell: process.platform === "win32",
    },
  );
  if (result.error) throw new Error(`启动 wasm-pack 失败：${result.error.message}`);
  if (result.status !== 0) throw new Error(`wasm-pack 构建失败（退出码 ${result.status}）`);
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  if (options.help) {
    console.log(usage());
    return 0;
  }
  if (Number(process.versions.node.split(".")[0]) < 22 || typeof WebSocket === "undefined") {
    throw new Error(`需要 Node >= 22（自带 WebSocket）；当前 ${process.version}`);
  }
  if (options.build) buildWasm();
  requirePrerequisites(options.site);

  const corpus = buildCorpus();
  const fuzzCases = buildFuzzCorpus({ total: options.fuzz });
  console.log(`[frontend-verify] 语料 ${corpus.length} 条 + 固定种子模糊 ${fuzzCases.length} 条（${FUZZ_SEEDS.length} 个种子）；计算原生 oracle…`);
  const oracleResults = runNativeOracle(
    REPO_ROOT,
    [...corpus, ...fuzzCases].map(({ op, args }) => ({ op, args })),
  );
  const fuzzOracleResults = oracleResults.splice(corpus.length);
  const strictBrowsers = options.browsers.length > 0 || Boolean(process.env.TRIT_BROWSER);
  const browserExecutables = discoverBrowsers(options.browsers.length > 0 ? options.browsers : undefined);
  fs.mkdirSync(options.workDir, { recursive: true });
  const report = {
    site: options.site,
    corpus: corpus.length,
    fuzz: {
      count: fuzzCases.length,
      seeds: FUZZ_SEEDS.map((seed) => `0x${seed.toString(16)}`),
    },
    repeat: options.repeat,
    browsers: [],
    skippedBrowsers: [],
    runs: [],
    mutation: null,
    passed: false,
  };
  let exitCode = 0;
  console.log(`[frontend-verify] 浏览器矩阵（${browserExecutables.length} 个）：${browserExecutables.map((exe) => path.basename(exe)).join("、")}`);
  for (let browserIndex = 0; browserIndex < browserExecutables.length; browserIndex += 1) {
    const executable = browserExecutables[browserIndex];
    const label = path.basename(executable);
    console.log(`[frontend-verify] 浏览器 ${browserIndex + 1}/${browserExecutables.length}：${label}`);
    let runtime;
    try {
      runtime = await launchBrowser({ executable, tempBase: options.workDir });
    } catch (error) {
      if (strictBrowsers) throw error;
      const message = error?.message || String(error);
      report.skippedBrowsers.push({ name: label, executable, error: message });
      console.warn(`[frontend-verify] 跳过无法启动的自动发现浏览器 ${label}：${message}`);
      continue;
    }
    const primary = report.browsers.length === 0;
    let page;
    const browserReport = {
      name: label,
      executable,
      product: null,
      userAgent: null,
      runs: [],
      passed: true,
    };
    try {
      const connection = await runtime.openPage();
      page = new PageDriver(connection);
      await page.enable();
      const info = await page.browserInfo();
      browserReport.product = info.product;
      browserReport.userAgent = info.userAgent;
      for (let round = 1; round <= options.repeat; round += 1) {
        console.log(`[frontend-verify] ${label} 第 ${round}/${options.repeat} 轮`);
        const result = await runCoreVerification({
          siteDir: options.site, page, corpus, oracleResults, fuzzCases, fuzzOracleResults,
        });
        const run = {
          browser: label,
          round,
          passed: result.passed,
          checks: result.checks,
          failures: result.failures,
          metrics: result.metrics,
        };
        report.runs.push(run);
        browserReport.runs.push({
          round,
          passed: result.passed,
          checks: result.checks,
          failures: result.failures,
          metrics: result.metrics,
        });
        if (!result.passed) {
          exitCode = 1;
          browserReport.passed = false;
          continue;
        }
        const perf = result.metrics?.performance?.measured;
        const perfText = perf ? `；ready=${perf.readyMs}ms，eval≈${perf.evalAvgMs}ms` : "";
        console.log(`[frontend-verify] ${label} 第 ${round} 轮通过：${result.checks} 项检查${perfText}`);
      }
      report.browsers.push(browserReport);
      if (!browserReport.passed) {
        console.error(`[frontend-verify] ${label} 失败：`);
        for (const run of browserReport.runs) {
          for (const failure of run.failures) console.error(`  - [${label} 第 ${run.round} 轮] ${failure}`);
        }
        exitCode = 1;
      }

      if (primary && browserReport.passed && options.mutation) {
        console.log(`[frontend-verify] 反向证明：变异门 + oracle 篡改控制（主浏览器 ${label}）`);
        const mutation = await runMutationGate({
          siteDir: options.site,
          page,
          corpus,
          oracleResults,
          fuzzCases,
          fuzzOracleResults,
          tempBase: options.workDir,
          log: (message) => console.log(`[frontend-verify] ${message}`),
        });
        report.mutation = { browser: label, ...mutation };
        console.log(`[frontend-verify] 变异门通过（${label}）：基线 ${mutation.baseline.checks} 项检查；杀死 ${mutation.mutants.length}/${mutation.mutants.length} 个变异；恢复后 ${mutation.after.checks} 项检查全绿`);
      }
    } finally {
      page?.cdp.close();
      runtime.stop();
    }
  }

  if (report.browsers.length === 0) {
    exitCode = 1;
    console.error("[frontend-verify] 没有浏览器成功完成验证");
  }
  report.passed = exitCode === 0
    && report.browsers.length > 0
    && report.browsers.length + report.skippedBrowsers.length === browserExecutables.length
    && report.browsers.every((entry) => entry.passed)
    && (!options.mutation || report.mutation?.passed === true);
  if (options.report) {
    fs.writeFileSync(options.report, `${JSON.stringify(report, null, 2)}\n`, "utf8");
  }
  if (report.passed) {
    const skippedText = report.skippedBrowsers.length > 0 ? `；跳过 ${report.skippedBrowsers.length} 个无法启动的自动发现浏览器` : "";
    const fuzzText = fuzzCases.length > 0 ? ` + 模糊 ${fuzzCases.length} 条` : "";
    console.log(`FRONTEND VERIFY: PASS（${corpus.length} 条差分用例${fuzzText} × ${options.repeat} 轮 × ${report.browsers.length} 个浏览器${skippedText}${report.mutation ? `；${report.mutation.mutants.length} 个变异全部被杀` : ""}）`);
  } else {
    console.error("FRONTEND VERIFY: FAIL");
  }
  return report.passed ? 0 : 1;
}

main()
  .then((code) => {
    process.exitCode = code;
  })
  .catch((error) => {
    console.error(`[frontend-verify] ${error?.message || error}`);
    process.exitCode = 2;
  });