# nginx-ha-kit

<p align="left">
  <a href="https://github.com/AmirMA-git/nginx-ha-kit/actions"><img src="https://img.shields.io/github/actions/workflow/status/AmirMA-git/nginx-ha-kit/ci.yml?style=flat-square&label=CI" alt="CI Status" /></a>
  <img src="https://img.shields.io/badge/Bash-4%2B-161314?style=flat-square&logo=gnubash&logoColor=E0A3AB" alt="Bash" />
  <img src="https://img.shields.io/badge/Python-3.8%2B-161314?style=flat-square&logo=python&logoColor=E0A3AB" alt="Python" />
  <img src="https://img.shields.io/badge/Observability-Prometheus-2FA37C?style=flat-square" alt="Prometheus" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-B66D77?style=flat-square" alt="MIT License" /></a>
</p>

Small, self-contained Linux high-availability utilities for lean server fleets: atomic Nginx blue/green upstream cutovers, AES-256 encrypted backups with restore checks, and a Prometheus endpoint probe.

---

## Background

Not every 24/7 media or e-commerce deployment needs Kubernetes. On small Linux VPS and bare-metal fleets, predictable cutovers, verified encrypted backups, and lightweight health metrics solve most operational risk cleanly alongside `systemd`, `cron`, and Prometheus `node_exporter`.

<p align="center">
  <img src="docs/ha-topology.svg" alt="Nginx HA Kit Architecture" width="100%" />
</p>

## CLI Cutover & Probe Preview

<p align="center">
  <img src="docs/cli-preview.svg" alt="Nginx HA Kit CLI Output" width="100%" />
</p>

---

## Tools Included

### Atomic Blue/Green Cutover (`scripts/ha-switch.sh`)
Checks the candidate `--probe-url` before touching live traffic, swaps the active upstream symlink atomically (`ln -sfn` + `mv -Tf`), validates syntax with `nginx -t`, reloads gracefully, and restores the previous symlink if validation fails.

```bash
./scripts/ha-switch.sh \
  --target green \
  --upstream-dir ./configs \
  --dry-run
```

### Encrypted Disaster-Recovery Vault (`scripts/dr-vault.sh`)
Archives a target directory through `openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt`, writes a `.sha256` manifest next to the archive, and verifies both checksum and decryption stream integrity without unpacking to disk.

```bash
export DR_PASSPHRASE="replace-with-vault-secret"

./scripts/dr-vault.sh backup --src /var/www/platform --out /var/backups/dr
./scripts/dr-vault.sh verify --archive /var/backups/dr/dr-snapshot-*.tar.gz.enc
```

### Endpoint Probe & Prometheus Exporter (`monitor/node_probe.py`)
Probes HTTP/HTTPS URLs and raw TCP sockets (`host:port`), records round-trip latency in milliseconds, writes `node_exporter` textfile gauges (`edge_ha_target_up`, `edge_ha_target_latency_ms`), and exits with code `2` if any target is down.

```bash
python3 monitor/node_probe.py \
  --target primary_web=https://am-alimadadi.com \
  --target ssh_bastion=127.0.0.1:22 \
  --prom-out /var/lib/node_exporter/edge_ha.prom
```

---

## Testing & Layout

```bash
bash -n scripts/ha-switch.sh scripts/dr-vault.sh
python3 -m unittest discover -s tests -v
```

```text
nginx-ha-kit/
├── scripts/ha-switch.sh        # Atomic Nginx blue/green cutover with rollback
├── scripts/dr-vault.sh         # AES-256 PBKDF2 backup & restore verifier
├── monitor/node_probe.py       # HTTP/TCP probe & Prometheus textfile exporter
├── configs/                    # Sample blue.conf & green.conf upstreams
├── tests/test_node_probe.py    # Loopback HTTP probe & metric tests
├── docs/                       # Topology SVG and CLI preview
└── .github/workflows/ci.yml    # Bash, encryption round-trip & Python CI
```

---

## License

MIT License. See [LICENSE](LICENSE). Maintained by [Amir M. Alimadadi](https://am-alimadadi.com).
