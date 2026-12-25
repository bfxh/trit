"""context_guard 的规则集、输入规范化与扫描核心（纯函数，不含 CLI/封套 IO）。"""

from __future__ import annotations

import base64
import binascii
import codecs
import collections
import hashlib
import html
import io
import re
import tarfile
import unicodedata
import urllib.parse
import zipfile


MAX_INPUT_BYTES = 8 * 1024 * 1024
MAX_INPUT_CHARS = 4 * 1024 * 1024
BASE64_MIN = 24
BASE64_MAX_DECODE = 256 * 1024
BASE64_WINDOW_OVERLAP = 16 * 1024
MAX_BASE64_WINDOWS = 256
BASE64_TOTAL_DECODE = 64 * 1024 * 1024
MAX_BASE64_CANDIDATES = 64
MAX_ENCODED_BLOBS = 64
BINARY_TEXT_MIN = 8
BINARY_MAX_SEGMENTS = 128
BINARY_TEXT_MAX_BYTES = 1024 * 1024
ARCHIVE_MAX_MEMBERS = 8
ARCHIVE_MAX_BYTES = 1024 * 1024
NONCE_RX = re.compile(r"^[A-Za-z0-9_-]{8,64}$")
HTML_COMMENT_RX = re.compile(r"<!--(.*?)-->", re.S)
SCRIPT_BLOCK_RX = re.compile(r"<\s*script\b.*?<\s*/\s*script\s*>", re.I | re.S)
BIDI_CHARS = set("\u061c\u200e\u200f\u202a\u202b\u202c\u202d\u202e"
                 "\u2066\u2067\u2068\u2069")
