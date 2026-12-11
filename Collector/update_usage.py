#!/usr/bin/env python3
"""Collect Muse / Codex / FreeLLMAPI-pool usage into one JSON and publish it to Google Drive.

Output JSON (flat keys, Widgy-friendly) is written locally and uploaded to a
fixed Drive file whose ID is kept in drive-state.json next to this script, so
the file's link stays stable across updates.
"""
import argparse
import json
import sqlite3
from collections import Counter
from contextlib import closing
from fractions import Fraction
import re
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path

JST = timezone(timedelta(hours=9))
HERE = Path(__file__).resolve().parent
LOCAL_JSON = HERE / "usage.json"
STATE = HERE / "drive-state.json"
GWS = "/opt/hatch/bin/hatch_gws_cli"
FREELLM = Path.home() / "workspace/custom-connectors/custom.freellmapi/bin/freellmapi.py"

MONTHS = {m: i + 1 for i, m in enumerate(
    ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"])}


def run(cmd, timeout=60):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)


def md_hm(dt):
    return f"{dt.month}/{dt.day} {dt.hour:02d}:{dt.minute:02d}"


def collect_claude():
    out = {"claude_left": None, "claude_reset": None,
           "claude_extra_left": None, "claude_extra_tokens": None}
    try:
        r = run(["subscription-status", "status"], timeout=30)
        text = r.stdout or ""
    except Exception:
        return out
    m = re.search(r"Usage:\s*(\d+)%\s*of free weekly limit", text)
    if m:
        out["claude_left"] = 100 - int(m.group(1))
    m = re.search(r"Weekly limit resets (\w+) (\d+) at (\d+):(\d+) (AM|PM)", text)
    if m and m.group(1) in MONTHS:
        hour = int(m.group(3)) % 12 + (12 if m.group(5) == "PM" else 0)
        out["claude_reset"] = f"{MONTHS[m.group(1)]}/{int(m.group(2))} {hour:02d}:{m.group(4)}"
    m = re.search(r"Additional tokens:\s*(\d+)% used \((\d+)M tokens left\)", text)
    if m:
        out["claude_extra_left"] = 100 - int(m.group(1))
        out["claude_extra_tokens"] = f"{m.group(2)}M"
    return out


def collect_codex():
    out = {"codex_left": None, "codex_reset": None, "codex_asof": None}
    sessions = Path.home() / ".codex" / "sessions"
    files = sorted(sessions.rglob("rollout-*.jsonl"),
                   key=lambda p: p.stat().st_mtime, reverse=True)
    tail = ""
    matches = []
    for f in files[:5]:
        try:
            raw = subprocess.run(["tail", "-c", "8000000", str(f)],
                                 capture_output=True, timeout=30).stdout
            tail = raw.decode("utf-8", errors="ignore")
        except Exception:
            continue
        matches = list(re.finditer(
            r'"rate_limits":\{"limit_id":"codex".*?"primary":\{"used_percent":([\d.]+),'
            r'"window_minutes":(\d+),"resets_at":(\d+)\}'
            r'(?:,"secondary":\{"used_percent":([\d.]+),"window_minutes":(\d+),'
            r'"resets_at":(\d+)\})?', tail, re.S))
        if matches:
            break
    if not matches:
        return out
    p_used, p_window, p_reset, s_used, s_window, s_reset = matches[-1].groups()
    # The widget promises the WEEKLY remaining, which is Codex's secondary
    # window (10080 min). The primary window is the 5-hour limit; reading it
    # (the old behaviour) made the collector fabricate 100% at every 5-hour
    # rollover. Fall back to primary only if secondary is absent.
    if s_used is not None:
        used, window_min, resets_at = s_used, s_window, s_reset
    else:
        used, window_min, resets_at = p_used, p_window, p_reset
    used = float(used); window_min = int(window_min); resets_at = int(resets_at)
    now = int(time.time())
    # If the recorded window already rolled over, advance reset by whole windows
    # and treat usage as a fresh window until Codex runs again.
    while resets_at <= now:
        resets_at += window_min * 60
        used = 0.0
    out["codex_left"] = round(100 - used)
    out["codex_reset"] = md_hm(datetime.fromtimestamp(resets_at, JST))
    ts = list(re.finditer(r'"timestamp":"([^"]+)"', tail))
    if ts:
        try:
            dt = datetime.fromisoformat(ts[-1].group(1).replace("Z", "+00:00"))
            out["codex_asof"] = md_hm(dt.astimezone(JST))
        except Exception:
            pass
    return out


def pool_ping():
    try:
        r = run(["python3", str(FREELLM), "ping"], timeout=30)
        return '"ok"' in (r.stdout or "")
    except Exception:
        return False


CODE_MODELS = {
    ("ovh", "Qwen3.5-397B-A17B"),
    ("ovh", "Qwen3.8-27B"),
    ("ovh", "Qwen3.6-27B"),
    ("ovh", "gpt-oss-120b"),
    ("ovh", "gpt-oss-20b"),
    ("kilo", "nvidia/nemotron-3-ultra-550b-a55b:free"),
    ("powertokens", "glm-4.7-flash"),
}
POOL_GROUPS = ("cdPool", "txPool")
POOL_DB = Path.home() / "workspace/tools/freellmapi/server/data/freeapi.db"


def pool_remaining_pct(db=POOL_DB):
    """Calculate independent percentages against the known hourly quotas."""
    try:
        with closing(sqlite3.connect(db.as_uri() + "?mode=ro", uri=True, timeout=5)) as con:
            con.execute("BEGIN")
            models = set(con.execute(
                "SELECT platform, model_id FROM models WHERE enabled=1"
            ))
            cooldown = set(con.execute(
                "SELECT DISTINCT platform, model_id FROM rate_limit_cooldowns "
                "WHERE expires_at_ms > ?", (int(time.time() * 1000),)
            ))
            used = {(platform, model): count for platform, model, count in con.execute(
                "SELECT platform, model_id, COUNT(*) FROM requests "
                "WHERE created_at > datetime('now', '-1 hour') "
                "GROUP BY platform, model_id"
            )}
    except sqlite3.Error as error:
        print(f"Pool capacity unavailable: {error}", file=sys.stderr)
        return {group: (None, None) for group in POOL_GROUPS}

    kilo_count = sum(platform == "kilo" for platform, _ in models)
    quota = {"ovh": 120, "kilo": Fraction(200, kilo_count) if kilo_count else 0}
    counts = Counter()
    total = Counter()
    remaining = Counter()
    for model in models:
        group = "cdPool" if model in CODE_MODELS else "txPool"
        counts[group] += 1
        capacity = quota.get(model[0])
        # Providers with no known hourly quota are counted as models only.
        if capacity is None:
            continue
        total[group] += capacity
        if model not in cooldown:
            remaining[group] += capacity
        remaining[group] -= used.get(model, 0)

    return {
        group: (round(100 * max(0, remaining[group]) / total[group])
                if total[group] else None, counts[group])
        for group in POOL_GROUPS
    }


def collect_pool(db=POOL_DB, recover=True):
    online = pool_ping()
    if not online and recover:
        # Documented recovery: reinstall unit if wiped, restart, re-ping once.
        try:
            run(["bash", str(Path.home() / "workspace/tools/freellmapi/install-service.sh")],
                timeout=120)
            run(["systemctl", "restart", "freellmapi"], timeout=60)
            time.sleep(6)
        except Exception:
            pass
        online = pool_ping()
    status = "OK" if online else "DOWN"
    groups = pool_remaining_pct(db)
    rows = []
    for group, (left, count) in groups.items():
        note = f"{group} {status}"
        if count is not None:
            note += f" ({count} models)"
        rows.append({"name": group, "left": str(left) if left is not None else None,
                     "reset": "", "note": note, "status": status})
    return rows


def drive_publish():
    """Upload or update the Drive file. Returns (file_id, webViewLink or None)."""
    state = {}
    if STATE.exists():
        state = json.loads(STATE.read_text())
    file_id = state.get("fileId")
    if file_id:
        r = run([GWS, "drive", "files", "update",
                 "--params", json.dumps({"fileId": file_id}),
                 "--upload", str(LOCAL_JSON)], timeout=600)
    else:
        r = run([GWS, "drive", "+upload", str(LOCAL_JSON),
                 "--name", "ai-usage.json"], timeout=600)
    if r.returncode != 0:
        raise RuntimeError(f"drive publish failed: {(r.stderr or r.stdout)[:300]}")
    m = re.search(r'"id":\s*"([^"]+)"', r.stdout or "")
    if m:
        file_id = m.group(1)
    link = None
    if file_id:
        STATE.write_text(json.dumps({"fileId": file_id}))
        g = run([GWS, "drive", "files", "get", "--params",
                 json.dumps({"fileId": file_id, "fields": "id,name,webViewLink"})],
                timeout=60)
        lm = re.search(r'"webViewLink":\s*"([^"]+)"', g.stdout or "")
        if lm:
            link = lm.group(1)
    return file_id, link


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--local-only", action="store_true",
                        help="Write local JSON without publishing or restarting FreeLLMAPI")
    parser.add_argument("--pool-db", type=Path, default=POOL_DB,
                        help="Read capacity and usage from this database")
    args = parser.parse_args()

    now = datetime.now(JST)
    data = {"updated": md_hm(now)}
    data.update(collect_claude())
    data.update(collect_codex())
    pools = collect_pool(args.pool_db.resolve(), recover=not args.local_only)
    for row in pools:
        prefix = row["name"].lower()
        data[f"{prefix}_left"] = int(row["left"]) if row["left"] is not None else None
        data[f"{prefix}_text"] = row["note"]
    # Widgy's Custom JSON looks for repeating (array) data; expose one row
    # per service alongside the flat keys. `left` is emitted as a STRING:
    # Widgy reads a JSON number 0 (int or float alike) as the boolean
    # "false", which breaks its "consistent numeric column" check; numeric
    # strings pass through as text and still parse as numbers.
    def snum(v):
        return str(int(v)) if v is not None else None
    data["services"] = [
        {"name": "Muse", "left": snum(data.get("claude_left")),
         "reset": data.get("claude_reset"),
         "note": (f"追加トークン残り{data['claude_extra_left']}%"
                  if data.get("claude_extra_left") is not None else "")},
        {"name": "Codex", "left": snum(data.get("codex_left")),
         "reset": data.get("codex_reset"), "note": ""},
        *pools,
    ]
    LOCAL_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=2))
    file_id, link = (None, None) if args.local_only else drive_publish()
    print(json.dumps({"ok": True, "data": data,
                      "drive_file_id": file_id, "drive_link": link},
                     ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
