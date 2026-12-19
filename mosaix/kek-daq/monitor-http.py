"""Read-only KEK interface for the local DAQ dashboards."""
import select
import http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
import re
import shutil

import sys

port, parent = map(int, sys.argv[1:])
if port not in (5957, 18084):
    raise SystemExit("Unknown dashboard")
parent_fd = os.pidfd_open(parent)
if os.getppid() != parent:
    raise SystemExit("Monitor launcher unavailable")

class Monitor(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.partition('?')[0]
        if self.headers.get('Host', '').lower() != f'daq-host:{port}':
            return self.send_error(403)
        if port == 5957:
            if not re.fullmatch(r'/(tracks/((monitor|planes|view)\.html|data\.json)|Objects/MOSAIX/(Overview|Tracks)/root\.json|jsrootsys/(?:[\w.-]+/)*[\w.-]+\.(?:m?js|css|json|wasm|woff2?|ttf|svg|png|gif))', path) or '..' in path:
                return self.send_error(404)
        elif not re.fullmatch(r'/[\w.-]*', path) or '..' in path:
            return self.send_error(404)
        conn = http.client.HTTPConnection('127.0.0.1', port, timeout=15)
        try:
            conn.request('GET', path)
            response = conn.getresponse()
            self.send_response(response.status)
            for name in ('Content-Type', 'Content-Length', 'Content-Encoding'):
                if response.getheader(name):
                    self.send_header(name, response.getheader(name))
            self.send_header('Cache-Control', 'no-store')
            self.end_headers()
            if self.command == 'GET':
                shutil.copyfileobj(response, self.wfile)
        except (BrokenPipeError, ConnectionResetError):
            pass
        except (OSError, http.client.HTTPException):
            self.send_error(502)
        finally:
            conn.close()

    do_HEAD = do_GET

with ThreadingHTTPServer(('192.0.2.10', port), Monitor) as server:
    server.timeout = 1
    while True:
        ready, _, _ = select.select([parent_fd, server], [], [])
        if parent_fd in ready:
            break
        server.handle_request()