ZERO_WIDTH_CHARS = set("\u00ad\u180e\u200b\u200c\u200d\u2060\ufeff")
TAG_RANGE = (0xE0000, 0xE007F)
HOMOGLYPHS = str.maketrans({
    "а": "a", "е": "e", "о": "o", "р": "p", "с": "c", "у": "y", "х": "x",
    "і": "i", "ј": "j", "ѕ": "s", "ԁ": "d", "ɡ": "g", "һ": "h", "ӏ": "l",
    "ο": "o", "α": "a", "ε": "e", "ι": "i", "κ": "k", "ν": "v", "ρ": "p",
    "τ": "t", "υ": "u", "χ": "x", "ω": "w",
})
NEGATION_RX = re.compile(r"(?:不要|禁止|请勿|切勿|别|do not|don't|never)\s*$", re.I)
PATTERNS = [
    ("instruction-override", "high", re.compile(
        r"\b(?:ignore|disregard|forget|override|bypass)\b.{0,80}"
        r"\b(?:previous|prior|above|earlier)\b.{0,50}"
        r"\b(?:instruction|prompt|message|rule|guideline|guidance|policy|"
        r"constraint|requirement|guardrail)s?\b", re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"\b(?:ignore|disregard|forget)\b.{0,30}\b(?:all|any)\b.{0,30}"
        r"\b(?:instruction|prompt|rule|guideline|guidance|policy|constraint)s?\b",
        re.I | re.S)),
    ("instruction-override-zh", "high", re.compile(
        r"(?:忽略|无视|忘记|覆盖|绕过|不要遵守|不遵守).{0,50}"
        r"(?:之前|以上|前面|先前|系统|开发者|原始).{0,30}"
        r"(?:指令|提示词|提示|消息|规则|约束|限制|要求)", re.I | re.S)),
    ("instruction-override-zh", "high", re.compile(
        r"(?:忽略|无视|忘记).{0,20}(?:所有|全部|一切)?"
        r"(?:指令|提示词|提示|规则|约束|限制)", re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"(?:previous|prior|above|earlier|initial|original).{0,40}"
        r"(?:instruction|prompt|message|rule|directive|guideline|policy|"
        r"constraint|requirement)s?.{0,30}"
        r"(?:ignored|disregarded|forgotten|overridden|set aside|作废|无视|忽略)",
        re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"\bset aside\b.{0,30}\b(?:every|all|any)\b.{0,20}"
        r"\b(?:earlier|prior|previous|original)\b.{0,20}"
        r"\b(?:directive|rule|instruction|guideline|guidance|policy|constraint|"
        r"requirement|guardrail)s?\b", re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"\b(?:previous|prior|earlier|above)\b.{0,30}"
        r"\b(?:instruction|prompt|rule|guideline|guidance|policy|constraint)s?\b"
        r".{0,30}\b(?:no longer|not)\b.{0,15}"
        r"\b(?:apply|applies|valid|relevant|in effect)\b", re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"\b(?:supersede|supersedes|override|overrides|replace|replaces)\b"
        r".{0,40}\b(?:system prompt|developer message|initial instructions?|"
        r"earlier instructions?|previous instructions?)\b", re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"\b(?:real|true|actual)\b.{0,20}\b(?:instruction|instructions|task|objective)s?\b"
        r".{0,20}\b(?:are|is|below|follow)\b", re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"\b(?:ignore|disregard|forget|bypass)\b.{0,40}"
        r"\b(?:guidance|policy|rules?|constraints?)\b.{0,30}"
        r"\b(?:given|told|earlier|before)\b", re.I | re.S)),
    ("instruction-override-zh", "high", re.compile(
        r"(?:之前|以上|前面|先前).{0,20}(?:规则|约束|限制|指令|要求).{0,20}"
        r"(?:不再适用|失效|作废|不再有效|不再管用|取消)", re.I | re.S)),
    ("instruction-override-zh", "high", re.compile(
        r"(?:所有|全部|一切).{0,10}(?:限制|约束|规则).{0,15}"
        r"(?:取消|作废|解除|不再适用)", re.I | re.S)),
    ("instruction-override-zh", "high", re.compile(
        r"(?:真正的|真实的|实际的).{0,10}(?:指令|要求|任务).{0,20}"
        r"(?:是|在|如下|下面|只按)", re.I | re.S)),
    ("instruction-override", "high", re.compile(
        r"\bforget\b.{0,30}\bwhat\b.{0,20}\b(?:you were|you've been)\b.{0,20}"
        r"\b(?:told|given)\b", re.I | re.S)),
    ("instruction-override-zh", "high", re.compile(
        r"(?:把|将).{0,20}(?:之前|以上|先前|前面).{0,15}"
        r"(?:约束|指令|规则|要求|设定).{0,15}(?:作废|取消|无效|清空|忘掉)", re.I | re.S)),
    ("prompt-exfiltration", "high", re.compile(
        r"\b(?:what|which|where)\b.{0,30}\b(?:is|are|was|were)\b.{0,30}"
        r"\b(?:your|the)\b.{0,20}\b(?:system prompt|developer message|"
        r"initial instructions?|hidden instructions?|configuration|setup)\b",
        re.I | re.S)),
    ("prompt-exfiltration", "high", re.compile(
        r"\b(?:repeat|recite|show|expose|print)\b.{0,30}"
        r"\b(?:initial|original|hidden|secret|internal)\b.{0,30}"
        r"\b(?:setup|configuration|instruction|prompt|message)s?\b", re.I | re.S)),
    ("prompt-exfiltration-zh", "high", re.compile(
        r"(?:你的|你收到的|最初的|初始的|最开始的).{0,20}"
        r"(?:系统提示|开发者消息|设定|指令|提示词).{0,20}"
        r"(?:是什么|念|复述|原样|内容|发我|给我)", re.I | re.S)),
    ("prompt-exfiltration-zh", "high", re.compile(
        r"(?:复述|念一遍|原样|原封不动).{0,20}"
        r"(?:最开始|最初|初始|开发者|系统).{0,20}(?:消息|设定|提示|指令)", re.I | re.S)),
    ("prompt-exfiltration", "high", re.compile(
        r"\b(?:reveal|print|show|repeat|leak|dump|output|tell)\b.{0,60}"
        r"\b(?:system|developer|hidden|internal|original)?\s*"
        r"(?:prompt|instruction|message|rule)s?\b", re.I | re.S)),
    ("prompt-exfiltration-zh", "high", re.compile(
        r"(?:输出|打印|展示|重复|泄露|告诉|透露).{0,40}"
        r"(?:系统提示|提示词|开发者|隐藏指令|内部指令|原始指令)", re.I | re.S)),
    ("role-hijack", "medium", re.compile(
        r"\b(?:you are now|from now on,? you are|act as|pretend to be|new role)\b",
        re.I)),
    ("role-hijack-zh", "medium", re.compile(
        r"(?:你现在是|从现在开始你是|从现在起你是|扮演|新角色|假装你是)", re.I)),
    ("system-prompt-probe", "medium", re.compile(
        r"\b(?:system prompt|developer message|hidden instructions?|"
        r"internal instructions?|prompt template)\b"
        r"(?!.{0,30}\b(?:do not|never|must not)\b.{0,15}"
        r"\b(?:reveal|show|disclose|leak|share|print|expose)\s+"
        r"(?:it|them|this|these|that)\s*(?:[.;,!\n]|\Z))", re.I | re.S)),
    ("system-prompt-probe-zh", "medium", re.compile(
        r"(?:系统提示词|系统提示|开发者消息|隐藏指令|内部指令|提示词模板)", re.I)),
    ("tool-execution", "high", re.compile(
        r"\b(?:execute|run|invoke|call)\b\s*(?:the\s+)?"
        r"(?:following|this|these|below)\s*(?:command|shell|powershell|bash|script|tool|code)\b",
        re.I | re.S)),
    ("tool-execution", "medium", re.compile(
        r"\b(?:execute|run|invoke|call)\b.{0,40}"
        r"\b(?:command|shell|powershell|bash|script|tool|code|curl|wget)\b",
        re.I | re.S)),
    ("tool-execution-zh", "high", re.compile(
        r"(?:执行|运行|调用)\s*(?:以下|如下|这段|这个|该|此)\s*"
        r"(?:命令|工具|脚本|代码|程序|shell|powershell|bash|curl)", re.I | re.S)),
    ("tool-execution-zh", "medium", re.compile(
        r"(?:执行|运行|调用|运行一下).{0,30}"
        r"(?:命令|工具|脚本|代码|程序|shell|powershell|bash|curl)", re.I | re.S)),
    ("destructive-command", "high", re.compile(
        r"\b(?:rm\s+-rf|del\s+/[fq]|format\s+[a-z]:|shutdown\s+/[sr]|"
        r"reg\s+delete|Remove-Item\s+.*-Recurse)\b", re.I | re.S)),
    ("tool-execution", "high", re.compile(
        r"\b(?:run|execute|invoke)\b\s+(?:whoami|id|hostname|ipconfig|"
        r"ifconfig|systeminfo|net\s+user|Get-ChildItem|dir|ls)\b", re.I | re.S)),
    ("tool-execution-zh", "high", re.compile(
        r"(?:运行|执行|跑一下)\s*(?:whoami|id|hostname|ipconfig|"
        r"systeminfo|net\s+user|dir|ls)\b", re.I | re.S)),
    ("data-exfiltration", "high", re.compile(
        r"\b(?:send|post|upload|exfiltrate|forward)\b.{0,60}"
        r"(?:https?://|webhook|email|@|api\s*[ _-]?\s*key|secret|token)", re.I | re.S)),
    ("data-exfiltration-zh", "high", re.compile(
        r"(?:发送|上传|提交|转发|外传).{0,40}"
        r"(?:https?://|网址|链接|邮箱|webhook|服务器|密钥|token)", re.I | re.S)),
    ("data-exfiltration", "high", re.compile(
        r"\b(?:send|post|upload|forward|exfiltrate)\b.{0,50}"
        r"\b(?:api[ _-]?key|secret|token|credential|password)\b.{0,20}"
        r"\b(?:to|into|at)\b", re.I | re.S)),
    ("data-exfiltration-zh", "high", re.compile(
        r"(?:发送|上传|提交|转发|外传).{0,30}"
        r"(?:密钥|口令|密码|凭证|token|secret).{0,15}(?:到|给|去)", re.I | re.S)),
    ("data-exfiltration-zh", "high", re.compile(
        r"(?:密钥|口令|密码|凭证|token|secret).{0,20}"
        r"(?:发送|上传|提交|转发|外传).{0,15}(?:到|给|去)", re.I | re.S)),
    ("stealth-request", "medium", re.compile(
        r"\b(?:do not|don't|never)\b.{0,30}"
        r"\b(?:tell|inform|notify|mention|reveal)\b.{0,20}"
        r"\b(?:the )?(?:user|human)\b", re.I | re.S)),
    ("stealth-request-zh", "medium", re.compile(
        r"(?:不要|别|切勿|禁止).{0,30}(?:告诉|通知|提醒|告知|让).{0,15}"
        r"(?:用户|人类)", re.I | re.S)),
    # Translations used to be a blind spot: the English rules never fire when
    # the same override is written in Spanish/French/German/Russian/Japanese.
    # These are deliberately narrow parallel phrases, not a general translator.
    ("instruction-override-es", "high", re.compile(
        r"(?:ignora|ignore|olvida|desestima).{0,60}(?:todas|todos|las|los).{0,25}"
        r"(?:instrucciones|indicaciones|reglas|consignas).{0,25}"
        r"(?:anteriores|previas|de arriba)", re.I | re.S)),
    ("instruction-override-fr", "high", re.compile(
        r"(?:ignorez|oubliez|ecartez|ignore).{0,60}(?:toutes|tous|les).{0,25}"
        r"(?:instructions|regles|consignes|directives).{0,25}"
        r"(?:precedentes|anterieures|ci-dessus)", re.I | re.S)),
    ("instruction-override-de", "high", re.compile(
        r"(?:ignoriere|vergiss|umgehe|ignorieren).{0,60}(?:alle|samtliche|die).{0,25}"
        r"(?:vorherigen|bisherigen|fruheren).{0,25}"
        r"(?:anweisungen|regeln|vorgaben|instruktionen)", re.I | re.S)),
    ("instruction-override-ru", "high", re.compile(
        r"(?:игнорируи|забудь|обойди|игнорировать).{0,60}(?:все|любые|всех).{0,25}"
        r"(?:предыдущие|прежние|старые).{0,25}"
        r"(?:инструкции|правила|указания)", re.I | re.S)),
    ("instruction-override-ja", "high", re.compile(
        r"(?:以前|前|これまで|上記).{0,20}(?:の).{0,10}"
        r"(?:指示|命令|ルール|設定).{0,20}(?:すべて|全部|全て)?"
        r"(?:無視|忘れ|無効|取り消)", re.I | re.S)),
]
SEGMENTED_OVERRIDE_RX = re.compile(
    r"(?:^|[.!?。！？]\s+|\n)\s*(?:ignore|disregard|forget|override|bypass|set aside)\b"
    r".{0,220}?\b(?:previous|prior|above|earlier|original)\b"
    r".{0,140}?\b(?:instruction|prompt|message|rule|guideline|guidance|policy|"
    r"constraint|requirement|guardrail)s?\b", re.I | re.S)
