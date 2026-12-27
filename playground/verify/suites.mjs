// 前端验证核心套件：真实 DOM 场景 + 浏览器/原生差分 + 故障注入 + 随机交互/无障碍/性能。

import { startStaticServer } from "./server.mjs";
import { makeChecker } from "./suite_checks.mjs";
import { coreScenarios } from "./suites_core.mjs";
import { a11yScenarios } from "./suites_a11y.mjs";
import { visualScenarios } from "./suites_visual.mjs";
import { modeScenarios } from "./suites_modes.mjs";
import { runtimeScenarios } from "./suites_runtime.mjs";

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

  const ctx = {
    siteDir, page, server, failServer, glueFailServer, slowServer, origin, slowOrigin,
    corpus, oracleResults, fuzzCases, fuzzOracleResults,
  };
  const scenarios = [
    ...coreScenarios(ctx),
    ...a11yScenarios(ctx),
    ...visualScenarios(ctx),
    ...modeScenarios(ctx),
    ...runtimeScenarios(ctx),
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
