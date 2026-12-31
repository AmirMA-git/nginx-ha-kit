#!/usr/bin/env python3
"""High-availability TCP/HTTP node watchdog & Prometheus textfile metrics exporter."""

from __future__ import annotations

import argparse
import socket
import sys
import time
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import List


@dataclass
class ProbeResult:
    name: str
    target: str
    healthy: bool
    latency_ms: float
    detail: str


def probe_target(name: str, target: str, timeout: float = 3.0) -> ProbeResult:
    start = time.perf_counter()
    try:
        if target.startswith(("http://", "https://")):
            req = urllib.request.Request(target, method="GET")
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                elapsed = (time.perf_counter() - start) * 1000.0
                ok = 200 <= resp.status < 400
                return ProbeResult(name, target, ok, round(elapsed, 2), f"HTTP {resp.status}")
        host, port_str = target.rsplit(":", 1)
        with socket.create_connection((host, int(port_str)), timeout=timeout):
            elapsed = (time.perf_counter() - start) * 1000.0
            return ProbeResult(name, target, True, round(elapsed, 2), "TCP_OK")
    except Exception as exc:  # noqa: BLE001
        elapsed = (time.perf_counter() - start) * 1000.0
        return ProbeResult(name, target, False, round(elapsed, 2), str(exc))


def render_prometheus(results: List[ProbeResult]) -> str:
    lines = [
        "# HELP edge_ha_target_up 1 if target probe succeeded, 0 otherwise.",
        "# TYPE edge_ha_target_up gauge",
    ]
    for r in results:
        lines.append(f'edge_ha_target_up{{service="{r.name}",target="{r.target}"}} {1 if r.healthy else 0}')
    lines.extend([
        "# HELP edge_ha_target_latency_ms Probe round-trip latency in milliseconds.",
        "# TYPE edge_ha_target_latency_ms gauge",
    ])
    for r in results:
        lines.append(f'edge_ha_target_latency_ms{{service="{r.name}",target="{r.target}"}} {r.latency_ms}')
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="Probe HA service endpoints and export Prometheus metrics.")
    parser.add_argument("--target", action="append", required=True, help="Service in name=url_or_host:port format")
    parser.add_argument("--timeout", type=float, default=3.0)
    parser.add_argument("--prom-out", type=Path, help="Optional Prometheus .prom output file")
    args = parser.parse_args()

    results: List[ProbeResult] = []
    for entry in args.target:
        if "=" not in entry:
            print(f"[ERROR] Invalid --target format (expected name=endpoint): {entry}", file=sys.stderr)
            return 1
        name, endpoint = entry.split("=", 1)
        results.append(probe_target(name, endpoint, timeout=args.timeout))

    failed = 0
    for r in results:
        tag = "UP  " if r.healthy else "DOWN"
        if not r.healthy:
            failed += 1
        print(f"[{tag}] {r.name:<18} {r.target:<32} {r.latency_ms:>7.2f} ms  ({r.detail})")

    if args.prom_out:
        args.prom_out.parent.mkdir(parents=True, exist_ok=True)
        args.prom_out.write_text(render_prometheus(results), encoding="utf-8")

    return 2 if failed > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
