import http.server
import os
import subprocess
import sys
import tempfile
import threading


class FixtureHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        content = b"<!doctype html><title>Permission fixture</title>"
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def log_message(self, format, *args):
        pass


def main():
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 18731), FixtureHandler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    environment = os.environ.copy()
    try:
        with tempfile.TemporaryDirectory(prefix="unify-permission-test-") as root:
            resolved = os.path.realpath(root)
            assert os.path.dirname(resolved) == os.path.realpath(tempfile.gettempdir())
            assert os.path.basename(resolved).startswith("unify-permission-test-")
            environment.update({
                "QT_QPA_PLATFORM": "offscreen",
                "QT_QUICK_BACKEND": "software",
                "QTWEBENGINE_CHROMIUM_FLAGS": "--use-fake-device-for-media-stream",
                "XDG_CONFIG_HOME": os.path.join(root, "config"),
                "XDG_DATA_HOME": os.path.join(root, "data"),
                "XDG_CACHE_HOME": os.path.join(root, "cache"),
            })
            for test_file in sys.argv[2:]:
                result = subprocess.run([sys.argv[1], "-input", test_file], env=environment, timeout=60, check=False)
                if result.returncode:
                    return result.returncode
            return 0
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    sys.exit(main())
