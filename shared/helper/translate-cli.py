#!/usr/bin/env python3
"""Zero-key translation CLI for Future Shell Translate widget.

Primary: Google Translate public endpoint (gtx)
Fallback: MyMemory public API
"""

import json
import sys
import urllib.parse
import urllib.request


def _has_cjk(text: str) -> bool:
    for ch in text:
        if "\u4e00" <= ch <= "\u9fff":
            return True
    return False


def _choose_target(text: str, requested: str) -> str:
    req = (requested or "auto").strip().lower()
    if req in ("zh", "zh-cn", "en"):
        return "zh-CN" if req in ("zh", "zh-cn") else "en"
    return "en" if _has_cjk(text) else "zh-CN"


def _translate_google(text: str, target: str):
    q = urllib.parse.urlencode({
        "client": "gtx",
        "sl": "auto",
        "tl": target,
        "dt": "t",
        "q": text,
    })
    url = f"https://translate.googleapis.com/translate_a/single?{q}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=8) as resp:
        data = json.loads(resp.read().decode("utf-8", errors="replace"))
    chunks = []
    for seg in (data[0] or []):
        if seg and seg[0]:
            chunks.append(str(seg[0]))
    detected = str(data[2]) if len(data) > 2 and data[2] else "auto"
    return "".join(chunks).strip(), detected, "google"


def _translate_mymemory(text: str, target: str):
    src = "zh-CN" if target == "en" else "en"
    q = urllib.parse.urlencode({
        "q": text[:480],
        "langpair": f"{src}|{target}",
    })
    url = f"https://api.mymemory.translated.net/get?{q}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=8) as resp:
        data = json.loads(resp.read().decode("utf-8", errors="replace"))
    out = ((data.get("responseData") or {}).get("translatedText") or "").strip()
    return out, src, "mymemory"


def main():
    if len(sys.argv) < 2:
        print(json.dumps({"ok": False, "error": "empty text"}, ensure_ascii=False))
        return
    requested_target = sys.argv[1] if len(sys.argv) >= 3 else "auto"
    text = (sys.argv[2] if len(sys.argv) >= 3 else sys.argv[1]).strip()
    if not text:
        print(json.dumps({"ok": False, "error": "empty text"}, ensure_ascii=False))
        return

    target = _choose_target(text, requested_target)
    err = ""
    for fn in (_translate_google, _translate_mymemory):
        try:
            translated, detected, source = fn(text, target)
            if translated:
                print(json.dumps({
                    "ok": True,
                    "text": translated,
                    "detected": detected,
                    "target": target,
                    "source": source,
                }, ensure_ascii=False))
                return
        except Exception as exc:
            err = (err + "; " if err else "") + str(exc)

    print(json.dumps({"ok": False, "error": err or "translation failed"}, ensure_ascii=False))


if __name__ == "__main__":
    main()
