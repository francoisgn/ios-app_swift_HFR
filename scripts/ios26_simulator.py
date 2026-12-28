#!/usr/bin/env python3
"""Prints the UDID of the simulator nightly-ios26.yml runs the app tests on (#1172): `xcrun simctl list devices available --json` on stdin.

Plain iOS 26.5 first, what the tests of #1166 were measured on, then the newest other plain iOS 26 runtime (26.10 is after 26.9);
never another system, nor a device-specific runtime. The device is named, as the hosted tests lay out windows of its size
(402 x 874 pt, as the iPhone 18 Pro of nightly-ios27.yml). Any other pick is a warning on the run.
"""
import json
import re
import sys

DEVICE, MINOR = "iPhone 17 Pro", 5


def main():
    found = []
    for runtime, devices in json.load(sys.stdin)["devices"].items():
        if plain := re.fullmatch(r"iOS-26-(\d+)", runtime.rsplit(".", 1)[-1]):
            minor = int(plain[1])
            found += [(minor == MINOR, minor, d["name"] == DEVICE, d) for d in devices if d["name"].startswith("iPhone")]
    if not found:
        sys.exit("no iPhone simulator on an iOS 26 runtime")
    exact, minor, named, device = max(found, key=lambda f: f[:3])
    print(f"{device['name']}, iOS 26.{minor}", file=sys.stderr)
    if not (exact and named):
        print(f"::warning title=Simulator::no {DEVICE} on iOS 26.{MINOR}: the tests run on {device['name']}, iOS 26.{minor} (#1172)",
              file=sys.stderr)
    print(device["udid"])


if __name__ == "__main__":
    main()