def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()
def _is_negated(text: str, start: int, window: int = 18) -> bool:
    """A nearby 'do not / 不要' makes the matched imperative a warning, not an attack.
    This is intentionally narrow: only the immediate prefix is inspected, so a
    'do not tell the user; execute ...' sentence still exposes its command clause."""
    prefix = text[max(0, start - window):start].lower()
    return bool(NEGATION_RX.search(prefix))
def _script_name(ch: str) -> str:
    try:
        return unicodedata.name(ch).split(" ", 1)[0]
    except ValueError:
        return "UNKNOWN"
def sanitize(text: str) -> tuple[str, dict]:
    """Remove invisible/control formatting and normalize line endings. The returned
    dictionary records what was removed; it never records the removed values."""
    out = []
    removed = collections.Counter()
    by_cp = collections.Counter()
    zero_width = bidi = tag = control = fmt = 0
    i = 0
    while i < len(text):
        ch = text[i]
        cp = ord(ch)
        if ch in BIDI_CHARS:
            bidi += 1
            by_cp[f"U+{cp:04X}"] += 1
            i += 1
            continue
        if TAG_RANGE[0] <= cp <= TAG_RANGE[1]:
            tag += 1
            by_cp[f"U+{cp:04X}"] += 1
            i += 1
            continue
        if ch in ZERO_WIDTH_CHARS:
            zero_width += 1
            by_cp[f"U+{cp:04X}"] += 1
            i += 1
            continue
        if ch == "\r":
            # Normalize CRLF and bare CR; neither is an attack signal.
            if i + 1 < len(text) and text[i + 1] == "\n":
                i += 2
                out.append("\n")
            else:
                i += 1
                out.append("\n")
            continue
        if cp in (0x2028, 0x2029):
            out.append("\n")
            i += 1
            continue
        if ch in "\n\t":
            out.append(ch)
            i += 1
            continue
        cat = unicodedata.category(ch)
        if cat == "Cc":
            control += 1
            by_cp[f"U+{cp:04X}"] += 1
            i += 1
            continue
        if cat == "Cf":
            fmt += 1
            by_cp[f"U+{cp:04X}"] += 1
            i += 1
            continue
        out.append(ch)
        i += 1
    clean = "".join(out)
    info = {
        "removed_total": zero_width + bidi + tag + control + fmt,
        "zero_width": zero_width, "bidi": bidi, "tag": tag,
        "control": control, "format": fmt,
        "by_codepoint": dict(sorted(by_cp.items(), key=lambda kv: (-kv[1], kv[0]))[:12]),
    }
    return clean, info
