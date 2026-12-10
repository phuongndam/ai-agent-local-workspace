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

# Report labels and Vietnamese phrases that mean "the owner has to look / decide / approve".
_TRIGGERS = re.compile(
    r"\[(?:PLANNING|XONG|V[ẤA]N Đ[ỀE]|C[ẦA]N DUY[ỆE]T)\]"
    r"|(?:chờ|cần|xin|nhờ)\s+(?:anh|chủ máy)\s+(?:duyệt|quyết|xác nhận|cho phép|đồng ý|chọn|kiểm tra|cấp)"
    r"|(?:anh|chủ máy)\s+(?:duyệt|quyết định|xác nhận|cho phép)\s+(?:giúp|giùm|nhé|ạ|tại|trong|bài)"
    r"|cần\s+(?:anh|chủ máy)\b"
    r"|việc còn lại của (?:anh|chủ máy)",
    re.IGNORECASE,
)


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
    if not mention or mention.lower() in response_text.lower():
        return None
    if not _TRIGGERS.search(response_text):
        return None
    return f"{mention} {response_text}"


def register(ctx):
    ctx.register_hook("transform_llm_output", _ping)
