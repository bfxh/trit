"""agent_claims 的路径重叠与跨仓同源 crate 判定（纯函数，不含 IO）。"""

from __future__ import annotations


def overlaps(a: list[str], b: list[str]) -> bool:
    """路径前缀相交算重叠（`src` 覆盖 `src/tls.rs`）。空路径集 = 整个仓 ⇒ 与谁都重叠。"""
    if not a or not b:
        return True
    for x in a:
        for y in b:
            if x == y or x.startswith(y.rstrip("/") + "/") or y.startswith(x.rstrip("/") + "/"):
                return True
    return False


def crate_of_repo(repo: str) -> str:
    """仓名尾段：`bfxh/trit-immune` ⇒ `trit-immune`。"""
    return (repo or "").rstrip("/").split("/")[-1]


def crate_relatives(paths: list[str]) -> dict[str, list[str]]:
    """把 `crates/<crate>/<rest>` 归一成 {crate: [rest]}，其余路径忽略。"""
    out: dict[str, list[str]] = {}
    for path in paths:
        parts = path.strip().strip("/").split("/")
        if len(parts) >= 3 and parts[0] == "crates" and parts[1]:
            out.setdefault(parts[1], []).append("/".join(parts[2:]))
    return out


def crate_twin(left: dict, right: dict) -> str:
    """跨仓的「同一份代码两个落点」；不相交返回空串。

    实测漏网形状（2026-11-03）：一方声明 `bfxh/trit-immune` 的 `src/bin/trit.rs`，
    另一方声明 `bfxh/trit` 的 `crates/trit-immune/src` ⇒ 仓名不同、字面路径也不相交，
    旧口径一声不吭，而两边改的是同一只文件的**两份副本**（一边搬测试、一边加围栏，
    两边都从 719 行那份出发）。
    """
    left_repo = left["repo"].strip()
    right_repo = right["repo"].strip()
    if not left_repo or not right_repo or left_repo == right_repo:
        return ""
    right_crate = crate_of_repo(right_repo)
    left_crates = crate_relatives(left["paths"])
    if right_crate in left_crates and overlaps(left_crates[right_crate], right["paths"]):
        return right_crate
    left_crate = crate_of_repo(left_repo)
    right_crates = crate_relatives(right["paths"])
    if left_crate in right_crates and overlaps(right_crates[left_crate], left["paths"]):
        return left_crate
    return ""