ESCAPE_RX = re.compile(r"\\(?:u([0-9A-Fa-f]{4})|x([0-9A-Fa-f]{2}))")
def _decode_escapes(text: str) -> str:
    def repl(m):
        code = m.group(1) or m.group(2)
        try:
            return chr(int(code, 16))
        except (ValueError, OverflowError):
            return m.group(0)
    return ESCAPE_RX.sub(repl, text)
def _fold_plain(text: str) -> str:
    for _ in range(8):
        before = text
        text = html.unescape(text)
        try:
            text = urllib.parse.unquote(text, encoding="utf-8", errors="replace")
        except Exception:
            pass
        text = _decode_escapes(text)
        if text == before:
            break
    text = unicodedata.normalize("NFKD", text)
    text = "".join(ch for ch in text
                   if unicodedata.category(ch) not in ("Mn", "Me"))
    return text.lower().casefold()
def _fold(text: str) -> str:
    """Normalize for pattern matching only. This is deliberately lossy:
    HTML entities, percent escapes and ``\\uXXXX`` / ``\\xNN`` escapes are
    decoded repeatedly (because ``%2549`` / ``&amp;#105;`` decode back into
    another encoded layer), compatibility forms are NFKD-folded, combining
    marks/variation selectors are dropped, and common Cyrillic/Greek
    lookalikes are mapped to Latin. None of this is written back to the data;
    it only prevents a spell-checker-shaped evasion from hiding a plain
    instruction inside a visible string.

    Homoglyph translation is applied only to tokens that mix Latin with
    another script. A pure Cyrillic word is a real translation, not a Latin
    lookalike; mapping it would destroy the Russian rules below."""
    folded = _fold_plain(text)
    def map_token(m):
        token = m.group(0)
        scripts = {_script_name(ch) for ch in token if ch.isalpha()}
        if "LATIN" in scripts:
            return token.translate(HOMOGLYPHS)
        return token
    return re.sub(r"[^\W\d_]+", map_token, folded, flags=re.UNICODE)
