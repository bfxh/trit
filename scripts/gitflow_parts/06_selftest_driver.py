from __future__ import annotations

_SELFTEST_PARTS = (
    "07_selftest_01.py",
    "08_selftest_02.py",
    "09_selftest_03.py",
    "10_selftest_04.py",
)


def _selftest_driver() -> int:
    failures: list[str] = []
    total = [0]

    def check(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    # 合并单飞锁落到临时目录：自测不许碰真仓库的 git-common-dir，更不能被并行在跑的 merge 卡住。
    lock_keep = os.environ.get("TRIT_MERGE_LOCK_DIR")
    lock_box = pathlib.Path(tempfile.mkdtemp(prefix="gitflow-lock-selftest-"))
    os.environ["TRIT_MERGE_LOCK_DIR"] = str(lock_box)
    # 每轮读数的落盘同理：自测不许往真仓库的 .agent/logs 里刷一堆文件。
    log_keep = os.environ.get("TRIT_LOG_DIR")
    log_box = pathlib.Path(tempfile.mkdtemp(prefix="gitflow-log-selftest-"))
    os.environ["TRIT_LOG_DIR"] = str(log_box)

    saved_globals = dict(globals())
    g = globals()
    g["failures"] = failures
    g["total"] = total
    g["check"] = check
    try:
        with tempfile.TemporaryDirectory() as tmp:
            g["tmp"] = tmp
            for _st_part in _SELFTEST_PARTS:
                _st_path = _PARTS_DIR / _st_part
                exec(compile(_st_path.read_text(encoding="utf-8"), str(_st_path), "exec"), g, g)
    finally:
        g.clear()
        g.update(saved_globals)
    if lock_keep is None:
        os.environ.pop("TRIT_MERGE_LOCK_DIR", None)
    else:
        os.environ["TRIT_MERGE_LOCK_DIR"] = lock_keep
    for name in ("pid", "target"):
        with contextlib.suppress(OSError):
            (lock_box / name).unlink(missing_ok=True)
    with contextlib.suppress(OSError):
        lock_box.rmdir()

    if log_keep is None:
        os.environ.pop("TRIT_LOG_DIR", None)
    else:
        os.environ["TRIT_LOG_DIR"] = log_keep
    for junk in sorted(log_box.glob("*.log")):
        with contextlib.suppress(OSError):
            junk.unlink(missing_ok=True)
    with contextlib.suppress(OSError):
        log_box.rmdir()

    if failures:
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0
