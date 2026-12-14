#!/usr/bin/env python3
"""Pick an iOS Simulator destination (default: iPhone 17 Pro Max, newest runtime)."""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys


def main() -> None:
    device_name = os.environ.get("EP01_SIMULATOR_DEVICE", "iPhone 17 Pro Max").strip()
    data = json.loads(
        subprocess.check_output(
            ["xcrun", "simctl", "list", "devices", "available", "-j"], text=True
        )
    )
    candidates: list[tuple[tuple[int, int], str, str, str]] = []
    for runtime, devices in data.get("devices", {}).items():
        if "iOS" not in runtime:
            continue
        m = re.search(r"iOS-(\d+)-(\d+)", runtime)
        ver = (int(m.group(1)), int(m.group(2))) if m else (0, 0)
        for d in devices:
            if not d.get("isAvailable"):
                continue
            name = d.get("name", "")
            if name != device_name:
                continue
            candidates.append((ver, name, d["udid"], runtime))
    if not candidates:
        raise SystemExit(
            f"No available simulator matching EP01_SIMULATOR_DEVICE={device_name!r}"
        )
    candidates.sort(reverse=True)
    _, name, udid, runtime = candidates[0]
    print(f"platform=iOS Simulator,id={udid}")
    if len(sys.argv) > 1 and sys.argv[1] == "--meta":
        open("/tmp/ep01_sim_meta.txt", "w").write(f"{name} ({runtime})\n")
        open("/tmp/ep01_sim_udid.txt", "w").write(udid)


if __name__ == "__main__":
    main()