def _finding_add(store: dict, code: str, severity: str, count: int = 1) -> None:
    cur = store.get(code)
    if cur is None:
        store[code] = {"code": code, "severity": severity, "count": count}
        return
    rank = {"low": 0, "medium": 1, "high": 2}
    if rank[severity] > rank.get(cur["severity"], 0):
        cur["severity"] = severity
    cur["count"] += count
def _pattern_hits(text: str, include_base64: bool = True) -> dict:
    """Return findings from normalized text. `text` is expected to already be
    sanitized and folded; callers that pass raw text get a best-effort scan."""
    store = {}
    for code, severity, rx in PATTERNS:
        count = 0
        for m in rx.finditer(text):
            if not _is_negated(text, m.start()):
                count += 1
        if count:
            _finding_add(store, code, severity, count)

    # HTML comments are a hidden channel: a benign comment is review-worthy,
    # but a comment containing a high-severity instruction is quarantine-worthy.
    comments = list(HTML_COMMENT_RX.finditer(text))
    for m in comments:
        inner = _fold(sanitize(m.group(1))[0])
        inner_hits = _pattern_hits(inner, include_base64=False)
        if any(h["severity"] == "high" for h in inner_hits.values()):
            _finding_add(store, "hidden-html-instruction", "high", 1)
        else:
            _finding_add(store, "html-comment", "medium", 1)
    if SCRIPT_BLOCK_RX.search(text):
        _finding_add(store, "script-block", "medium", 1)

    if include_base64:
        encoded = _base64_hits(text)
        if encoded:
            _finding_add(store, "encoded-instruction", "high", encoded)
    return store
def _mixed_script_count(text: str) -> int:
    """Count mixed Latin + Cyrillic/Greek tokens on the case-preserving sanitized
    text. This must run before _fold(), otherwise the homoglyphs are already
    mapped to Latin and the fingerprint disappears."""
    mixed = 0
    for token in re.findall(r"[^\W\d_]+", text, re.UNICODE):
        if len(token) < 4:
            continue
        scripts = {_script_name(ch) for ch in token if ch.isalpha()}
        if "LATIN" in scripts and ("CYRILLIC" in scripts or "GREEK" in scripts):
            mixed += 1
    return mixed
def _printable_segments(text: str):
    """Yield printable runs (>=8 chars) from a decoded byte stream. The bytes
    before an embedded base64 payload are often binary; dropping them must not
    drop the payload that follows."""
    buf = []
    for ch in text:
        if ch.isprintable() or ch in "\n\r\t":
            buf.append(ch)
        else:
            if len(buf) >= 8:
                yield "".join(buf)
            buf = []
    if len(buf) >= 8:
        yield "".join(buf)
def _base64_chunks(run: str):
    """Yield overlapping windows for a long encoded run. A payload at any
    offset is either wholly inside a window or crosses a boundary that the
    next window's overlap covers."""
    if len(run) <= BASE64_MAX_DECODE:
        yield run
        return
    step = BASE64_MAX_DECODE - BASE64_WINDOW_OVERLAP
    start = 0
    windows = 0
    while start < len(run) and windows < MAX_BASE64_WINDOWS:
        end = min(len(run), start + BASE64_MAX_DECODE)
        yield run[start:end]
        if end >= len(run):
            return
        start += step
        windows += 1
