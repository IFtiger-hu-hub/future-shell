#!/usr/bin/env python3
"""Lightweight SQLite store for Future Shell Notes / Todo widget."""

import json
import os
import sqlite3
import sys
import time

DB_DIR = os.path.join(os.path.expanduser("~"), ".local", "share", "future-shell")
DB_PATH = os.path.join(DB_DIR, "notes.db")


def _connect():
    os.makedirs(DB_DIR, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS notes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            kind TEXT NOT NULL DEFAULT 'todo',
            text TEXT NOT NULL,
            done INTEGER NOT NULL DEFAULT 0,
            pinned INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
        )
        """
    )
    conn.commit()
    return conn


def _list_items(conn):
    rows = conn.execute(
        """
        SELECT id, kind, text, done, pinned, created_at, updated_at
        FROM notes
        ORDER BY pinned DESC, done ASC, updated_at DESC, id DESC
        """
    ).fetchall()
    return [
        {
            "id": int(r["id"]),
            "kind": str(r["kind"]),
            "text": str(r["text"]),
            "done": bool(r["done"]),
            "pinned": bool(r["pinned"]),
            "createdAt": int(r["created_at"]),
            "updatedAt": int(r["updated_at"]),
        }
        for r in rows
    ]


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    now = int(time.time())
    conn = _connect()
    try:
        if cmd == "add" and len(sys.argv) >= 4:
            kind = "note" if sys.argv[2] == "note" else "todo"
            text = sys.argv[3].strip()
            if text:
                conn.execute(
                    "INSERT INTO notes (kind, text, done, pinned, created_at, updated_at) VALUES (?, ?, 0, 0, ?, ?)",
                    (kind, text, now, now),
                )
                conn.commit()
        elif cmd == "toggle" and len(sys.argv) >= 3:
            nid = int(sys.argv[2])
            conn.execute(
                "UPDATE notes SET done = CASE WHEN done = 0 THEN 1 ELSE 0 END, updated_at = ? WHERE id = ?",
                (now, nid),
            )
            conn.commit()
        elif cmd == "pin" and len(sys.argv) >= 3:
            nid = int(sys.argv[2])
            row = conn.execute("SELECT pinned FROM notes WHERE id = ?", (nid,)).fetchone()
            if row is not None:
                target = 0 if row["pinned"] else 1
                conn.execute("UPDATE notes SET pinned = 0")
                if target:
                    conn.execute("UPDATE notes SET pinned = 1, updated_at = ? WHERE id = ?", (now, nid))
                conn.commit()
        elif cmd == "update" and len(sys.argv) >= 4:
            nid = int(sys.argv[2])
            text = sys.argv[3].strip()
            if text:
                conn.execute("UPDATE notes SET text = ?, updated_at = ? WHERE id = ?", (text, now, nid))
                conn.commit()
        elif cmd == "delete" and len(sys.argv) >= 3:
            nid = int(sys.argv[2])
            conn.execute("DELETE FROM notes WHERE id = ?", (nid,))
            conn.commit()
        elif cmd == "clear_done":
            conn.execute("DELETE FROM notes WHERE kind = 'todo' AND done = 1")
            conn.commit()

        items = _list_items(conn)
        print(json.dumps({"ok": True, "items": items}, ensure_ascii=False))
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc), "items": []}, ensure_ascii=False))
    finally:
        conn.close()


if __name__ == "__main__":
    main()
