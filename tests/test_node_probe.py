import http.server
import socketserver
import threading
import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "monitor"))
import node_probe  # noqa: E402


class QuietHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok")

    def log_message(self, format: str, *args: object) -> None:
        return


class TestNodeProbe(unittest.TestCase):
    def test_http_probe_and_prometheus_format(self) -> None:
        httpd = socketserver.TCPServer(("127.0.0.1", 0), QuietHandler)
        port = httpd.server_address[1]
        thread = threading.Thread(target=httpd.serve_forever, daemon=True)
        thread.start()
        try:
            res = node_probe.probe_target("web_primary", f"http://127.0.0.1:{port}/healthz")
            self.assertTrue(res.healthy)
            prom = node_probe.render_prometheus([res])
            self.assertIn('edge_ha_target_up{service="web_primary"', prom)
            self.assertIn("} 1", prom)
        finally:
            httpd.shutdown()
            httpd.server_close()


if __name__ == "__main__":
    unittest.main()