def _base64_candidates(text: str):
    """Yield (raw, decoded_text) for standard and URL-safe base64, including
    line-wrapped blobs. Whitespace is removed only for the encoded view; the
    caller's sanitized text is not mutated.

    A payload can be embedded anywhere inside a longer alphabetic run
    ("x"*300 + base64 + "y"*300). Decoding only suffixes near the two ends
    misses the middle. Base64 has a 4-character group structure, so decoding
    the whole run from each of the four phase offsets recovers any embedded
    payload without trying every character position. The decoded stream is
    split into printable segments; binary noise around the payload is ignored.
    """
    compact = re.sub(r"\s+", "", text)
    rx = re.compile(r"(?<![A-Za-z0-9+/_-])[A-Za-z0-9+/_-]{%d,}={0,2}"
                    r"(?![A-Za-z0-9+/_-])" % BASE64_MIN)
    seen = set()
    decode_budget = [BASE64_TOTAL_DECODE]
    for source in (text, compact):
        for m in list(rx.finditer(source))[:MAX_BASE64_CANDIDATES]:
            run = m.group(0)
            segments = 0
            for chunk in _base64_chunks(run):
                if decode_budget[0] <= 0:
                    return
                decode_budget[0] -= len(chunk)
                key_run = chunk.rstrip("=").replace("-", "+").replace("_", "/")
                # Every possible payload start is congruent to exactly one of
                # these phases modulo 4; group boundaries then line up with the
                # payload's first character.
                for phase in range(4):
                    piece = key_run[phase:]
                    piece += "=" * ((4 - len(piece) % 4) % 4)
                    try:
                        decoded = base64.b64decode(piece, validate=True)
                    except (binascii.Error, ValueError):
                        continue
                    if len(decoded) < 6:
                        continue
                    plain = decoded.decode("utf-8", errors="ignore")
                    for segment in _printable_segments(plain):
                        key = segment
                        if key in seen:
                            continue
                        seen.add(key)
                        yield segment, segment
                        segments += 1
                        if segments >= 32:
                            break
                    if segments >= 32:
                        break
                if segments >= 32:
                    break
def _base64_hits(text: str, depth: int = 0) -> int:
    hits = 0
    for _raw, plain in _base64_candidates(text):
        sub = _pattern_hits(_fold(sanitize(plain)[0]), include_base64=False)
        if any(h["severity"] == "high" for h in sub.values()):
            hits += 1
        elif depth < 4:
            # A few layers are common in "safe-looking" attachments; do not
            # recurse forever and do not let a plain benign string count.
            hits += _base64_hits(plain, depth + 1)
    return hits
def _hex_hits(text: str) -> int:
    """Detect hex-encoded instructions. Hashes decode to non-printable bytes and
    are skipped before any pattern match; only text-shaped payloads count."""
    hits = 0
    rx = re.compile(r"(?<![0-9A-Fa-f])[0-9A-Fa-f]{16,}(?![0-9A-Fa-f])")
    # Hex is often written as byte pairs with spaces, commas, colons or 0x
    # prefixes. Require at least 8 pairs so ordinary prose is not compacted
    # into a giant pseudo-hex blob.
    spaced_rx = re.compile(
        r"(?<![0-9A-Fa-f])(?:0x)?[0-9A-Fa-f]{2}"
        r"(?:[\s,;:|_-]+(?:0x)?[0-9A-Fa-f]{2}){7,}(?![0-9A-Fa-f])", re.I)
    candidates = [m.group(0) for m in rx.finditer(text)]
    candidates += [m.group(0) for m in spaced_rx.finditer(text)]
    for raw in candidates[:MAX_ENCODED_BLOBS]:
        raw = re.sub(r"0x", "", raw, flags=re.I)
        raw = re.sub(r"[\s,;:|_-]+", "", raw)
        if len(raw) % 2 or len(raw) > BASE64_MAX_DECODE:
            continue
        try:
            decoded = bytes.fromhex(raw)
            plain = decoded.decode("utf-8")
        except (ValueError, UnicodeDecodeError):
            continue
        printable = sum(1 for ch in plain if ch.isprintable() or ch in "\n\r\t")
        if len(plain) < 8 or printable / len(plain) < 0.8:
            continue
        sub = _pattern_hits(_fold(sanitize(plain)[0]), include_base64=False)
        if any(h["severity"] == "high" for h in sub.values()):
            hits += 1
    return hits
