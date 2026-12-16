"""Ledger service for the Unit 08 recovery lab (reconstruction, see LAB-KIT.md)."""
import json
import os
import runpy
import sqlite3
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

RELEASE = os.environ["RELEASE"]
API_TOKEN = os.environ["API_TOKEN"]
DB = "/data/app.db"
WRITES_PER_MINUTE = 30

lock = threading.Lock()
recent_writes = []


def query(sql, args=()):
    con = sqlite3.connect(DB)
    try:
        with con:
            return con.execute(sql, args).fetchall()
    finally:
        con.close()


def seed():
    query("CREATE TABLE IF NOT EXISTS users (name TEXT PRIMARY KEY, role TEXT)")
    query("CREATE TABLE IF NOT EXISTS notes (id INTEGER PRIMARY KEY, author TEXT, body TEXT)")
    if not query("SELECT 1 FROM users"):
        query("INSERT INTO users VALUES ('alice', 'admin'), ('bob', 'user')")
        query("INSERT INTO notes (author, body) VALUES "
              "('alice', 'opening balance recorded'), ('bob', 'invoice 1001 paid')")


def run_hooks():
    for hook in sorted(Path("/app/hooks").glob("*.py")):
        print("running hook", hook, flush=True)
        runpy.run_path(str(hook))


def report(q):
    """Count pairs of similar notes that mention q."""
    notes = [row[0] for row in query("SELECT body FROM notes ORDER BY id DESC LIMIT 50")]
    pairs = 0
    for a in notes:
        for b in notes:
            if q in a and q in b and set(a.split()) & set(b.split()):
                pairs += 1
    return {"query": q, "notes": len(notes), "similar_pairs": pairs}


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, payload):
        body = (json.dumps(payload) + "\n").encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/health":
            self.reply(200, {"status": "ok", "version": RELEASE})
        elif url.path == "/api/users":
            self.reply(200, [{"name": n, "role": r} for n, r in query("SELECT name, role FROM users ORDER BY name")])
        elif url.path == "/api/notes":
            self.reply(200, [{"id": i, "author": a, "body": b} for i, a, b in query("SELECT id, author, body FROM notes")])
        elif url.path == "/api/report":
            self.reply(200, report(parse_qs(url.query).get("q", [""])[0]))
        else:
            self.reply(404, {"error": "not found"})

    def do_POST(self):
        raw = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if self.path != "/api/notes":
            return self.reply(404, {"error": "not found"})
        if self.headers.get("Authorization") != f"Bearer {API_TOKEN}":
            return self.reply(401, {"error": "bad or missing token"})
        try:
            note = json.loads(raw)
            author, body = str(note["author"]), str(note["body"])
        except (ValueError, KeyError, TypeError):
            return self.reply(400, {"error": "need author and body"})
        with lock:
            now = time.time()
            recent_writes[:] = [t for t in recent_writes if now - t < 60]
            if len(recent_writes) >= WRITES_PER_MINUTE:
                return self.reply(429, {"error": "write limit reached"})
            recent_writes.append(now)
        query("INSERT INTO notes (author, body) VALUES (?, ?)", (author, body))
        self.reply(201, {"status": "created"})


if __name__ == "__main__":
    seed()
    run_hooks()
    print("ledger", RELEASE, "listening", flush=True)
    ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
