#!/usr/bin/env python3
"""高危门：并发 / 内存面的编译期静态门禁，比 rustc + clippy 更狠、且按设计分级。

设计原则（三档，见 docs/security/HAZARD-POLICY.md）：
- **放行**：提高能力上限、且有成文防护的高危原语（如 SIMD GEMV 的裸指针、
  `unsafe impl Send/Sync` 的池指针）——登记在 ALLOW 表里，每条带设计理由；
- **有条件**：允许使用，但必须伴随成文不变量（`# Safety` / SAFETY 注释）；
- **禁止**：不带来上限收益的高危（`static mut`、`transmute`）——零放行条目。
比 rustc / clippy 狠在哪：rustc 保证内存安全的地板，本门把**仓库的设计决策**
钉成清单——清单外的每个高危匹配都是红，清单内每条都要有「为什么值得」。

边界（不猜）：这是源码级文本门（先剥注释/字符串/char 字面量再匹配），不是类型
系统；它补充 rustc/clippy/trit-unsafe，不替代。匹配不到的东西不等于不存在。
产品代码（crates/*/src）是门；`#[cfg(test)]` 与 tests/ 里的演练只计数不拦截。

用法：
    python scripts/hazard_gate.py              # 检查（默认严格）
    python scripts/hazard_gate.py --json       # JSON 报告
    python scripts/hazard_gate.py --self-test  # 正例 + 逐项反证
"""

from __future__ import annotations

import json
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# ---------------------------------------------------------------------------
# 放行清单：文件 → 设计理由。新增高危用法必须在这里登记理由，否则红。
# ---------------------------------------------------------------------------
ALLOW_RAW_MEMORY: dict[str, str] = {
    "crates/trit-gpu-raw/src/mv_raw.rs": "常驻多值 readback：read_words 调用前已完成提交并看到 marker/fence，Buf.mapped 是 host-visible coherent 映射，len 是同缓冲容量内的 u32 字数；现场带 SAFETY 注释",
    "crates/trit-ops/src/gemv.rs": (
        "SIMD GEMV 内核（15.8× f32 的上限来源）：from_raw_parts 的长度不变量"
        "由分配处的 padded 布局保证，指针以行为单位推进，SAFETY 注释在每个"
        "unsafe 块上方"
    ),
    "crates/trit-ops/src/simd.rs": (
        "AVX 行点积内核：target_feature + 显式长度参数，调用方"
        "is_x86_feature_detected 运行时探测"
    ),
    "crates/trit-ops/src/bench.rs": (
        "SIMD 内核的对照基准：复用与内核相同的裸指针内存布局，保证测的是"
        "同一条路径（不含用户可触达的 API）"
    ),
    "crates/trit-dot/src/lib.rs": (
        "POPCNT 位并行点积：target_feature 函数 + 调用方运行时探测"
    ),
    "crates/trit-mmap/src/lib.rs": (
        "只读文件映射：from_raw_parts 的指针来自成功的 mmap/CreateFileMapping，"
        "长度与映射一致；结构体 Drop 恰好释放一次；映射建立后文件被外部改写属未定义行为"
        "（crate 文档写死这一安全边界）"
    ),
    "crates/trit-gpu-raw/src/infer.rs": "原生 Vulkan 零拷贝回读：staging_out 是 host-visible coherent 映射，长度 out_len 与缓冲大小绑定不变；GPU 完成标记经 Acquire fence 确认可见后才读取并允许下一轮覆写 staging_in；双槽命令缓冲各持 fence，复用某槽前须确认其上一轮（两步前的提交）已信号，同槽命令缓冲无并发使用，staging_out 在下一轮提交前已读完", "crates/trit-gpu-raw/src/out.rs": "原生 Vulkan 分块回读：staging_out 为 host-visible coherent 映射，单块长度由 out_len/4 与最后块余量固定且不越界；每块先等 GPU marker 与 event 确认落盘，再按 Acquire 规则拷贝，块间不重叠，入口 fence 保证下一轮提交前不覆写",
    "crates/trit-orch/src/shadow/store.rs": (
        "影子索引：锚点更新失败时把已追加的行截断回 previous_len 并 sync_all，"
        "属文件回滚不变量（不涉内存映射），下一次写会重读尾部长度"
    ),
    "crates/trit-orch/src/trace_store/commit.rs": (
        "轨迹提交：同一事务内写入后锚点失败即截断回 previous_len 并 sync_all，"
        "回滚语义由 WAL/锚点恢复兜底；不涉内存映射"
    ),
    "crates/trit-wspace/src/cli/lock.rs": (
        "CLI 写锁的持有者诊断回写：只有 try_lock 成功之后才 rewind + set_len(0)，"
        "此刻 .lock 由本句柄独占，截断是为了不留下上一任更长内容的尾巴；不涉内存映射"
    ),
}

