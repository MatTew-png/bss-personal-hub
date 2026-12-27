import http.server
import json
import os
import socketserver
import urllib.parse
import urllib.request

PORT = 8765
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SNAPSHOT_PATH = r"C:\Users\_newgen\AppData\Local\Real\workspace\bss_live_snapshot_508390422.json"
LOG_PATH = r"C:\Users\_newgen\AppData\Local\Real\workspace\bss_live_log_508390422.txt"


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass  # keep terminal clean

    def _send_json(self, obj, code=200):
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path in ("/", "/index.html"):
            fp = os.path.join(BASE_DIR, "index.html")
            with open(fp, "rb") as f:
                data = f.read()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return

        if parsed.path == "/api/snapshot":
            try:
                with open(SNAPSHOT_PATH, "r", encoding="utf-8") as f:
                    snap = json.load(f)
                snap["_mtime"] = os.path.getmtime(SNAPSHOT_PATH)
                self._send_json(snap)
            except Exception as e:
                self._send_json({"error": str(e)}, 500)
            return

        if parsed.path == "/api/log":
            lines = []
            if os.path.exists(LOG_PATH):
                try:
                    with open(LOG_PATH, "r", encoding="utf-8", errors="replace") as f:
                        lines = f.read().splitlines()[-60:]
                except Exception:
                    pass
            self._send_json({"lines": lines})
            return

        self.send_response(404)
        self.end_headers()

    def do_POST(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == "/api/webhook":
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length).decode("utf-8", errors="replace")
            try:
                payload = json.loads(raw)
                url = (payload.get("url") or "").strip()
                if not url.startswith("https://discord.com/api/webhooks/") and not url.startswith("https://discordapp.com/api/webhooks/"):
                    self._send_json({"ok": False, "error": "Invalid Discord Webhook URL"}, 400)
                    return
                with open(SNAPSHOT_PATH, "r", encoding="utf-8") as f:
                    s = json.load(f)
                m = s.get("materials", {})
                honey_b = s.get("honey", 0) / 1e9
                embed = {
                    "title": f"BSS Live Report — {s.get('user', 'newlolmin')}",
                    "description": f"**Field:** {s.get('field', '-')}\n**Status:** {(s.get('atlasStatus') or '-').replace(chr(10), ' | ')}",
                    "color": 0xF5B434,
                    "fields": [
                        {"name": "Honey & Gear", "value": f"Honey: **{honey_b:.2f}B**\nTool: `{s.get('gear',{}).get('collector','-')}`\nMask: `{s.get('gear',{}).get('hat','-')}`", "inline": True},
                        {"name": "Diamond Mask Progress", "value": f"DiaEgg: **{m.get('Diamond',0)}/5** (Tickets: {m.get('Ticket',0)})\nBlueExt: **{m.get('BlueExtract',0)}/250** (BB: {m.get('Blueberry',0)})\nOil: **{m.get('Oil',0)}/150** (SF: {m.get('SunflowerSeed',0)})\nGlitter: **{m.get('Glitter',0)}/100** (MC: {m.get('MoonCharm',0)}, MB: {m.get('MagicBean',0)})", "inline": True},
                        {"name": "Hive & Quests", "value": f"Bees: **{len(s.get('bees',[]))}** | SSA: **{s.get('ssaCount',0)}/40**\nActive Quests: **{len(s.get('activeQuests',[]))}**\nRJ: {m.get('RoyalJelly',0)} | Treat: {m.get('Treat',0)}", "inline": False},
                    ],
                }
                req = urllib.request.Request(
                    url,
                    data=json.dumps({"embeds": [embed]}).encode("utf-8"),
                    headers={"Content-Type": "application/json", "User-Agent": "BSSDashboard/1.0"},
                    method="POST",
                )
                with urllib.request.urlopen(req, timeout=10) as resp:
                    self._send_json({"ok": True, "status": resp.status})
            except Exception as e:
                self._send_json({"ok": False, "error": str(e)}, 500)
            return
        self.send_response(404)
        self.end_headers()


if __name__ == "__main__":
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer(("127.0.0.1", PORT), Handler) as httpd:
        print(f"[BSS Dashboard] Serving http://127.0.0.1:{PORT}")
        httpd.serve_forever()
