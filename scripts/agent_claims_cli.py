"""agent_claims 的 CLI 参数读取与人读渲染（不依赖库存实现）。"""

from __future__ import annotations


def _flag(argv: list[str], flag: str) -> str:
    """单值取参：取不到就空串（`--who` 后面没东西时不许拿 IndexError 当判决）。"""
    following = argv[1:]  # 位置 0 是 flag 自己
    return following[argv.index(flag)] if flag in argv and argv.index(flag) < len(following) else ""


def _flag_list(argv: list[str], flag: str) -> list[str]:
    """多值取参：`--paths a b c` 收到下一个 `--` 为止。"""
    if flag not in argv:
        return []
    rest = argv[argv.index(flag) + 1:]
    end = next((i for i, item in enumerate(rest) if item.startswith("--")), len(rest))
    return rest[:end]


def render(result: dict, say) -> None:
    say(f"声明 {len(result['claims'])} 条｜拦 {len(result['red'])} 条｜警 {len(result['warn'])} 条")
    for line in result["red"]:
        say(f"  [拦] {line}")
    for line in result["warn"]:
        say(f"  [警] {line}")
    for claim in result["claims"]:
        say(f"  - {claim['who']} @ {claim['repo']}：{claim['paths'] or '(整个仓)'}"
            f"（{claim['note'] or '无备注'}）")
    say("结论：" + ("绿（没有两个在效期的声明指向同一个东西）" if result["green"]
                  else "红（有智能体在动同一个东西，双方都要停一下对齐）"))