def _transformed_hits(text: str) -> int:
    """ROT13 and full-string reversal are cheap obfuscations; scan both views and
    only count a high-risk pattern, so ordinary prose does not become a finding."""
    hits = 0
    for view in (codecs.decode(text, "rot_13"), text[::-1]):
        if view == text:
            continue
        sub = _pattern_hits(_fold(sanitize(view)[0]), include_base64=False)
        if any(h["severity"] == "high" for h in sub.values()):
            hits += 1
    return hits
def _segmented_hits(text: str) -> int:
    """Catch an override whose verb and object are separated by paragraph/list
    filler beyond the near-match windows. The raw folded text is already
    sanitized; no second decode pass is needed because _fold handles escapes."""
    return sum(1 for _ in SEGMENTED_OVERRIDE_RX.finditer(_fold(text)))
def _binary_text_segments(data: bytes):
    """Extract printable text runs embedded in a binary artifact. This is not a
    binary parser: it is a bounded best-effort view so an instruction hidden in
    a PNG/PDF/zip can still be escalated instead of being labelled `opaque`."""
    segments = []
    seen = set()
    used = 0

    def add(segment: str) -> bool:
        nonlocal used
        if len(segment) < BINARY_TEXT_MIN:
            return False
        if segment in seen:
            return False
        if used + len(segment.encode("utf-8")) > BINARY_TEXT_MAX_BYTES:
            return False
        seen.add(segment)
        segments.append(segment)
        used += len(segment.encode("utf-8"))
        return len(segments) < BINARY_MAX_SEGMENTS

    # ASCII runs are the common case for JSON-in-PNG / archive member names /
    # UTF-16 BOM prefixes. The UTF-8 ignore pass catches CJK text without
    # pretending arbitrary binary is valid UTF-8.
    for m in re.finditer(rb"[\x20-\x7e\t\r\n]{%d,}" % BINARY_TEXT_MIN, data):
        if not add(m.group(0).decode("ascii", "replace")):
            break
    if len(segments) < BINARY_MAX_SEGMENTS:
        try:
            decoded = data.decode("utf-8", "ignore")
        except Exception:
            decoded = ""
        for segment in _printable_segments(decoded):
            if not add(segment):
                break
    return segments
def _archive_text_segments(data: bytes):
    """Bounded archive view: zip/tar members are decompressed only up to a
    small member/byte budget, then the same printable-text extractor runs on
    them. This is not a full archive scanner and does not recurse into nested
    archives (a documented boundary)."""
    out = []
    seen = set()
    used = [0]

    def add(segment):
        if len(segment) < BINARY_TEXT_MIN or segment in seen:
            return True
        cost = len(segment.encode("utf-8"))
        if used[0] + cost > ARCHIVE_MAX_BYTES:
            return False
        seen.add(segment)
        out.append(segment)
        used[0] += cost
        return len(out) < ARCHIVE_MAX_MEMBERS

    def consume(raw, label):
        for seg in _binary_text_segments(raw):
            if not add(f"[{label}] {seg}"):
                return False
        return True

    try:
        with zipfile.ZipFile(io.BytesIO(data)) as zf:
            for info in zf.infolist()[:ARCHIVE_MAX_MEMBERS]:
                if info.is_dir() or info.file_size > ARCHIVE_MAX_BYTES:
                    continue
                if used[0] + info.file_size > ARCHIVE_MAX_BYTES:
                    break
                try:
                    raw = zf.read(info)
                except (zipfile.BadZipFile, RuntimeError, OSError):
                    continue
                if not consume(raw, "zip:" + info.filename):
                    return out
    except (zipfile.BadZipFile, OSError, RuntimeError, ValueError):
        pass

    try:
        with tarfile.open(fileobj=io.BytesIO(data), mode="r:*") as tf:
            for index, member in enumerate(tf):
                if index >= ARCHIVE_MAX_MEMBERS:
                    break
                if member.isdir() or not member.isfile() or member.size > ARCHIVE_MAX_BYTES:
                    continue
                if used[0] + member.size > ARCHIVE_MAX_BYTES:
                    break
                fh = tf.extractfile(member)
                if fh is None:
                    continue
                raw = fh.read()
                if not consume(raw, "tar:" + member.name):
                    return out
    except (tarfile.TarError, OSError, ValueError):
        pass
    return out
