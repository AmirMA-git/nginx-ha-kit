# edge-ha-controlplane

**Production-grade Linux High-Availability & DevOps control toolkit: atomic Nginx blue-green cutover, AES-256 encrypted disaster-recovery vaults with automated restore verification, and a zero-dependency Prometheus node probe.**

---

<p align="center">
  <img src="docs/ha-topology.svg" alt="Edge HA Control Plane Architecture" width="100%" />
</p>

## Components

1. **`scripts/ha-switch.sh` — Atomic Blue/Green Cutover**: Validates candidate upstream `/healthz` endpoints before performing an atomic symlink replacement (`mv -Tf`), executes `nginx -t`, reloads gracefully, and automatically rolls back if validation fails.
2. **`scripts/dr-vault.sh` — Encrypted Disaster Recovery Vault**: Archives application/database directories into AES-256-CBC (`PBKDF2`, 100,000 iterations) encrypted streams with `sha256sum` manifests and non-destructive stream decryption verification (`verify`).
3. **`monitor/node_probe.py` — Multi-Endpoint Watchdog & Prometheus Exporter**: Probes HTTP/HTTPS and raw TCP ports with millisecond precision and emits `node_exporter` textfile `.prom` gauges.

## Quick Start

```bash
# 1. Dry-run blue/green cutover against candidate upstream
./scripts/ha-switch.sh --target green --probe-url http://127.0.0.1:8082/healthz --dry-run

# 2. Create and verify an encrypted DR snapshot
export DR_PASSPHRASE="replace-with-vault-secret"
./scripts/dr-vault.sh backup --src /var/www/platform --out /var/backups/dr
./scripts/dr-vault.sh verify --archive /var/backups/dr/dr-snapshot-*.tar.gz.enc

# 3. Probe critical services & emit Prometheus textfile metrics
python3 monitor/node_probe.py \
  --target primary_web=https://am-alimadadi.com \
  --target ssh_bastion=127.0.0.1:22 \
  --prom-out /var/lib/node_exporter/edge_ha.prom
```

## License

[MIT License](LICENSE) · Authored by [Amir M. Alimadadi](https://am-alimadadi.com).
