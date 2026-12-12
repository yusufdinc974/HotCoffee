"""Live colour for web apps.

A web app's page tint is a CSS layer whose picture comes from here: one
pixel of the theme's colour, sent as a never-ending multipart stream
(multipart/x-mixed-replace, the same trick as a webcam feed). When the theme
changes, `webapps.theme_all` rewrites the colour file and every open web app
gets the new pixel at once, so the page recolours without reopening.

Only 127.0.0.1 is served, only coloured pixels, and nothing runs inside the
page: no extension and no remote control of the browser (which sites could
notice).
"""
import http.server
import json
import socket
import socketserver
import struct
import sys
import time
import urllib.parse
import zlib
from pathlib import Path

PORT = 47811
URL = f"http://127.0.0.1:{PORT}/tint.png"


def pixel(colour, alpha):
    """A 1x1 RGBA PNG."""
    r, g, b = (int(colour.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    raw = zlib.compress(bytes([0, r, g, b, max(0, min(255, round(alpha * 255)))]))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", raw) + chunk(b"IEND", b""))


def read_state(path):
    try:
        return json.loads(Path(path).read_text())
    except (OSError, ValueError):
        return {}


def frame_for(state, app):
    if not state:
        return pixel("#000000", 0)
    alpha = state.get("apps", {}).get(app, state.get("alpha", 0.15))
    return pixel(state.get("color", "#000000"), float(alpha))


def handler(state_file):
    class Tint(http.server.BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            url = urllib.parse.urlparse(self.path)
            if url.path != "/tint.png":
                self.send_error(404)
                return
            app = urllib.parse.parse_qs(url.query).get("app", [""])[0]
            self.send_response(200)
            self.send_header("Content-Type", "multipart/x-mixed-replace; boundary=hotcoffee")
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            last = None
            try:
                self.wfile.write(b"--hotcoffee\r\n")
                while True:
                    data = frame_for(read_state(state_file), app)
                    if data != last:
                        # the closing boundary goes out at once, so Firefox shows the part straight away
                        self.wfile.write(b"Content-Type: image/png\r\nContent-Length: %d\r\n\r\n" % len(data)
                                         + data + b"\r\n--hotcoffee\r\n")
                        self.wfile.flush()
                        last = data
                    time.sleep(0.4)
            except (BrokenPipeError, ConnectionResetError, OSError):
                return
    return Tint


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def listening():
    try:
        with socket.create_connection(("127.0.0.1", PORT), timeout=0.3):
            return True
    except OSError:
        return False


def serve(state_file):
    try:
        server = Server(("127.0.0.1", PORT), handler(state_file))
    except OSError:
        return 0   # one is running already
    server.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(serve(sys.argv[1]))
