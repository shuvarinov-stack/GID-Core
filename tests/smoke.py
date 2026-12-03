#!/usr/bin/env python3
"""Exercise the built AMD64 binary and local HTTP API, not actual router routing."""
import json
import pathlib
import secrets
import shutil
import subprocess
import tempfile
import time
import urllib.error
import urllib.request

root = pathlib.Path(__file__).resolve().parents[1]
binary = root / "dist/git-core-linux-amd64"
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
token = secrets.token_hex(32)
with tempfile.TemporaryDirectory() as tmp:
    data = pathlib.Path(tmp)
    shutil.copytree(root / "dashboard", data / "ui")
    cfg = data / "config.yaml"
    cfg.write_text(f"""mixed-port: 17890
allow-lan: false
bind-address: 127.0.0.1
mode: rule
log-level: warning
ipv6: false
external-controller: 127.0.0.1:19090
external-ui: ui
secret: "{token}"
external-controller-cors:
  allow-origins: ["http://127.0.0.1:19090"]
  allow-private-network: false
proxy-groups:
  - name: AUTO
    type: fallback
    proxies: [DIRECT, REJECT]
    url: "http://127.0.0.1:19091/"
    interval: 3600
rules:
  - MATCH,AUTO
""")
    cmd = [str(binary), "-d", str(data), "-f", str(cfg)]
    subprocess.run([*cmd, "-t"], check=True, timeout=30)
    def request(path, auth=True, method="GET"):
        headers = {"Authorization": "Bearer " + token} if auth else {}
        req = urllib.request.Request("http://127.0.0.1:19090" + path, headers=headers, method=method)
        with opener.open(req, timeout=3) as res:
            return res.read()
    with (data / "process.log").open("w+") as log:
        proc = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT)
        try:
            for _ in range(50):
                if proc.poll() is not None:
                    raise RuntimeError("Core exited during startup")
                try:
                    version = json.loads(request("/version"))
                    break
                except (OSError, ValueError):
                    time.sleep(.2)
            else:
                raise RuntimeError("API did not start")
            assert "GIT-0.1.0" in version["version"], version
            try:
                request("/version", auth=False)
            except urllib.error.HTTPError as error:
                assert error.code == 401, error.code
            else:
                raise AssertionError("API allowed unauthenticated access")
            assert "GIT" in request("/ui/", auth=False).decode()
            assert b"fetch(" in request("/ui/app.js", auth=False)
            assert b"color-scheme" in request("/ui/style.css", auth=False)
            proxies = json.loads(request("/proxies"))["proxies"]
            assert proxies["AUTO"]["type"] == "Fallback", proxies["AUTO"]
            request("/proxies/AUTO", method="DELETE")
            assert not json.loads(request("/proxies/AUTO")).get("fixed")
            assert "providers" in json.loads(request("/providers/proxies"))
            print("PASS: config, API auth, dashboard files, proxy group and reset endpoint")
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
            log.seek(0)
            print(log.read())
