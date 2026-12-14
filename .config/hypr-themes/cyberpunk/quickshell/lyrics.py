#!/usr/bin/env python3
import json, re, subprocess, time, urllib.parse, urllib.request

cache = {}
last_out = None
lrc_re = re.compile(r"\[(\d+):(\d+(?:\.\d+)?)\](.*)")

def run(cmd):
    try:
        return subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True).strip()
    except Exception:
        return ""

def fetch_lrc(artist, title):
    key = (artist.lower(), title.lower())
    if key in cache:
        return cache[key]
    url = "https://lrclib.net/api/get?" + urllib.parse.urlencode({
        "artist_name": artist,
        "track_name": title,
    })
    lines = []
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "CyberpunkQuickshell/1.0"})
        with urllib.request.urlopen(req, timeout=4) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            synced = data.get("syncedLyrics") or ""
            for raw in synced.splitlines():
                m = lrc_re.match(raw.strip())
                if m:
                    ts = int(m.group(1)) * 60 + float(m.group(2))
                    text = m.group(3).strip()
                    if text:
                        lines.append((ts, text))
            lines.sort(key=lambda x: x[0])
    except Exception:
        lines = []
    cache[key] = lines
    return lines

while True:
    meta = run([
        "playerctl", "--player=spotify,%any", "metadata",
        "--format", "{{status}}|||{{artist}}|||{{title}}|||{{position}}"
    ])
    out = ""
    if meta:
        parts = meta.split("|||")
        if len(parts) == 4 and parts[0] == "Playing":
            artist, title = parts[1].strip(), parts[2].strip()
            try:
                pos = int(parts[3]) / 1_000_000.0
            except ValueError:
                pos = 0.0
            if artist and title:
                lrc = fetch_lrc(artist, title)
                for ts, txt in lrc:
                    if ts <= pos + 0.35:
                        out = txt
                    else:
                        break
    if out != last_out:
        print(out, flush=True)
        last_out = out
    time.sleep(0.4)
