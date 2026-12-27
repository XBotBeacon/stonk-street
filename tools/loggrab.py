"""Get a GuiDump out of Play without HTTP (2026-10-11). HttpService is off
in this place, so tools/dumpsink.py cannot be reached from a Play client.
Instead, PRINT the dump in 700-char chunks from the CLIENT execute_luau:

    local j = require(game.ReplicatedStorage.Shared.GuiDump)("BrokeStreetMenu")
    local n = math.ceil(#j / 700)
    for i = 1, n do print(("@@D home.json %d/%d %s|"):format(i, n, j:sub((i-1)*700+1, i*700))) end

then reassemble it from the newest Studio log (the latest run of that name):

    python tools/loggrab.py home.json docs/mockups/_dumps/home.json
"""
import os, re, sys, glob
name, out = sys.argv[1], sys.argv[2]
logs = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")), key=os.path.getmtime)[-1]
parts = {}
n = None
with open(logs, encoding="utf-8", errors="replace") as f:
    for line in f:
        m = re.search(r"@@D (\S+) (\d+)/(\d+) (.*)$", line.rstrip("\n"))
        if m and m.group(1) == name:
            if int(m.group(2)) == 1: parts = {}
            parts[int(m.group(2))] = m.group(4)[:-1]  # strip trailing '|' sentinel
            n = int(m.group(3))
assert n and len(parts) == n, (n, len(parts))
s = "".join(parts[i] for i in range(1, n + 1))
open(out, "w", encoding="utf-8").write(s)
print(len(s))
