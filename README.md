# nginx-ha-kit

<p align="left">
  <a href="https://github.com/AmirMA-git/nginx-ha-kit/actions"><img src="https://img.shields.io/github/actions/workflow/status/AmirMA-git/nginx-ha-kit/ci.yml?style=flat-square&label=CI" alt="CI Status" /></a>
  <img src="https://img.shields.io/badge/Bash-4%2B-161314?style=flat-square&logo=gnubash&logoColor=E0A3AB" alt="Bash" />
  <img src="https://img.shields.io/badge/Python-3.8%2B-161314?style=flat-square&logo=python&logoColor=E0A3AB" alt="Python" />
  <img src="https://img.shields.io/badge/Observability-Prometheus-2FA37C?style=flat-square" alt="Prometheus" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-B66D77?style=flat-square" alt="MIT License" /></a>
</p>

**Production-ready Linux High-Availability and DevOps toolkit providing atomic Nginx blue/green upstream cutovers, AES-256 encrypted disaster-recovery vaults with automated restore verification, and a zero-dependency Prometheus endpoint probe.**

---

## Overview & Motivation

Running 24/7 digital media, e-commerce, and enterprise web infrastructure requires predictable deployments, verified backups, and lightweight observability—without introducing fragile cluster orchestration overhead on lean Linux server fleets.

`nginx-ha-kit` delivers three focused, battle-tested operational utilities designed to compose cleanly with `systemd`, `cron`, and Prometheus `node_exporter`.

<p align="center">
  <img src="docs/ha-topology.svg" alt="Nginx HA Kit Architecture" width="100%" />
</p>

## CLI Cutover & Probe Preview

<p align="center">
  <img src="docs/cli-preview.svg" alt="Nginx HA Kit CLI Output" width="100%" />
</p>

---

## Toolkit Components

### 1. Atomic Blue/Green Cutover (`scripts/ha-switch.sh`)
- Probes the candidate upstream health endpoint (`--probe-url`) before touching live routing.
- Updates the active Nginx upstream symlink atomically (`ln -sfn` + `mv -Tf`) to eliminate race windows.
- Validates syntax via `nginx -t` and automatically rolls back to the previous upstream target if validation fails.

```bash
./scripts/ha-switch.sh \
  --target green \
  --probe-url http://127.0.0.1:8082/healthz \
  --dry-run
```

### 2. Encrypted Disaster-Recovery Vault (`scripts/dr-vault.sh`)
- Streams compressed application or database directories through `openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt`.
- Emits a matching `.sha256` manifest alongside every archive.
- Provides a non-destructive `verify` subcommand that checks both the SHA-256 digest and full AES-256 decryption + `tar` stream integrity.

```bash
export DR_PASSPHRASE="replace-with-vault-secret"

# Create encrypted snapshot
./scripts/dr-vault.sh backup --src /var/www/platform --out /var/backups/dr

# Verify checksum and decryption integrity without unpacking to disk
./scripts/dr-vault.sh verify --archive /var/backups/dr/dr-snapshot-*.tar.gz.enc
```

### 3. Multi-Endpoint Watchdog & Prometheus Exporter (`monitor/node_probe.py`)
- Probes HTTP/HTTPS endpoints and raw TCP sockets (`host:port`) with millisecond round-trip latency measurements.
- Writes Prometheus `node_exporter` textfile metrics (`edge_ha_target_up`, `edge_ha_target_latency_ms`) and returns exit code `2` if any target fails.

```bash
python3 monitor/node_probe.py \
  --target primary_web=https://am-alimadadi.com \
  --target ssh_bastion=127.0.0.1:22 \
  --prom-out /var/lib/node_exporter/edge_ha.prom
```

---

## Testing & Repository Structure

```bash
bash -n scripts/ha-switch.sh scripts/dr-vault.sh
python3 -m unittest discover -s tests -v
```

```text
nginx-ha-kit/
├── scripts/ha-switch.sh        # Atomic Nginx blue/green cutover with auto rollback
├── scripts/dr-vault.sh         # AES-256 PBKDF2 backup & restore stream verifier
├── monitor/node_probe.py       # HTTP/TCP probe & Prometheus textfile exporter
├── tests/test_node_probe.py    # Loopback HTTP probe & Prometheus metric tests
├── docs/ha-topology.svg        # Architecture diagram
└── .github/workflows/ci.yml    # Automated Bash, encryption round-trip & Python CI
```

---

## License

Released under the [MIT License](LICENSE). Maintained by [Amir M. Alimadadi](https://am-alimadadi.com).
