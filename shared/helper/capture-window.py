#!/usr/bin/env python3
"""Grab one KWin window into a PNG. Prints a one-line JSON result."""

import base64
import io
import json
import os
import sys
import threading


def fail(reason):
    print(json.dumps({"ok": False, "reason": reason}, ensure_ascii=False))
    return 0


def unpremultiply(image):
    try:
        import numpy as np
        from PIL import Image
        arr = np.array(image)
        alpha = arr[:, :, 3:4].astype("float32")
        rgb = arr[:, :, :3].astype("float32")
        scale = np.divide(255.0, np.maximum(alpha, 1.0))
        scale[alpha[:, :, 0] == 0] = 0
        arr[:, :, :3] = np.clip(rgb * scale, 0, 255).astype("uint8")
        return Image.fromarray(arr, "RGBA")
    except Exception:
        return image


def main():
    if len(sys.argv) < 3:
        return fail("usage")
    handle, dest = sys.argv[1], sys.argv[2]
    if not handle or handle == "undefined":
        return fail("handle")
    try:
        import dbus
        from dbus.types import UnixFd
        from PIL import Image
    except Exception as exc:
        return fail("import:" + type(exc).__name__)

    bus = dbus.SessionBus()
    obj = bus.get_object("org.kde.KWin", "/org/kde/KWin/ScreenShot2")
    iface = dbus.Interface(obj, "org.kde.KWin.ScreenShot2")
    read_fd, write_fd = os.pipe()
    chunks = []

    def reader():
        try:
            while True:
                piece = os.read(read_fd, 1 << 20)
                if not piece:
                    break
                chunks.append(piece)
        except OSError:
            pass

    thread = threading.Thread(target=reader, daemon=True)
    thread.start()
    try:
        options = dbus.Dictionary({
            "include-decoration": dbus.Boolean(True),
            "include-cursor": dbus.Boolean(False),
            "include-shadow": dbus.Boolean(False),
            "native-resolution": dbus.Boolean(False),
        }, signature="sv")
        meta = iface.CaptureWindow(handle, options, UnixFd(write_fd), timeout=6)
    except Exception as exc:
        return fail("capture:" + type(exc).__name__)
    finally:
        try:
            os.close(write_fd)
        except OSError:
            pass
    thread.join(2)
    try:
        os.close(read_fd)
    except OSError:
        pass

    data = b"".join(chunks)
    width = int(meta.get("width", 0) or 0)
    height = int(meta.get("height", 0) or 0)
    stride = int(meta.get("stride", 0) or 0)
    fmt = int(meta.get("format", 0) or 0)
    if width < 2 or height < 2 or stride < 4 or len(data) < stride * height:
        return fail("empty")

    if fmt in (4, 5, 6):
        mode = "BGRA"
        premul = fmt == 6
    elif fmt in (16, 17, 18):
        mode = "RGBA"
        premul = fmt == 18
    else:
        mode = "BGRA"
        premul = False
    try:
        image = Image.frombytes(mode, (width, height), data, "raw", mode, stride, 1)
    except Exception as exc:
        return fail("decode:" + type(exc).__name__)
    limit = 420
    if image.width > limit:
        scaled_h = max(1, round(image.height * limit / image.width))
        resample = Image.Resampling.BILINEAR if image.width > limit * 2 else Image.Resampling.LANCZOS
        image = image.resize((limit, scaled_h), resample)
    if fmt == 4:
        red, green, blue, _alpha = image.split()
        image = Image.merge("RGBA", (red, green, blue, Image.new("L", image.size, 255)))
    elif premul:
        image = unpremultiply(image)
    if dest == "-":
        buf = io.BytesIO()
        image.save(buf, "PNG", optimize=False, compress_level=1)
        encoded = base64.b64encode(buf.getvalue()).decode("ascii")
        print(json.dumps({
            "ok": True,
            "dataUrl": "data:image/png;base64," + encoded,
            "width": image.width,
            "height": image.height,
            "format": fmt,
        }))
        return 0
    folder = os.path.dirname(dest) or "."
    os.makedirs(folder, exist_ok=True)
    image.save(dest, "PNG")
    prefix = os.path.basename(dest).split("-")[0]
    for name in os.listdir(folder):
        full = os.path.join(folder, name)
        if name.startswith(prefix) and name.endswith(".png") and full != dest:
            try:
                os.remove(full)
            except OSError:
                pass
    print(json.dumps({"ok": True, "width": image.width, "height": image.height, "format": fmt}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
