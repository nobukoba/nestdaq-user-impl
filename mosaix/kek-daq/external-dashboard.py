"""Use the external dashboard, keeping the DAQ's post-run products available."""
import importlib.util
from pathlib import Path
import sys

root = Path("/home/spadi/eic/EICTelescopeOnlineAlignment")
sys.path.insert(0, str(root))
from visualization.mosaix import server

local = Path("/home/spadi/kobayash/src/eic/visualization/mosaix")
spec = importlib.util.spec_from_file_location("daq_products", local / "server.py")
products = importlib.util.module_from_spec(spec)
spec.loader.exec_module(products)
page = (server.HERE / "index.html").read_bytes()
if b'data-tab="statistics"' not in page or not (server.HERE / "statistics.js").is_file():
    raise SystemExit("Missing Statistics dashboard in " + str(root))
links = b'<nav id="products" style="display:flex;gap:16px;background:#182536"></nav><script defer src="/products.js"></script>'
page = page.replace(b"</header>", b"</header>" + links, 1)


class Dashboard(server.Handler):
    def serve(self, body):
        route = self.path.partition("?")[0]
        if route in ("/beam.html", "/beam.js", "/tiles.csv", "/products.js"):
            return products.Handler.serve(self, body)
        if route != "/":
            return super().serve(body)
        port = self.server.server_port
        if self.headers.get("Host") not in (f"localhost:{port}", f"127.0.0.1:{port}"):
            return self.send_error(403)
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(page)))
        self.end_headers()
        if body:
            self.wfile.write(page)


server.Handler = Dashboard
server.main()