ALLOW_SEND_SYNC: dict[str, str] = {
    "crates/trit-mmap/src/lib.rs": (
        "只读映射视图：没有内部可变性，多线程共享等价于共享 &[u8]；"
        "文件与映射句柄仅由本结构体持有并在 Drop 释放一次"
    ),
    "crates/trit-ops/src/pool/rows.rs": (
        "Ptr<T> 裸指针包装：只在 par_rows_mut 内按行切分使用，无重叠写，"
        "Pool::run 返回前全部 worker join（完整屏障）——并行 GEMV 的上限来源"
    ),
}

ALLOW_TARGET_FEATURE: dict[str, str] = {
    "crates/trit-simd/src/lib.rs": (
        "popcount/Hamming 派发：每个 target_feature 函数只在 is_x86_feature_detected!"
        "（或 aarch64 必选 NEON）之后调用；AVX512 模块由 build.rs 按 rustc ≥1.89 才编译"
    ),
    "crates/trit-ops/src/simd.rs": "AVX 内核（见 raw-memory 条目）",
    "crates/trit-ops/src/gemv.rs": "AVX/FMA 内核（见 raw-memory 条目）",
    "crates/trit-dot/src/lib.rs": "POPCNT 内核（见 raw-memory 条目）",
    "crates/trit-train/src/plane/backward.rs": (
        "位平面反向 dX：三个 AVX2 函数只在 has_avx2() 的 is_x86_feature_detected! "
        "之后调用；列数 <8 或尾部走标量，非 x86_64 不编译 SIMD 模块"
    ),
    "crates/trit-train/src/plane/fused.rs": (
        "SGD 融合量化点积：AVX2 内核只在 has_avx2() 的 is_x86_feature_detected! "
        "之后调用；列数 <8 或尾部走标量，非 x86_64 不编译 SIMD 模块"
    ),
    "crates/trit-train/src/plane/fused/backward.rs": (
        "反向量化单遍：AVX2 dX/qdot 内核只在 has_avx2() 的 is_x86_feature_detected! "
        "之后调用；列数 <8 或尾部走标量，非 x86_64 不编译 SIMD 模块"
    ),
    "crates/trit-train/src/plane/fused/backward_step.rs": (
        "带梯度 SGD 单遍：AVX2 dX/qdot/STE 更新内核只在 has_avx2() 的 is_x86_feature_detected! "
        "之后调用；列数 <8 或尾部走标量，非 x86_64 不编译 SIMD 模块"
    ),
    "crates/trit-train/src/plane/fused/adam_step.rs": (
        "Adam 单遍：AVX2 dX/qdot/Adam 更新内核与 hsum 只在 has_avx2() 的 "
        "is_x86_feature_detected! 之后调用；列数 <8 或尾部走标量，"
        "非 x86_64 不编译 SIMD 模块"
    ),
    "crates/trit-train/src/plane/fused/forward_step/step.rs": (
        "SGD 整步 AVX2 内核：只由 forward_step::train_step 在 has_avx2() 的 "
        "is_x86_feature_detected! 之后调用；列数 <8 或尾部走标量，"
        "非 x86_64 不编译该模块"
    ),
    "crates/trit-train/src/plane/fused/adam_step/q_sign.rs": (
        "Adam q 符号阈值：AVX2 掩码内核只在 adam_step 的 has_avx2() 分支内调用；"
        "阈值附近回退原除法量化；非 x86_64 不编译"
    ),
    "crates/trit-train/src/plane/pack.rs": (
        "位平面打包 from_latent：AVX2 内核只在 has_avx2() 的 "
        "is_x86_feature_detected! 之后调用；列数 <8 或尾部走标量，"
        "非 x86_64 不编译 SIMD 模块"
    ),
    "crates/trit-train/src/dense/row.rs": (
        "dW 融合更新：AVX2 update_row 只在 has_avx2() 的 "
        "is_x86_feature_detected! 之后调用；列数 <8 或尾部走标量，"
        "非 x86_64 不编译 SIMD 模块"
    ),
    "crates/trit-train/src/layer/adam/support.rs": (
        "测试参考旧 Adam dW：AVX2 update_row 只在 has_avx2() 的 "
        "is_x86_feature_detected! 之后调用；整个模块只在 cfg(test)+x86_64 编译，"
        "列数 <8 或尾部走标量"
    ),
}