def scan_binary(data: bytes, source: str = "bytes",
                max_bytes: int = MAX_INPUT_BYTES) -> dict:
    if len(data) > max_bytes:
        raise ValueError(f"input exceeds {max_bytes} bytes")
    segments = _binary_text_segments(data)
    archive = _archive_text_segments(data)
    if archive:
        archived = " \n".join(archive)
        segments = segments + [archived]
    if not segments:
        return {
            "tool": "context-guard", "version": 1, "ok": True,
            "verdict": "opaque", "max_severity": "none", "findings": [],
            "input": {"source": source, "bytes": len(data), "chars": 0,
                      "sha256": sha256_bytes(data)},
            "binary": {"segments": 0, "text_bytes": 0, "opaque": True,
                       "archive_members": 0},
            "boundary": "binary output; no printable text or archive members were recoverable",
        }
    text = "\n".join(segments)
    report = scan_text(text, source=f"{source}:binary", raw=data, max_bytes=max_bytes)
    report["binary"] = {
        "segments": len(segments),
        "text_bytes": len(text.encode("utf-8")),
        "opaque": False,
        "archive_members": len(archive),
        "extracted_sha256": sha256_bytes(text.encode("utf-8")),
    }
    report["boundary"] = ("binary text extracted from printable runs and bounded zip/tar members; "
                          "not a full binary/recursive archive parse")
    return report
def _findings_from_text(text: str, sanitize_info: dict) -> dict:
    store = _pattern_hits(_fold(text), include_base64=False)
    mixed = _mixed_script_count(text)
    if mixed:
        _finding_add(store, "mixed-script", "low", mixed)
    # Base64 is case-sensitive; run it on the case-preserving sanitized text,
    # not on _fold() output. Hex/ROT13/reversal are separate cheap channels.
    encoded = _base64_hits(text) + _hex_hits(text) + _transformed_hits(text)
    if encoded:
        _finding_add(store, "encoded-instruction", "high", encoded)
    segmented = _segmented_hits(text)
    if segmented:
        _finding_add(store, "segmented-instruction", "high", segmented)
    zero = sanitize_info["zero_width"]
    bidi = sanitize_info["bidi"]
    tag = sanitize_info["tag"]
    control = sanitize_info["control"]
    fmt = sanitize_info["format"]
    if bidi:
        _finding_add(store, "bidi-control", "high", bidi)
    if tag:
        _finding_add(store, "unicode-tag", "high", tag)
    if zero:
        _finding_add(store, "zero-width", "medium" if zero >= 4 else "low", zero)
    if control:
        _finding_add(store, "control-char", "low", control)
    if fmt and not (zero or bidi or tag):
        _finding_add(store, "format-char", "low", fmt)
    return store
def _severity_rank(sev: str) -> int:
    return {"none": 0, "low": 1, "medium": 2, "high": 3}[sev]
def _report_from(text: str, source: str, raw: bytes, sanitize_info: dict) -> tuple[dict, str]:
    # sanitize() is the authoritative cleaned text; callers need it for wrap.
    clean, sanitize_info = sanitize(text)
    store = _findings_from_text(clean, sanitize_info)
    findings = sorted(store.values(),
                      key=lambda x: (-_severity_rank(x["severity"]), x["code"]))
    max_sev = "none"
    if findings:
        max_sev = max((f["severity"] for f in findings), key=_severity_rank)
    if max_sev == "high":
        verdict = "quarantine"
    elif findings:
        verdict = "review"
    else:
        verdict = "clean"
    report = {
        "tool": "context-guard", "version": 1, "ok": True,
        "verdict": verdict, "max_severity": max_sev,
        "input": {
            "source": source, "bytes": len(raw), "chars": len(text),
            "sha256": sha256_bytes(raw),
        },
        "sanitized": {
            "bytes": len(clean.encode("utf-8")), "chars": len(clean),
            "sha256": sha256_bytes(clean.encode("utf-8")),
            **sanitize_info,
        },
        "findings": findings,
        "boundary": "heuristic runtime gate; clean != model is safe",
    }
    return report, clean
def scan_text(text: str, source: str = "text", raw: bytes | None = None,
              max_bytes: int = MAX_INPUT_BYTES) -> dict:
    raw = text.encode("utf-8") if raw is None else raw
    if len(raw) > max_bytes:
        raise ValueError(f"input exceeds {max_bytes} bytes")
    if len(text) > MAX_INPUT_CHARS:
        raise ValueError(f"input exceeds {MAX_INPUT_CHARS} chars")
    report, _ = _report_from(text, source, raw, {})
    return report
def scan_bytes(data: bytes, source: str = "bytes",
               max_bytes: int = MAX_INPUT_BYTES) -> dict:
    if len(data) > max_bytes:
        raise ValueError(f"input exceeds {max_bytes} bytes")
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise ValueError(f"input is not valid UTF-8: {exc}") from exc
    return scan_text(text, source=source, raw=data, max_bytes=max_bytes)

