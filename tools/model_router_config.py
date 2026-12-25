#!/usr/bin/env python3
"""tools/model_router.py 的配置模型与校验规则（纯函数，不落盘不联网）。"""

import json
import re
import urllib.parse


VERSION = 1
PROVIDERS = {"openai-chat", "command"}
COST_RANK = {"free": 0, "cheap": 1, "paid": 2, "unknown": 3}
ROLE_RX = re.compile(r"^[a-z][a-z0-9_-]{0,31}$")
ID_RX = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$")
ENV_RX = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
SECRET_KEY_RX = re.compile(r"(api[_-]?key|token|secret|password|credential|authorization)", re.I)
SECRET_VALUE_RX = re.compile(
    r"(sk-[A-Za-z0-9_-]{16,}|AIza[0-9A-Za-z_-]{35}|ghp_[A-Za-z0-9]{20,}|"
    r"xox[baprs]-[A-Za-z0-9-]{10,})"
)


class ConfigError(Exception):
    pass


def load_config(path):
    try:
        with open(path, "r", encoding="utf-8-sig") as fh:
            cfg = json.load(fh)
    except OSError as exc:
        raise ConfigError(f"config unreadable: {exc}")
    except ValueError as exc:
        raise ConfigError(f"config is not valid JSON: {exc}")
    if not isinstance(cfg, dict):
        raise ConfigError("config root must be an object")
    return cfg


def _walk_keys(obj, path="config"):
    if isinstance(obj, dict):
        for key, value in obj.items():
            yield path + "." + str(key), str(key), value
            yield from _walk_keys(value, path + "." + str(key))
    elif isinstance(obj, list):
        for i, value in enumerate(obj):
            yield from _walk_keys(value, f"{path}[{i}]")


def validate(cfg):
    problems = []
    if cfg.get("version") != VERSION:
        problems.append(f"version must be {VERSION}")
    models = cfg.get("models")
    if not isinstance(models, list) or not models:
        problems.append("models must be a non-empty list")
        models = []
    routes = cfg.get("routes")
    if not isinstance(routes, dict) or not routes:
        problems.append("routes must be a non-empty object")
        routes = {}
    seen = set()
    valid_models = {}
    for i, model in enumerate(models):
        where = f"models[{i}]"
        if not isinstance(model, dict):
            problems.append(f"{where} must be an object")
            continue
        mid = model.get("id")
        if not isinstance(mid, str) or not ID_RX.match(mid):
            problems.append(f"{where}.id must match {ID_RX.pattern}")
            continue
        if mid in seen:
            problems.append(f"{where}.id duplicate: {mid}")
        seen.add(mid)
        valid_models[mid] = model
        provider = model.get("provider")
        if provider not in PROVIDERS:
            problems.append(f"{where}.provider must be one of {sorted(PROVIDERS)}")
        roles = model.get("roles")
        if not isinstance(roles, list) or not roles or not all(
                isinstance(x, str) and ROLE_RX.match(x) for x in roles):
            problems.append(f"{where}.roles must be a non-empty list of role names")
        priority = model.get("priority", 0)
        if not isinstance(priority, int) or isinstance(priority, bool) or priority < 0:
            problems.append(f"{where}.priority must be a non-negative integer")
        context = model.get("context", 0)
        if not isinstance(context, int) or isinstance(context, bool) or context < 0:
            problems.append(f"{where}.context must be a non-negative integer")
        cost = model.get("cost", "unknown")
        if cost not in COST_RANK:
            problems.append(f"{where}.cost must be one of {sorted(COST_RANK)}")
        caps = model.get("capabilities", [])
        if not isinstance(caps, list) or not all(isinstance(x, str) for x in caps):
            problems.append(f"{where}.capabilities must be a list of strings")
        if not isinstance(model.get("enabled", True), bool):
            problems.append(f"{where}.enabled must be a boolean")
        if provider == "openai-chat":
            for key in ("model", "base_url", "api_key_env"):
                if not isinstance(model.get(key), str) or not model[key].strip():
                    problems.append(f"{where}.{key} is required for openai-chat")
            env = model.get("api_key_env", "")
            if isinstance(env, str) and env and not ENV_RX.match(env):
                problems.append(f"{where}.api_key_env must be an environment variable name")
            url = model.get("base_url", "")
            if isinstance(url, str) and url:
                try:
                    parts = urllib.parse.urlsplit(url)
                except ValueError:
                    parts = None
                if (parts is None or parts.scheme not in ("http", "https")
                        or not parts.netloc or parts.username or parts.password):
                    problems.append(f"{where}.base_url must be a plain http(s) URL")
        if provider == "command":
            cmd = model.get("command")
            if not isinstance(cmd, list) or not cmd or not all(
                    isinstance(x, str) and x for x in cmd):
                problems.append(f"{where}.command must be a non-empty list of strings")
    for where, key, value in _walk_keys(cfg):
        if SECRET_KEY_RX.search(key) and key != "api_key_env":
            # api_key_env is the only sanctioned secret-shaped key: it names an env var.
            problems.append(f"{where}: secret-shaped key is not allowed (use api_key_env)")
        if isinstance(value, str) and SECRET_VALUE_RX.search(value):
            problems.append(f"{where}: secret-shaped literal is not allowed in config")
    for role, ids in routes.items():
        if not isinstance(role, str) or not (role == "default" or ROLE_RX.match(role)):
            problems.append(f"routes.{role}: bad role name")
        if not isinstance(ids, list) or not ids:
            problems.append(f"routes.{role}: must be a non-empty list of model ids")
            continue
        for mid in ids:
            if mid not in valid_models:
                problems.append(f"routes.{role}: unknown model {mid!r}")
        if len(ids) != len(set(ids)):
            problems.append(f"routes.{role}: duplicate model ids")
    return problems