ALLOW_RELAXED: dict[str, str] = {
    "crates/trit-immune/src/sync/tcp/keyring/serve/accept.rs": (
        "已处理连接计数：`fetch_add` 只在连接线程里累加，唯一读点在 `thread::scope` 返回之后，"
        "而 scope 收尾会 join 所有线程（join 自带 happens-before），所以这个原子只做计数、"
        "不承担任何可见性顺序；换成 SeqCst 只是白付屏障钱"
    ),
    "crates/trit-ops/src/pool.rs": (
        "线程数配置与完成计数：单变量、无同步依赖，Relaxed 是教科书正确选择"
    ),
    "crates/trit-ops/src/pool/global.rs": (
        "全局池线程数是纯配置读取：首次 get_or_init 前写入，之后只读，"
        "不承担任何 happens-before；从 pool.rs 拆出后沿用同一放行"
    ),
    "crates/trit-wspace/src/cli/cli_mcp/http.rs": (
        "会话 id 序号：fetch_add 只为同进程内生成不重复的会话 id，"
        "唯一性只依赖原子性，不承担跨线程可见性顺序"
    ),
    "crates/trit-wspace/src/mcp/metrics.rs": (
        "MCP 指标：requests/notifications/parse_errors/in_flight/max_in_flight 只做计数与"
        "观测读数，线程间不靠这些原子建立 happens-before，Relaxed 足够"
    ),
    "crates/trit-wspace/examples/mcp_bench.rs": (
        "MCP 基准的输出字节汇总只做计数；基准结束前由主线程读取，不承担同步"
    ),
    "crates/trit-orch/src/effects/persist.rs": (
        "SAVE_SEQ 只为台账原子写生成唯一临时名；Relaxed 只用于计数，不承担同步"
    ),
    "crates/trit-count/examples/matching_alloc_probe.rs": (
        "分配口径探针（example，不在产品路径）：三个 AtomicU64 只做 alloc/free 的次数与"
        "字节累加，读数只依赖 fetch_add 自身的原子性与 main 的单线程顺序，"
        "不用于任何跨线程同步或可见性屏障"
    ),
    "crates/trit-orch/src/bin/cli_finish/nonce.rs": (
        "nonce 序号：只要求 fetch_add 的原子性以生成唯一临时名，"
        "不承担跨线程可见性顺序"
    ),
    "crates/trit-orch/src/effects/persist/backup.rs": (
        "SAVE_SEQ 序号：为原子写生成唯一临时名，Relaxed 只做计数"
    ),
    "crates/trit-orch/src/shadow/store.rs": (
        "SEQ 序号：影子索引临时文件名的唯一性，不承担同步"
    ),
    "crates/trit-orch/src/trace_store/anchor.rs": (
        "SEQ 序号：锚点临时文件名的唯一性，不承担同步"
    ),
    "crates/trit-orch/src/trace_store/legacy.rs": (
        "SEQ 序号：旧格式迁移的临时文件命名，不承担同步"
    ),
    "crates/trit-orch/src/trace_store/watermark.rs": (
        "SEQ 序号：水位文件临时命名，不承担同步"
    ),
    "crates/trit-orch/src/tritdb_backend/cas_anchor.rs": (
        "SEQ 序号：CAS 锚点临时命名，不承担同步"
    ),
}

# ---------------------------------------------------------------------------

