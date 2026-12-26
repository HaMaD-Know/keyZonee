#!/usr/bin/env python3
"""Prints the identifier of a simulator on the newest installed iOS.

Usage: python3 Scripts/pick_simulator.py iPhone|iPad
"""
import json
import re
import subprocess
import sys

family = sys.argv[1]
listing = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))
best = None
for runtime, devices in listing["devices"].items():
    match = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not match:
        continue
    version = (int(match.group(1)), int(match.group(2)))
    for device in devices:
        name = device["name"]
        if name.startswith(family):
            # Prefer mainstream models: "iPhone 17 Pro", "iPad Pro 11-inch".
            rank = (version, "Pro" in name, "Max" not in name and "13-inch" not in name, name)
            if best is None or rank > best[0]:
                best = (rank, device["udid"], f"{name}, iOS {version[0]}.{version[1]}")
if best is None:
    sys.exit(f"no available {family} simulator")
print(best[2], file=sys.stderr)
print(best[1])
