"""Small local MCP client for this lab when the chat has no native Unreal tool catalog.

Only talks to localhost:8000/mcp. Request files contain the tool schemas discovered
from that editor; no hardcoded Unreal tool implementation or replacement API.
"""
import json
import sys
from pathlib import Path
from urllib.request import Request, urlopen

URL = "http://127.0.0.1:8000/mcp"
headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}


def send(payload):
    request = Request(URL, data=json.dumps(payload).encode("utf-8"), headers=headers, method="POST")
    with urlopen(request, timeout=180) as response:
        session = response.headers.get("Mcp-Session-Id")
        if session:
            headers["Mcp-Session-Id"] = session
        raw = response.read().decode("utf-8")
        if not raw:
            return {}
        if raw.lstrip().startswith("data:") or raw.lstrip().startswith("event:"):
            return json.loads(next(line[5:].strip() for line in raw.splitlines() if line.startswith("data:")))
        return json.loads(raw)


send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
    "protocolVersion": "2025-11-25", "capabilities": {},
    "clientInfo": {"name": "CodexAnimationLab", "version": "1.0"}}})
send({"jsonrpc": "2.0", "method": "notifications/initialized"})
payload = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8-sig"))
result = ([send({"jsonrpc": "2.0", "id": index + 2, **item}) for index, item in enumerate(payload)]
          if isinstance(payload, list) else send({"jsonrpc": "2.0", "id": 2, **payload}))
if len(sys.argv) > 2:
    Path(sys.argv[2]).write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
def concise(value):
    if isinstance(value, str) and len(value) > 15000:
        return value[:500] + f"... [{len(value)} characters saved in response file]"
    if isinstance(value, list):
        return [concise(item) for item in value]
    if isinstance(value, dict):
        return {key: concise(item) for key, item in value.items()}
    return value


print(json.dumps(concise(result), ensure_ascii=False, indent=2))