ALLOW_LOCK_POISON_EXPECT: dict[str, str] = {
    "crates/trit-build/src/parallel.rs": (
        "scope 作用域内的调度锁：`shared` 是本次 run 的局部量，毒化随这次调用一起结束；"
        "worker panic 时 thread::scope 本来就会把 panic 重抛给调用方，解毒不改变任何可观察结果"
    ),
    "crates/trit-immune/src/scheduler.rs": (
        "同上：`queue`/`handler` 都是 run() 的局部量，worker panic 由 thread::scope 重抛，"
        "毒化不可能跨调用存活（fail-fast 与现状收尾语义一致）"
    ),
}

ALLOW_THREAD_SPAWN_PANIC: dict[str, str] = {
    "crates/trit-data/src/rewrite/command_run.rs": (
        "重写命令的 stdin/stdout/stderr 线程：读不到输出整次重写就无从记账，"
        "调用方按失败整体退出，没有常驻服务可降级"
    ),
    "crates/trit-orch/src/bin/cli_finish/measure/core.rs": (
        "CLI 量测的 pipe 读线程：一次性作业，起不来就整次量测失败"
    ),
    "crates/trit-parts/src/bin/parts_guard.rs": (
        "看门狗 tee 线程：日志 mtime 就是心跳源，起不来就没有可守护的对象，直接失败"
    ),
    "crates/trit-procscan/src/collector.rs": (
        "子进程管道读线程：pipe 没人读会反压住子进程，宁可整次采集失败也不假装采到"
    ),
}

RULES: list[dict] = [
    {
        "id": "static-mut",
        "area": "memory",
        "verdict": "禁止",
        "why": "全局可变状态是数据竞争的种子；本仓设计里没有任何场景需要它（线程局部用 OnceLock<Arc<Pool>>）",
        "pattern": r"\bstatic\s+mut\s+\w",
        "allow": {},
    },
    {
        "id": "transmute",
        "area": "memory",
        "verdict": "禁止",
        "why": "类型双关在本仓设计里没有位置：三值走双导轨/查表，跨类型用显式转换",
        "pattern": r"\btransmute\b",
        "allow": {},
    },
    {
        "id": "raw-memory-api",
        "area": "memory",
        "verdict": "有条件",
        "why": "from_raw_parts/set_len/assume_init/forget 只允许出现在登记过的内核模块，且现场带不变量",
        "pattern": r"\bfrom_raw_parts_mut\b|\bfrom_raw_parts\b|\bset_len\b|\bassume_init\b|\bmem::forget\b|\bBox::from_raw\b",
        "allow": ALLOW_RAW_MEMORY,
        "safety_required": True,
    },
    {
        "id": "unsafe-send-sync",
        "area": "concurrency",
        "verdict": "有条件",
        "why": "unsafe impl Send/Sync 是对编译器的手工承诺：rustc 只要求 unsafe，本门还要求成文不变量与登记",
        "pattern": r"unsafe\s+impl\b[^;{]*\b(Send|Sync)\b",
        "allow": ALLOW_SEND_SYNC,
        "safety_required": True,
    },
    {
        "id": "target-feature",
        "area": "concurrency",
        "verdict": "有条件",
        "why": "目标特性函数在无探测的机器上是非法指令：登记 + 调用方必须运行时探测",
        "pattern": r"#\[target_feature",
        "allow": ALLOW_TARGET_FEATURE,
    },
    {
        "id": "lock-unwrap",
        "area": "concurrency",
        "verdict": "有条件",
        "why": "锁中毒只是一次持锁 panic 的信号，不代表被保护的值坏了；直接 unwrap 把一次 panic 升级成永久不可用。取锁要么走带恢复的 helper（如 pool/lock.rs），要么在 ALLOW 表登记为什么这里必须 fail-fast",
        "pattern": r"\.(?:lock|read|write)\(\)\s*\.\s*unwrap\(\)",
        "allow": {},
    },
    {
        "id": "relaxed-ordering",
        "area": "concurrency",
        "verdict": "有条件",
        "why": "Relaxed 只允许用于计数器/配置读取；用于同步就是数据竞争——登记过的文件外一律红",
        "pattern": r"Ordering::Relaxed",
        "allow": ALLOW_RELAXED,
    },
    {
        "id": "lock-poison-expect",
        "area": "concurrency",
        "verdict": "有条件",
        "why": "`.expect(\"…锁中毒\")` 把一次持锁 panic 升级成后续每次调用都红：只有「毒化状态不跨调用存活」的局部锁才配 fail-fast，其余一律走带恢复的取锁（`server/locks.rs` 的 rd/wr、`pool/lock.rs`、`http::handle` 的 clear_poison），或登记为什么必须 fail-fast",
        "pattern": r'\.(?:lock|read|write)\(\)\s*\.\s*expect\(',
        "allow": ALLOW_LOCK_POISON_EXPECT,
    },
    {
        "id": "thread-spawn-panic",
        "area": "concurrency",
        "verdict": "有条件",
        "why": "`std::thread::spawn`/`thread::spawn` 起不来是 panic 不是 Err：常驻服务里它会连 accept 循环一起掀掉，还常留下没人归还的名额。要写 `Builder::spawn` 并把 Err 交给调用方；只有「失败即整次操作失败、没有降级形态」的一次性工作线程才配登记 fail-hard",
        "pattern": r"\b(?:std::)?thread::spawn\s*\(",
        "allow": ALLOW_THREAD_SPAWN_PANIC,
    },
]

