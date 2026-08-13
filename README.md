# Algotiqa Standalone Installer

This document describes the installer from a technical point of view. 

If you want to install Algotiqa in your local system, please follow the instructions located here: 
https://github.com/algotiqa/docs/blob/main/deployment/local-installation/main.adoc


## Description

A local, standalone deployment of the **Algotiqa** platform using Docker Compose
(or Podman). The whole stack is pulled from prebuilt images
(`ghcr.io/algotiqa/*`, tags pinned in `compose.yaml`) and run on a
private compose network — no application source code lives in this repository,
and there is nothing to build, test, or lint here.

## Repository layout

Every service gets its own directory acting as a set of bind mounts:

- `<svc>/config` — service YAML configuration plus TLS material
  (`server.crt`, `server.key`, `ca.crt`).
- `<svc>/journal` — RabbitMQ message spool (with a `journal.bin` file).
- `<svc>/log` — service logs.
- `<svc>/database` — live MySQL data dir (inventory, collector, portfolio,
  event, keycloak) or TimescaleDB data dir (`datastore`).
- `<svc>/staging`, `<svc>/storage`, `<svc>/default` — data-collector ingest
  staging area, storage-manager served files, and storage-manager defaults.

Root files:

| File | Purpose |
| --- | --- |
| `compose.yaml` | The whole stack: 21 services, images pinned, only port `8443` published. |
| `.env` | `NAME` (container-name prefix) and the two secret override values. |
| `keycloak/import/algotiqa-realm.json` | Keycloak realm export, imported by Keycloak on first boot. |
| `browser.p12` | PKCS#12 bundle (with the CA cert) used to trust the HTTPS endpoints in a browser. |

## Architecture

Everything runs on the default compose network. The only port published to the
host is `8443:8443` (the gateway); every other port exists only on the compose
network, and services reach each other by **service name**
(`keycloak:8443`, `rabbitmq:5672`, `inventory-db:3306`, ...). DB ports are not
exposed to the host.

```
Browser ──https://algotiqa:8443──▶ gateway (algotiqa:8443)
  ├── /auth/...            ──▶ keycloak:8443
  ├── /api/inventory       ──▶ inventory-server:8447
  ├── /api/portfolio       ──▶ portfolio-trader:8445
  ├── /api/system          ──▶ system-adapter:8449
  ├── /api/collector       ──▶ data-collector:8446
  ├── /api/storage         ──▶ storage-manager:8452
  ├── /api/event           ──▶ event-store:8453
  └── /                    ──▶ gui (frontend, nginx)
```

### Services

| Service | Image:tag | Container | Role / backend                                                |
| --- | --- | --- |---------------------------------------------------------------|
| `algotiqa` | `ghcr.io/algotiqa/gateway` | `${NAME}-gateway` | Edge gateway, terminates HTTPS, routes `/auth` and `/api/*`, serves the frontend at `/`. |
| `gui` | `ghcr.io/algotiqa/gui` | `${NAME}-gui` | nginx frontend (not published; reached via gateway `/`).      |
| `inventory-server` | `ghcr.io/algotiqa/inventory-server` | `${NAME}-inventory-server` | Inventories; MySQL `inventory` (5.7), seeded by a migration container. |
| `data-collector` | `ghcr.io/algotiqa/data-collector` | `${NAME}-data-collector` | Market data collection; MySQL `collector` + TimescaleDB `datastore`, both seeded by migrations. |
| `portfolio-trader` | `ghcr.io/algotiqa/portfolio-trader` | `${NAME}-portfolio-trader` | Portfolios/trading; MySQL `portfolio` (5.7).                  |
| `system-adapter` | `ghcr.io/algotiqa/system-adapter` | `${NAME}-system-adapter` | Connects to external trading services (like Tradestation).    |
| `storage-manager` | `ghcr.io/algotiqa/storage-manager` | `${NAME}-storage-manager` | Serves stored files from `./storage-manager/{storage,default}`. |
| `event-store` | `ghcr.io/algotiqa/event-store` | `${NAME}-event-store` | Event storage; MySQL `event` (5.7).                           |
| `keycloak` | `quay.io/keycloak/keycloak` | `${NAME}-keycloak` | Identity provider; MySQL `keycloak-db` (9.7.2); imports the realm on first boot. |
| `rabbitmq` | `docker.io/rabbitmq` | `${NAME}-rabbitmq` | Message bus.             |
| `*-db` / `*-db-migration` | `docker.io/mysql:*` / `ghcr.io/algotiqa/database:0.9.1` | `${NAME}-*` | Stateful databases and one-shot schema migrations, driven by `depends_on` conditions. |

## Prerequisites

- **Docker** with Compose, or **Podman** with `podman compose` (the stack is
  container-runtime agnostic).
- **`/etc/hosts`**: `algotiqa` must resolve to `127.0.0.1` — Keycloak's
  `--hostname-url=https://algotiqa:8443/auth` and the browser login flow
  depend on it.
- **Browser trust**: import `browser.p12` (CA `CN=algotiqa.org`) to avoid
  certificate warnings on the HTTPS endpoints.

Notes:

- Every service's OIDC `authentication.authority` is
  `https://algotiqa:8443/auth/realms/algotiqa` — `algotiqa` is the gateway's
  compose service name, which resolves to the gateway; the gateway routes
  `/auth` to Keycloak.

## Keycloak

- Runs `start` with `--import-realm`; `algotiqa-realm.json` is imported on
  first boot (mount `./keycloak/import` → `/opt/keycloak/data/import`) and
  persisted in the `keycloak-db` MySQL database.
- Realm: `algotiqa`. Clients:
  - `algotiqa-backend` — confidential, service-account enabled (secret lives in
    `.env`); used by backend services.
  - `algotiqa-frontend` — public browser client.
  - Self-registration is enabled (`registrationAllowed: true`), so new users
    can register from the login page.
- Wiping `keycloak/database` loses the live realm, and the masked realm file
  cannot rebuild it. Back up `keycloak/database` before any destructive
  cleanup.

## Persistent state

Bind mounts hold live data; do not wipe them while the stack is running:

- `<svc>/database` — DB data dirs (owned by the container uid; removal needs
  `sudo`).
- `<svc>/journal` — RabbitMQ message spool (`journal.bin`).
- `data-collector/datastore` — TimescaleDB data.
- `storage-manager/{storage,default}` — served files and defaults.
