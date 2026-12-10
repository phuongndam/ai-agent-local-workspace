"""owner-ping: @mention the owner on Mattermost replies that need the owner.

The SOULs ask ai-lead to tag the owner on [PLANNING] / [XONG] / [VAN DE] messages and whenever the
owner must approve or decide. A model does not always remember (and a session started before a SOUL
change keeps its old system prompt), so this hook adds the mention deterministically.

The owner's username is NOT in git: install\\05-setup-agents.ps1 writes it to owner.txt next to this
file (from OWNER_USERNAME in config\\hermes\\mattermost.local.env).
"""

from __future__ import annotations

import os
import re

_HERE = os.path.dirname(os.path.abspath(__file__))

# A report label opens a line ("[XONG] ...", "**[PLANNING]** ..."). Mentioned inside a sentence, as in
# "no need for `[PLANNING]`", it is not a report: that pinged the owner on a hand-off on 2026-12-10.
_LABEL = re.compile(
    r"^[ \t>*_#-]*\[(?:PLANNING|XONG|V[ẤA]N Đ[ỀE]|C[ẦA]N DUY[ỆE]T)\]",
    re.IGNORECASE | re.MULTILINE,
)
# Vietnamese phrases that mean "the owner has to look / decide / approve".
_ASKS = re.compile(
    r"(?:chờ|cần|xin|nhờ)\s+(?:anh|chủ máy)\s+(?:duyệt|quyết|xác nhận|cho phép|đồng ý|chọn|kiểm tra|cấp)"
    r"|(?:anh|chủ máy)\s+(?:duyệt|quyết định|xác nhận|cho phép)\s+(?:giúp|giùm|nhé|ạ|tại|trong|bài)"
    r"|cần\s+(?:anh|chủ máy)\b"
    r"|việc còn lại của (?:anh|chủ máy)",
    re.IGNORECASE,
)
# A message that hands work to another bot is for that bot, not a report to the owner.
_HANDOFF = re.compile(r"(?<![\w@])@ai-[a-z]+", re.IGNORECASE)


def needs_owner(text: str) -> bool:
    if _LABEL.search(text):
        return True
    return bool(_ASKS.search(text)) and not _HANDOFF.search(text)


def _owner_mention() -> str:
    try:
        with open(os.path.join(_HERE, "owner.txt"), encoding="utf-8") as fh:
            name = fh.read().strip().lstrip("@")
    except OSError:
        return ""
    return f"@{name}" if re.fullmatch(r"[A-Za-z0-9._-]{1,64}", name or "") else ""


def _ping(response_text, platform=None, **_):
    if (platform or "").lower() != "mattermost" or not isinstance(response_text, str):
        return None
    mention = _owner_mention()
    if not mention:
        return None
    # The model sometimes writes "@[owner]", which Mattermost shows as text, not a mention.
    fixed = re.sub(r"@\[" + re.escape(mention[1:]) + r"\]", mention, response_text, flags=re.IGNORECASE)
    if mention.lower() in fixed.lower():
        return fixed if fixed != response_text else None
    if not needs_owner(fixed):
        return None
    return f"{mention} {fixed}"


def register(ctx):
    ctx.register_hook("transform_llm_output", _ping)