# SAFETY 注释（`// SAFETY:` / `# Safety` 文档头）检索窗口：匹配行向上 8 行，
# 或向上到最近的 `unsafe fn` 签名再向上 8 行（fn 级文档覆盖整个函数体的约定）。
SAFETY_RE = re.compile(r"#\s*Safety|SAFETY\s*[::]|Safety\s*[::]")
SAFETY_WINDOW = 8


def scrub(text: str) -> str:
    """剥掉注释 / 字符串 / char 字面量 / 原始字符串（保留行号与长度）。

    必须能扛住 char 字面量里的引号（`'"'`、`'\\''`）——否则状态机错位，
    文档示例与检测 needle 会「复活」成匹配（自审里 binary.rs 的教训）。
    """
    out: list[str] = []
    state = "code"
    raw_hashes = 0
    for line in text.splitlines(keepends=True):
        cleaned: list[str] = []
        i = 0
        n = len(line)
        while i < n:
            ch = line[i]
            two = line[i : i + 2]
            if state == "code":
                if two == "//":
                    state = "line"
                    cleaned.append("  ")
                    i += 2
                elif two == "/*":
                    state = "block"
                    cleaned.append("  ")
                    i += 2
                elif ch == '"':
                    state = "str"
                    cleaned.append(" ")
                    i += 1
                elif ch == "'":
                    # char 字面量 vs 生命周期：同行 4 字符内找收尾引号。
                    closing = line.find("'", i + 1, min(n, i + 5))
                    if closing != -1 and line[i + 1 : closing] not in ("", "\\"):
                        cleaned.append(" " * (closing + 1 - i))
                        i = closing + 1
                    else:
                        cleaned.append(ch)
                        i += 1
                elif ch == "r" and i + 1 < n and line[i + 1] in "\"#":
                    hashes = len(line[i + 1 :]) - len(line[i + 1 :].lstrip("#"))
                    if line[i + 1 + hashes : i + 2 + hashes] == '"':
                        state = "raw"
                        raw_hashes = hashes
                        cleaned.append(" " * (2 + hashes))
                        i += 2 + hashes
                    else:
                        cleaned.append(ch)
                        i += 1
                else:
                    cleaned.append(ch)
                    i += 1
            elif state == "line":
                cleaned.append("\n" if ch == "\n" else " ")
                if ch == "\n":
                    state = "code"
                i += 1
            elif state == "block":
                if two == "*/":
                    cleaned.append("  ")
                    i += 2
                    state = "code"
                else:
                    cleaned.append("\n" if ch == "\n" else " ")
                    i += 1
            elif state == "str":
                if ch == "\\" and i + 1 < n:
                    cleaned.append("  ")
                    i += 2
                elif ch == '"':
                    state = "code"
                    cleaned.append(" ")
                    i += 1
                else:
                    cleaned.append("\n" if ch == "\n" else " ")
                    i += 1
            elif state == "raw":
                closing = '"' + "#" * raw_hashes
                if line[i : i + len(closing)] == closing:
                    cleaned.append(" " * len(closing))
                    i += len(closing)
                    state = "code"
                else:
                    cleaned.append("\n" if ch == "\n" else " ")
                    i += 1
        out.append("".join(cleaned))
    return "".join(out)


