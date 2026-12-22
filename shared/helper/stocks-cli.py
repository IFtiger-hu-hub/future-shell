#!/usr/bin/env python3
"""Fetch stock / index quotes for Future Shell Stocks widget.

Primary source: Tencent Finance (qt.gtimg.cn)
Fallback source: Sina Finance (hq.sinajs.cn)
"""

import json
import sys
import urllib.request

DEFAULT_SYMBOLS = [
    "sh000001",  # 上证指数
    "sz399001",  # 深证成指
    "sz399006",  # 创业板指
    "hk00700",   # 腾讯控股
    "usAAPL",    # 苹果
]


def _normalize_symbol(sym: str) -> str:
    s = sym.strip()
    if not s:
        return ""
    low = s.lower()
    if low.startswith(("sh", "sz", "bj", "hk")):
        return low
    if low.startswith("us"):
        return "us" + s[2:].upper()
    if s.isdigit():
        if len(s) == 5:
            return "hk" + s
        if len(s) == 6:
            return ("sh" if s.startswith(("5", "6", "9")) else "sz") + s
    if s.isascii() and s.isalpha():
        return "us" + s.upper()
    return s


def _fetch_tencent(symbols):
    url = "https://qt.gtimg.cn/q=" + ",".join(symbols)
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "Mozilla/5.0",
            "Referer": "https://gu.qq.com/",
        },
    )
    with urllib.request.urlopen(req, timeout=6) as resp:
        raw = resp.read().decode("gb18030", errors="replace")

    results = []
    for line in raw.splitlines():
        line = line.strip()
        if not line.startswith("v_") or "=\"" not in line:
            continue
        key, rest = line.split("=\"", 1)
        sym = key[2:]
        payload = rest.rstrip("\";")
        parts = payload.split("~")
        if len(parts) < 35:
            continue
        name = parts[1].strip()
        code = parts[2].strip() or sym
        try:
            price = float(parts[3])
            prev_close = float(parts[4])
            change = float(parts[31]) if parts[31] else (price - prev_close)
            pct = float(parts[32]) if parts[32] else (
                ((price - prev_close) / prev_close * 100.0) if prev_close else 0.0
            )
            high = float(parts[33]) if parts[33] else price
            low = float(parts[34]) if parts[34] else price
        except ValueError:
            continue
        results.append({
            "symbol": sym,
            "code": code,
            "name": name,
            "price": round(price, 3 if sym.startswith("us") else 2),
            "prevClose": round(prev_close, 3 if sym.startswith("us") else 2),
            "change": round(change, 3 if sym.startswith("us") else 2),
            "pct": round(pct, 2),
            "high": round(high, 2),
            "low": round(low, 2),
            "source": "tencent",
        })
    return results


def _fetch_sina(symbols):
    sina_map = {}
    sina_syms = []
    for sym in symbols:
        if sym.startswith("us"):
            s_sym = "gb_" + sym[2:].lower()
        else:
            s_sym = sym.lower()
        sina_map[s_sym] = sym
        sina_syms.append(s_sym)

    url = "https://hq.sinajs.cn/list=" + ",".join(sina_syms)
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "Mozilla/5.0",
            "Referer": "https://finance.sina.com.cn/",
        },
    )
    with urllib.request.urlopen(req, timeout=6) as resp:
        raw = resp.read().decode("gb18030", errors="replace")

    results = []
    for line in raw.splitlines():
        line = line.strip()
        if not line.startswith("var hq_str_") or "=\"" not in line:
            continue
        key, rest = line.split("=\"", 1)
        s_sym = key[len("var hq_str_"):]
        sym = sina_map.get(s_sym, s_sym)
        payload = rest.rstrip("\";")
        if not payload:
            continue
        parts = payload.split(",")
        try:
            if sym.startswith("hk") and len(parts) >= 9:
                name = parts[1].strip()
                prev_close = float(parts[3])
                price = float(parts[6])
                change = float(parts[7])
                pct = float(parts[8])
                high = float(parts[4]) if parts[4] else price
                low = float(parts[5]) if parts[5] else price
            elif sym.startswith("us") and len(parts) >= 8:
                name = parts[0].strip()
                price = float(parts[1])
                pct = float(parts[2])
                change = float(parts[4])
                high = float(parts[6]) if parts[6] else price
                low = float(parts[7]) if parts[7] else price
                prev_close = price - change
            elif len(parts) >= 6:
                name = parts[0].strip()
                prev_close = float(parts[2])
                price = float(parts[3])
                high = float(parts[4]) if parts[4] else price
                low = float(parts[5]) if parts[5] else price
                change = price - prev_close
                pct = (change / prev_close * 100.0) if prev_close else 0.0
            else:
                continue
        except ValueError:
            continue
        results.append({
            "symbol": sym,
            "code": sym[2:] if len(sym) > 2 else sym,
            "name": name,
            "price": round(price, 3 if sym.startswith("us") else 2),
            "prevClose": round(prev_close, 3 if sym.startswith("us") else 2),
            "change": round(change, 3 if sym.startswith("us") else 2),
            "pct": round(pct, 2),
            "high": round(high, 2),
            "low": round(low, 2),
            "source": "sina",
        })
    return results


def main():
    raw_args = sys.argv[1:]
    if raw_args:
        symbols = []
        for a in raw_args:
            for part in a.split(","):
                ns = _normalize_symbol(part)
                if ns and ns not in symbols:
                    symbols.append(ns)
    else:
        symbols = list(DEFAULT_SYMBOLS)

    if not symbols:
        print(json.dumps({"ok": True, "source": "none", "items": []}, ensure_ascii=False))
        return

    items = []
    source = "tencent"
    error = ""
    try:
        items = _fetch_tencent(symbols)
    except Exception as exc:
        error = str(exc)

    if not items:
        source = "sina"
        try:
            items = _fetch_sina(symbols)
            error = ""
        except Exception as exc:
            error = (error + "; " if error else "") + str(exc)

    print(json.dumps({
        "ok": len(items) > 0,
        "source": source if items else "none",
        "items": items,
        "error": error,
    }, ensure_ascii=False))


if __name__ == "__main__":
    main()
