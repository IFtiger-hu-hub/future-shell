#!/usr/bin/env python3
"""Automatic build-time HarfBuzz subsetter for MaterialSymbolsRounded.ttf.

Scans all .qml and .js files in the repository for lowercase string literals,
shapes each candidate against the full MaterialSymbolsRounded.ttf via libharfbuzz
to discover every valid icon ligature glyph ID, subsets the font (preserving GSUB
ligatures and FILL/wght/GRAD/opsz variable axes) via libharfbuzz-subset, and
self-verifies 100% ligature resolution on the resulting subset font.
"""
import ctypes
import glob
import os
import re
import sys
from typing import Dict, Set


class HbGlyphInfo(ctypes.Structure):
    _fields_ = [
        ("codepoint", ctypes.c_uint32),
        ("mask", ctypes.c_uint32),
        ("cluster", ctypes.c_uint32),
        ("var1", ctypes.c_uint32),
        ("var2", ctypes.c_uint32),
    ]


def _tag(s: str) -> int:
    b = s.encode("ascii")
    return (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3]


def main() -> int:
    if len(sys.argv) < 4:
        sys.stderr.write(f"Usage: {sys.argv[0]} <repo_root> <input_ttf> <output_ttf>\n")
        return 1

    repo_root, in_ttf, out_ttf = sys.argv[1], sys.argv[2], sys.argv[3]

    hb = ctypes.CDLL("libharfbuzz.so.0")
    hbs = ctypes.CDLL("libharfbuzz-subset.so.0")

    hb.hb_blob_create_from_file_or_fail.argtypes = [ctypes.c_char_p]
    hb.hb_blob_create_from_file_or_fail.restype = ctypes.c_void_p
    hb.hb_blob_destroy.argtypes = [ctypes.c_void_p]
    hb.hb_blob_get_data.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint)]
    hb.hb_blob_get_data.restype = ctypes.POINTER(ctypes.c_char)

    hb.hb_face_create.argtypes = [ctypes.c_void_p, ctypes.c_uint]
    hb.hb_face_create.restype = ctypes.c_void_p
    hb.hb_face_destroy.argtypes = [ctypes.c_void_p]
    hb.hb_face_reference_blob.argtypes = [ctypes.c_void_p]
    hb.hb_face_reference_blob.restype = ctypes.c_void_p

    hb.hb_font_create.argtypes = [ctypes.c_void_p]
    hb.hb_font_create.restype = ctypes.c_void_p
    hb.hb_font_destroy.argtypes = [ctypes.c_void_p]

    hb.hb_buffer_create.restype = ctypes.c_void_p
    hb.hb_buffer_destroy.argtypes = [ctypes.c_void_p]
    hb.hb_buffer_clear_contents.argtypes = [ctypes.c_void_p]
    hb.hb_buffer_add_utf8.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_uint, ctypes.c_int]
    hb.hb_buffer_guess_segment_properties.argtypes = [ctypes.c_void_p]
    hb.hb_buffer_get_length.argtypes = [ctypes.c_void_p]
    hb.hb_buffer_get_length.restype = ctypes.c_uint
    hb.hb_buffer_get_glyph_infos.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint)]
    hb.hb_buffer_get_glyph_infos.restype = ctypes.POINTER(HbGlyphInfo)
    hb.hb_shape.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint]

    hb.hb_set_add.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    hb.hb_set_del.argtypes = [ctypes.c_void_p, ctypes.c_uint32]

    hbs.hb_subset_input_create_or_fail.restype = ctypes.c_void_p
    hbs.hb_subset_input_destroy.argtypes = [ctypes.c_void_p]
    hbs.hb_subset_input_unicode_set.argtypes = [ctypes.c_void_p]
    hbs.hb_subset_input_unicode_set.restype = ctypes.c_void_p
    hbs.hb_subset_input_glyph_set.argtypes = [ctypes.c_void_p]
    hbs.hb_subset_input_glyph_set.restype = ctypes.c_void_p
    hbs.hb_subset_input_set.argtypes = [ctypes.c_void_p, ctypes.c_int]
    hbs.hb_subset_input_set.restype = ctypes.c_void_p
    hbs.hb_subset_input_set_flags.argtypes = [ctypes.c_void_p, ctypes.c_uint]
    hbs.hb_subset_input_set_axis_range.argtypes = [
        ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint32,
        ctypes.c_float, ctypes.c_float, ctypes.c_float
    ]
    hbs.hb_subset_input_set_axis_range.restype = ctypes.c_int
    hbs.hb_subset_or_fail.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
    hbs.hb_subset_or_fail.restype = ctypes.c_void_p

    # 1. Collect all potential lowercase icon ligature tokens across all QML & JS sources
    token_re = re.compile(r"""["']([a-z][a-z0-9_]{1,42})["']""")
    candidates: Set[str] = {
        # Common system dynamic fallback icons (wifi/volume/battery levels, etc.)
        "wifi", "wifi_off", "wifi_1_bar", "wifi_2_bar", "network_wifi_1_bar",
        "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_off",
        "signal_wifi_4_bar", "signal_wifi_bad", "volume_off", "volume_mute",
        "volume_down", "volume_up", "battery_0_bar", "battery_1_bar",
        "battery_2_bar", "battery_3_bar", "battery_4_bar", "battery_5_bar",
        "battery_6_bar", "battery_full", "battery_alert", "battery_charging_full",
        "bluetooth", "bluetooth_connected", "bluetooth_disabled", "bluetooth_searching",
        "wb_sunny", "clear_night", "partly_cloudy_day", "partly_cloudy_night",
        "cloud", "foggy", "rainy", "ac_unit", "thunderstorm", "water_drop",
    }
    for ext in ("**/*.qml", "**/*.js"):
        for path in glob.glob(os.path.join(repo_root, ext), recursive=True):
            if "/dist/" in path:
                continue
            try:
                with open(path, "r", encoding="utf-8", errors="ignore") as f:
                    txt = f.read()
                for m in token_re.finditer(txt):
                    candidates.add(m.group(1))
            except OSError:
                pass

    blob = hb.hb_blob_create_from_file_or_fail(in_ttf.encode("utf-8"))
    if not blob:
        sys.stderr.write(f"Failed to open font: {in_ttf}\n")
        return 1
    face = hb.hb_face_create(blob, 0)
    font = hb.hb_font_create(face)
    buf = hb.hb_buffer_create()

    def shape_single(fnt: int, text: str) -> int:
        hb.hb_buffer_clear_contents(buf)
        b = text.encode("utf-8")
        hb.hb_buffer_add_utf8(buf, b, len(b), 0, len(b))
        hb.hb_buffer_guess_segment_properties(buf)
        hb.hb_shape(fnt, buf, None, 0)
        n = hb.hb_buffer_get_length(buf)
        if n != 1:
            return 0
        cnt = ctypes.c_uint(0)
        infos = hb.hb_buffer_get_glyph_infos(buf, ctypes.byref(cnt))
        return int(infos[0].codepoint)

    # Also gather base single-character ASCII glyph IDs used as GSUB ligature inputs
    ascii_chars = "abcdefghijklmnopqrstuvwxyz0123456789_"
    base_gids: Set[int] = {0}
    for ch in ascii_chars:
        g = shape_single(font, ch)
        if g > 0:
            base_gids.add(g)

    # Discover every token that resolves to a dedicated icon ligature glyph (not just a 1-char letter)
    icon_gids: Dict[str, int] = {}
    for tok in sorted(candidates):
        if len(tok) < 2:
            continue
        gid = shape_single(font, tok)
        if gid > 0 and gid not in base_gids:
            icon_gids[tok] = gid

    inp = hbs.hb_subset_input_create_or_fail()
    if not inp:
        sys.stderr.write("hb_subset_input_create_or_fail returned NULL\n")
        return 1
    uset = hbs.hb_subset_input_unicode_set(inp)
    gset = hbs.hb_subset_input_glyph_set(inp)

    # Disable transitive GSUB layout closure over 'a'..'z' (which would otherwise pull in all 3,500+ ligatures!)
    # HB_SUBSET_FLAGS_NO_LAYOUT_CLOSURE = 0x00000200
    hbs.hb_subset_input_set_flags(inp, 0x00000200)

    for ch in ascii_chars:
        hb.hb_set_add(uset, ord(ch))
    for g in base_gids:
        hb.hb_set_add(gset, g)
    for g in icon_gids.values():
        hb.hb_set_add(gset, g)

    # Narrow variable axes to actual UI ranges (FILL 0..1, wght 400..700, GRAD -25..0, opsz 20..48)
    nan_val = float("nan")
    hbs.hb_subset_input_set_axis_range(inp, face, _tag("FILL"), 0.0, 1.0, nan_val)
    hbs.hb_subset_input_set_axis_range(inp, face, _tag("wght"), 400.0, 700.0, nan_val)
    hbs.hb_subset_input_set_axis_range(inp, face, _tag("GRAD"), -25.0, 0.0, nan_val)
    hbs.hb_subset_input_set_axis_range(inp, face, _tag("opsz"), 20.0, 48.0, nan_val)

    sub_face = hbs.hb_subset_or_fail(face, inp)
    if not sub_face:
        sys.stderr.write("hb_subset_or_fail returned NULL\n")
        return 1

    # Self-verify 100% of discovered icon ligatures resolve in the subsetted face!
    sub_font = hb.hb_font_create(sub_face)
    sub_base_gids = {shape_single(sub_font, ch) for ch in ascii_chars}
    failed = []
    for name in sorted(icon_gids.keys()):
        sg = shape_single(sub_font, name)
        if sg <= 0 or sg in sub_base_gids:
            failed.append(name)

    if failed:
        sys.stderr.write(f"Subset ligature verification failed for {len(failed)} icons: {failed[:10]}\n")
        return 1

    out_blob = hb.hb_face_reference_blob(sub_face)
    out_len = ctypes.c_uint(0)
    out_ptr = hb.hb_blob_get_data(out_blob, ctypes.byref(out_len))
    if not out_ptr or out_len.value == 0:
        sys.stderr.write("hb_blob_get_data returned empty output\n")
        return 1
    raw_bytes = ctypes.string_at(out_ptr, out_len.value)

    os.makedirs(os.path.dirname(os.path.abspath(out_ttf)), exist_ok=True)
    tmp_ttf = out_ttf + ".tmp"
    with open(tmp_ttf, "wb") as f:
        f.write(raw_bytes)
    os.replace(tmp_ttf, out_ttf)

    in_kb = os.path.getsize(in_ttf) / 1024.0
    out_kb = len(raw_bytes) / 1024.0
    print(f"Subset verified {len(icon_gids)} icons: {in_kb:.1f} KiB -> {out_kb:.1f} KiB ({100.0 * (1.0 - out_kb / in_kb):.1f}% smaller)")

    hb.hb_blob_destroy(out_blob)
    hb.hb_font_destroy(sub_font)
    hb.hb_face_destroy(sub_face)
    hbs.hb_subset_input_destroy(inp)
    hb.hb_buffer_destroy(buf)
    hb.hb_font_destroy(font)
    hb.hb_face_destroy(face)
    hb.hb_blob_destroy(blob)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