def safety_documented(original_lines: list[str], index: int) -> bool:
    """SAFETY 是否成文：匹配点向上 8 行内；或向上走到最近的 unsafe 边界
    （`unsafe {` / `unsafe fn` / `unsafe impl`）再查其上方 8 行——真实内核里
    unsafe 块体很长，固定窗口不够；`unsafe fn` 的文档覆盖整个函数体。"""
    original_len = len(original_lines)
    if any(
        SAFETY_RE.search(original_lines[u])
        for u in range(max(0, index - SAFETY_WINDOW), min(index + 1, original_len))
    ):
        return True
    for up in range(index - 1, max(0, index - 400), -1):
        line = original_lines[up]
        if SAFETY_RE.search(line):
            return True
        if "unsafe {" in line or "unsafe fn" in line or "unsafe impl" in line:
            start = max(0, up - SAFETY_WINDOW)
            return any(
                SAFETY_RE.search(original_lines[u]) for u in range(start, up + 1)
            )
    return False


TEST_CFG_RE = re.compile(r"#\[cfg\([^\]]*\btest\b")


def inline_test_boundary(lines: list[str]) -> int:
    """`#[cfg(test)]` / `#[cfg(all(test, …))]` 的行号（此后属于测试演练区）；没有则返回文件末尾外。"""
    for index in range(len(lines) - 1, -1, -1):
        if TEST_CFG_RE.search(lines[index]):
            return index
    return len(lines) + 1


def scan(root: Path, allow_overrides: dict[str, dict[str, str]] | None = None) -> dict:
    files = sorted(p for p in root.glob("crates/*/**/*.rs") if "/target/" not in str(p))
    findings: list[dict] = []
    allow_hits: list[dict] = []
    for path in files:
        rel = path.relative_to(root).as_posix()
        original_lines = path.read_text(encoding="utf-8").splitlines()
        joined = scrub("\n".join(original_lines) + "\n")
        cleaned = joined.splitlines()
        test_boundary = inline_test_boundary(original_lines)
        for rule in RULES:
            allow = (allow_overrides or {}).get(rule["id"]) or rule["allow"]
            allow_files = set(allow)
            for match in re.finditer(rule["pattern"], joined):
                line_no = joined.count("\n", 0, match.start())
                line_index = min(line_no, len(original_lines) - 1)
                in_tests = (
                    line_no > test_boundary
                    or "/tests/" in rel
                    or rel.endswith("tests.rs")
                )
                entry = {
                    "rule": rule["id"],
                    "area": rule["area"],
                    "file": rel,
                    "line": line_no + 1,
                    "snippet": original_lines[line_no].strip()[:100],
                    "in_tests": in_tests,
                }
                if rel in allow_files and not in_tests:
                    if rule.get("safety_required") and not safety_documented(
                        original_lines, line_index
                    ):
                        entry["hint"] = (
                            "已登记但匹配点（及其所在 unsafe fn 签名）向上没有"
                            " SAFETY/# Safety 不变量"
                        )
                        findings.append(entry)
                    else:
                        entry["justification"] = allow[rel]
                        allow_hits.append(entry)
                    continue
                if in_tests:
                    # 测试/示例里允许演练高危形态：计数不拦截（产品代码才是门）。
                    allow_hits.append(entry)
                    continue
                entry["hint"] = (
                    rule["why"] + "（需要放行请在脚本 ALLOW 表登记设计理由）"
                )
                findings.append(entry)
    return {
        "tool": "hazard-gate",
        "policy": "docs/security/HAZARD-POLICY.md",
        "files_scanned": len(files),
        "findings": findings,
        "allow_hits": allow_hits,
    }


def self_test() -> int:
    """正例（放行清单内带 SAFETY）+ 逐项反证（每条规则都能红）。"""
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "crates" / "demo" / "src").mkdir(parents=True)
        fixtures = {
            "bad_static_mut.rs": "static mut COUNTER: u32 = 0;\n",
            "bad_transmute.rs": (
                "fn f(x: u32) -> f32 {\n"
                "    unsafe { core::mem::transmute(x) }\n"
                "}\n"
            ),
            "bad_send_sync.rs": "struct P(*mut u8);\nunsafe impl Send for P {}\n",
            "bad_lock_unwrap.rs": (
                "use std::sync::Mutex;\n"
                "fn f(m: &Mutex<u8>) {\n    let _ = m.lock().unwrap();\n}\n"
            ),
            "bad_poison_expect.rs": (
                "use std::sync::Mutex;\n"
                "fn f(m: &Mutex<u8>) -> u8 {\n    *m.lock().expect(\"锁中毒\")\n}\n"
            ),
            "good_lock_recover.rs": (
                "use std::sync::Mutex;\n"
                "fn f(m: &Mutex<u8>) {\n"
                "    let _ = m.lock().unwrap_or_else(|e| e.into_inner());\n"
                "}\n"
            ),
            "inline_all_test.rs": (
                "pub fn ok() {}\n"
                "#[cfg(all(test, feature = \"loom\"))]\n"
                "mod tests {\n"
                "    fn t() {\n"
                "        std::thread::spawn(|| {});\n"
                "    }\n"
                "}\n"
            ),
            "bad_thread_spawn.rs": (
                "use std::thread;\n"
                "fn f() {\n    thread::spawn(move || {});\n}\n"
            ),
            "good_builder_spawn.rs": (
                "use std::thread;\n"
                "fn f() -> std::io::Result<()> {\n"
                "    thread::Builder::new().spawn(move || {}).map(|_| ())\n"
                "}\n"
            ),
            "bad_relaxed.rs": (
                "use std::sync::atomic::{AtomicUsize, Ordering};\n"
                "static N: AtomicUsize = AtomicUsize::new(0);\n"
                "fn f() {\n    N.store(1, Ordering::Relaxed);\n}\n"
            ),
            "bad_raw_memory.rs": (
                "fn f(p: *const u8, n: usize) {\n"
                "    unsafe { let s = core::slice::from_raw_parts(p, n); }\n"
                "}\n"
            ),
            # needle 自指：字符串 / 文档示例 / char 字面量里的样本不得触发。
            "needle.rs": (
                'const NEEDLE: &str = "static mut transmute Ordering::Relaxed";\n'
                'const QUOTE: char = \'"\';\n'
                "static mut HIDDEN: u32 = 0;\n"
            ),
            # 内联测试：#[cfg(test)] 之后允许演练。
            "inline_cfg.rs": (
                "pub fn ok() {}\n"
                "#[cfg(test)]\n"
                "mod tests {\n"
                "    static mut T: u32 = 0;\n"
                "    #[test]\n"
                "    fn t() {\n"
                "        let _ = core::mem::transmute::<u8, u8>(0u8);\n"
                "    }\n"
                "}\n"
            ),
            # 已登记但没写不变量：仍然要红（登记不能代替 SAFETY）。
            "registered_no_safety.rs": "struct R(*mut u8);\nunsafe impl Send for R {}\n",
            # 文档紧贴 unsafe fn 签名，匹配点在长函数体深处（离签名 > 8 行）：
            # 固定 8 行窗口够不到，只能靠"回到签名再查上方 8 行"那条路放行。
            "good_fn_far.rs": (
                "// SAFETY: 文档紧贴签名，匹配点在长函数体深处。\n"
                "unsafe fn f(p: *const u8, n: usize) {\n"
                "    //\n"
                "    //\n"
                "    //\n"
                "    //\n"
                "    //\n"
                "    //\n"
                "    //\n"
                "    //\n"
                "    let s = core::slice::from_raw_parts(p, n);\n"
                "    std::hint::black_box(s);\n"
                "}\n"
            ),
        }
        for name, body in fixtures.items():
            (root / "crates" / "demo" / "src" / name).write_text(
                body, encoding="utf-8"
            )
        # 正例：SAFETY + 登记放行（Send impl 与 fn 级文档两种形态）。
        (root / "crates" / "demo" / "src" / "good_impl.rs").write_text(
            "struct P(*mut u8);\n"
            "// SAFETY: 单线程池内使用，join 屏障保证无并发访问。\n"
            "unsafe impl Send for P {}\n",
            encoding="utf-8",
        )
        (root / "crates" / "demo" / "src" / "good_fn.rs").write_text(
            "/// # Safety\n"
            "/// `p` 指向至少 `n` 个可读字节。\n"
            "unsafe fn f(p: *const u8, n: usize) {\n"
            "    let s = core::slice::from_raw_parts(p, n);\n"
            "    std::hint::black_box(s);\n"
            "}\n",
            encoding="utf-8",
        )
        allow = {
            "unsafe-send-sync": {
                "crates/demo/src/good_impl.rs": "自测：屏障不变量",
                "crates/demo/src/registered_no_safety.rs": "自测：登记了但没写不变量",
            },
            "raw-memory-api": {
                "crates/demo/src/good_fn.rs": "自测：fn 级文档",
                "crates/demo/src/good_fn_far.rs": "自测：签名上方 8 行内",
            },
        }
        report = scan(root, allow)
        fired: dict[str, set[str]] = {}
        for f in report["findings"]:
            fired.setdefault(f["rule"], set()).add(f["file"])
        for rule_id, fixture in [
            ("static-mut", "bad_static_mut.rs"),
            ("transmute", "bad_transmute.rs"),
            ("unsafe-send-sync", "bad_send_sync.rs"),
            ("lock-unwrap", "bad_lock_unwrap.rs"),
            ("lock-poison-expect", "bad_poison_expect.rs"),
            ("relaxed-ordering", "bad_relaxed.rs"),
            ("raw-memory-api", "bad_raw_memory.rs"),
            ("thread-spawn-panic", "bad_thread_spawn.rs"),
        ]:
            expected = f"crates/demo/src/{fixture}"
            if expected not in fired.get(rule_id, set()):
                failures.append(f"反证失败：{rule_id} 应在 {fixture} 变红，实际 {fired.get(rule_id)}")
        # needle.rs：字符串与 char 字面量里的样本不触发，
        # 但真正的 static mut（HIDDEN）要恰好报一次、位置正确。
        needle_hits = [f for f in report["findings"] if f["file"].endswith("needle.rs")]
        if len(needle_hits) != 1 or needle_hits[0]["line"] != 3:
            failures.append(f"needle.rs 应只报第 3 行的真 static mut：{needle_hits}")
        # 登记不能代替不变量：登记了但没写 SAFETY 的仍然要红。
        if not any(f["file"].endswith("registered_no_safety.rs") for f in report["findings"]):
            failures.append("反证失败：已登记但没有 SAFETY 的文件必须仍然变红")
        for name in [
            "good_lock_recover.rs",
            "inline_cfg.rs",
            "good_impl.rs",
            "good_fn.rs",
            "good_fn_far.rs",
            "good_builder_spawn.rs",
            "inline_all_test.rs",
        ]:
            for f in report["findings"]:
                if f["file"].endswith(name):
                    failures.append(f"误报：{name} 不该红（{f['rule']}）")
    for failure in failures:
        print(f"SELF-TEST FAIL: {failure}")
    if failures:
        return 1
    print(
        "self-test ok：8 条反证全部变红、needle/char/内联测试不自指、"
        "登记+SAFETY 两种正例放行、登记但无不变量仍红"
    )
    return 0


def main(argv: list[str]) -> int:
    if "--self-test" in argv:
        return self_test()
    report = scan(ROOT)
    if "--json" in argv:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(
            json.dumps(
                {
                    "tool": report["tool"],
                    "files_scanned": report["files_scanned"],
                    "findings": len(report["findings"]),
                    "allow_hits": len(report["allow_hits"]),
                    "policy": report["policy"],
                },
                ensure_ascii=False,
            )
        )
        for f in report["findings"]:
            print(
                f"[红] {f['rule']} {f['file']}:{f['line']}\n"
                f"    {f['snippet']}\n    {f.get('hint', '')}"
            )
    if report["findings"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
