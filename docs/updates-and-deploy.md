# Updates, deploy, secrets and reverse proxy

How updates, deploys and secrets work for the compose stacks and how Traefik makes the services reachable.

Decisions: [ADR 0009](adr/0009-dockhand-for-deploys.md) (Dockhand), [ADR 0010](adr/0010-renovate-with-automerge.md) (Renovate with automerge), [ADR 0011](adr/0011-application-dictates-database-version.md) (database versions), [ADR 0003](adr/0003-infisical-for-secrets.md) (Infisical), [ADR 0004](adr/0004-traefik-instead-of-npm.md) (Traefik), [ADR 0015](adr/0015-hybrid-k3s-for-internal-services.md) (Compose and k3s side by side), [ADR 0019](adr/0019-traefik-int-in-front-of-the-cluster.md) (traefik-int in front of the cluster).

## Overview

Which stack runs where: [stacks/README.md](../stacks/README.md). Conventions for the compose files: [stacks/README.md](../stacks/README.md#conventions).

```mermaid
flowchart TB
    release["New release"] --> renovate["Renovate<br/>waits 3 days, one branch per stack"]
    renovate --> ci{"CI green?"}
    ci -- "no" --> pr["PR by hand<br/>review, backup first"]
    ci -- "yes" --> rule{"Automatic<br/>allowed?"}
    rule -- "no: majors,<br/>exceptions" --> pr
    rule -- "yes: minor, patch, digest" --> automerge["Automerge"]
    automerge --> main["main"]
    pr --> main
    main -- "Git sync, hourly 04:00 to 23:00" --> dockhand["Dockhand deploys the stack"]
    backup[("PBS backup of the VMs<br/>daily 03:00")] -. "before" .-> dockhand
    infisical["Infisical"] -. "secrets" .-> dockhand
    dockhand --> kuma{"Uptime Kuma:<br/>service reachable?"}
    kuma -- "yes" --> done["done"]
    kuma -. "no, planned" .-> ntfy["Alert via ntfy"]
    ntfy --> back["git revert<br/>after a migration: restore from PBS"]

    style automerge stroke:#2f9e44,stroke-width:2px
    style pr stroke:#e8590c,stroke-width:2px
    style kuma stroke-dasharray:5 5
    style ntfy stroke-dasharray:5 5
```

Green: runs without intervention. Orange: by hand. Dashed: not set up yet (monitors for the public services, alerts via ntfy). The rules are in [`renovate.json5`](../renovate.json5).

## Renovate

Renovate updates images, GitHub Actions, Ansible collections and OpenTofu providers, grouped per stack.

- Mend Renovate GitHub App, configuration in [`renovate.json5`](../renovate.json5). Renovate finds the compose files itself.
- One PR per stack for minor, patch and digests (app and database together), majors separately per image and stack. Exception: `dozzle` and `beszel`, each together with its agent stack.
- The database images are pinned to digests. Tags like `postgres:16-alpine` only name the major version, only via the digest does Renovate detect new patch releases.
- GitHub Actions are pinned to commit SHAs, Renovate maintains the pins.

### What gets automerged

Most updates merge without review. Exceptions are central or 0.x services, databases, majors and anything Dockhand does not roll out:

| What | Automatic | Reason |
|---|---|---|
| Services on the VMs and the NAS, GitHub Actions | minor, patch, digest | VMs: daily backup. NAS: deliberately too, although it is not in the daily backup |
| `traefik`, `traefik-int`, `authentik` | patch, digest | all services or logins depend on them |
| 0.x versions, e.g. `infisical`, `adguardhome` (not `beszel` and `docmost`) | patch, digest | any minor can break things there |
| Helm charts in [`k8s/apps/`](../k8s/apps), images in their values or `kustomization.yaml` | minor, patch | ArgoCD syncs after the merge, the cluster may be down for a day ([ADR 0015](adr/0015-hybrid-k3s-for-internal-services.md)) |
| Ansible collections, OpenTofu providers ([ADR 0016](adr/0016-automerge-for-ansible-and-opentofu.md)) | minor, patch | a merge rolls out nothing, the check happens on the next run. Read the plan before `tofu apply` |
| Databases | patch, digest | Renovate does not offer minors and majors, see [databases](#databases) |
| Majors, CrowdSec plugin, `hawser`, k3s | no | majors often need a migration, a broken plugin takes down everything public, `hawser` and k3s are not rolled out via Dockhand |

- Merges happen as soon as CI and the waiting time allow. Deploys still wait for the Dockhand sync, which pauses during the VM backup at 03:00. Renovate opens a PR and GitHub merges it once the required checks are green (`platformAutomerge`), without waiting for the next Renovate run. Needs "Allow auto-merge" in the repo settings.
- No limits on branches and PRs: only waiting time, CI and the exceptions control what arrives.
- New versions wait three days (`minimumReleaseAge`), ten for `adguardhome`: they run on `adguardhome-nas` first, so a bug never hits both DNS servers. If the registry provides no date, there is no waiting time.
- `dockhand` does not deploy itself: restart it on the NAS by hand after the merge.
- A `git revert` does not undo a database migration, only the backup helps then.
- To switch off: add `{matchPackageNames: ["*"], automerge: false}` as the last rule in `renovate.json5`.
- Review the open major PRs once a month, otherwise they pile up.

### Databases

For databases, Renovate only offers patches and digests. Moving to a new version happens by hand when the application requires it (release notes, official compose file) or support ends. Postgres needs a dump and restore for a major, it does not start with the old data directory.

- Immich's Postgres image is blocked for Renovate, Immich specifies the version in its release notes.
- MongoDB stays below 5.0 (no AVX on the DS218+).

<!-- BEGIN GENERATED by scripts/gen-docs.sh: databases -->
| Database | Stacks |
|---|---|
| MongoDB 4.4 | `unifi` |
| Postgres 14 (Immich's image) | `immich` |
| Postgres 15 | `wikijs` |
| Postgres 16 | `authentik`, `docmost`, `infisical`, `n8n` |
| Postgres 17 | `forgejo` |
| Postgres 17 (PostGIS) | `dawarich` |
| Postgres 18 | `paperless` |
| Postgres 19 (Immich's image) | `immich-dev` |
| Redis 7.2 | `docmost`, `infisical` |
| Redis 7.4 | `dawarich` |
| Valkey 9 | `immich`, `immich-dev`, `paperless` |
<!-- END GENERATED: databases -->

End of support: [`check-eol.sh`](../scripts/check-eol.sh) compares the versions with [endoflife.date](https://endoflife.date) monthly ([workflow](../.github/workflows/eol.yaml)). If support has ended or ends within 90 days, it keeps the issue "Database end of support" up to date, and closes it once everything is upgraded.

## Deploy with Dockhand

Dockhand runs on the NAS (image `-baseline`, the DS218+ has no AVX2) and manages all hosts. Reachable at `dockhand.${DOMAIN}` via Traefik's file provider.

- **Git stacks with Git sync:** Dockhand checks the repo hourly from 04:00 to 23:00 and deploys when the stack has changed. It pauses at night because of the VM backup (03:00). If it is urgent, sync the stack in Dockhand by hand.
- **Schedule:** set per stack in Dockhand, there is no global setting (default: daily 03:00). [`scripts/dockhand-sync-schedule.sh`](../scripts/dockhand-sync-schedule.sh) sets it for all stacks, each gets its own minute. For a new stack, enable sync and run the script again. The environment must have the time zone `Europe/Berlin`, otherwise UTC applies.
- **Stopped stacks:** turn sync off. Otherwise a change in the repo can start them again.
- Per stack: repository, branch `main`, path `stacks/<stack>/compose.yaml`. If `name:` changes, Compose creates new, empty volumes.
- All variables of a stack come from Infisical, including the non-secret ones (`DATA_ROOT`, `MEDIA_ROOT`, `DOMAIN`, …).
- **Docker hosts via Hawser:** the agent ([stack `hawser`](../stacks/hawser/compose.yaml)) runs on every Docker host with access to the Docker socket. In edge mode it connects to Dockhand on the NAS by itself, no port is open on the host and the socket is never on the network. It goes directly to `${NAS_IP}:10000` instead of through Traefik, because Dockhand also deploys Traefik. Ansible sets up Hawser (role `hawser`, see [ansible/README.md](../ansible/README.md#hawser)), not Dockhand. Apply new Hawser versions from the repo by hand.
- Dockhand's configuration lives only in its database, so `${DATA_ROOT}/dockhand` must be in the backup.
- Dockhand does not write secrets to disk ([issue #793](https://github.com/Finsys/dockhand/issues/793)). Never recreate a stack by hand with `docker compose up`, otherwise the variables are missing.

## Secrets with Infisical

**Infisical** runs on the NAS, for all hosts. If the NAS fails, the containers keep running, only new deploys fail. The stack is in [`stacks/infisical/`](../stacks/infisical/compose.yaml), the data under `${DATA_ROOT}/infisical/`.

- Structure: project `homelab`, environment `prod`, one folder per stack (`/n8n`, `/docmost`, …). The secret names match the variables in the stack's `.env.example`.
- In Dockhand under *Settings → Secrets*, create an Infisical provider, access via a machine identity (Universal Auth, read-only).
- In the stack editor, select the provider and set the stack's folder as *Secret path*. Dockhand then resolves `${DB_PASSWORD}` etc. at deploy time.
- Because Dockhand fills in the secrets itself, no `.env` is created in the checkout.

**Exception `infisical`:** the stack cannot fetch its own secrets from Infisical, they come from Bitwarden.

Bootstrap secrets that must also be in the password manager:

- `ENCRYPTION_KEY` and `AUTH_SECRET` of Infisical. Without `ENCRYPTION_KEY` a DB backup is worthless.
- Client ID and secret of the machine identity for Dockhand
- `HAWSER_TOKEN`, the edge token for the Docker hosts
- The key Dockhand encrypts its DB with, if it is not in the data directory. Otherwise the stack variables in the backup are unreadable.

Backup: Hyper Backup copies `${DATA_ROOT}/infisical` and `${DATA_ROOT}/dockhand` externally (USB or C2), not only on the NAS itself. Infisical and Dockhand are only reachable in the LAN, not from the internet.

## Reverse proxy with Traefik

The route is a label directly on the service, so routing is part of the GitOps workflow too.

**Two instances:** [`traefik`](../stacks/traefik/compose.yaml) on `docker-ext` (public services, entrypoint `public`, CrowdSec) and [`traefik-int`](../stacks/traefik-int/compose.yaml) on `docker-int` (internal services and the NAS routes, `websecure` only). Each only forwards the containers of its own VM, both fetch the wildcard certificate themselves. Hosts without a router of their own go from `traefik-int` to a Traefik in the cluster on `k8s-int`, HTTP only ([ADR 0019](adr/0019-traefik-int-in-front-of-the-cluster.md)).

### Path of a request

Which Traefik and entrypoint answer depends on where the request comes from:

```mermaid
flowchart LR
    internet(("Internet"))
    lanc["Client in the LAN"]
    ts["Remote client<br/>Tailscale"]
    fw["FortiGate<br/>port forward"]
    dns{"AdGuard"}

    subgraph extt["docker-ext: traefik"]
        public["public :8443<br/>CrowdSec, headers"]
        wsext["websecure :443<br/>private networks only"]
    end
    subgraph intt["docker-int: traefik-int"]
        wsint["websecure :443<br/>private networks only"]
    end

    svcext["Services on docker-ext"]
    svcint["Internal services<br/>and routes to the NAS"]
    k8st["Traefik on k8s-int<br/>HTTP, catch-all"]
    authentik["Authentik<br/>on docker-ext"]
    crowdsec["CrowdSec<br/>reads the access logs"]

    internet --> fw --> public
    public -- "only routers from<br/>public-routers.txt" --> svcext
    lanc --> dns
    ts -- "subnet router<br/>on docker-int" --> dns
    dns -- "entry per<br/>public service" --> wsext
    dns -- "wildcard:<br/>everything else" --> wsint
    wsext --> svcext
    wsint --> svcint
    wsint -- "no own router" --> k8st
    public -. "ForwardAuth for services<br/>without own login" .-> authentik
    wsint -. "ForwardAuth and callback" .-> wsext
    wsext -.-> authentik
    crowdsec -. "ban list" .-> public

    style public stroke:#e8590c,stroke-width:2px
    style wsext stroke:#2f9e44,stroke-width:2px
    style wsint stroke:#2f9e44,stroke-width:2px
    linkStyle 0,1,2 stroke:#e8590c,stroke-width:2px
    linkStyle 3,4,5,6,7,8,9 stroke:#2f9e44,stroke-width:2px
```

- **From the internet** (orange) only the entrypoint `public` is reached. There CrowdSec checks the source, and only routers from [`scripts/public-routers.txt`](../scripts/public-routers.txt) are reachable. All other names return 404, including internal services whose name points to the own address in public DNS.
- **From the LAN and via Tailscale** (green) AdGuard decides: public services are listed individually pointing to `docker-ext`, the wildcard points to `docker-int`. Both instances only allow private networks on `websecure`. Tailscale clients show up there with the subnet router's address. CrowdSec does not apply here.
- **Login:** see [Login via Authentik](#login-via-authentik).
- **Mistakes in the repo:** a router on `docker-int` naming the entrypoint `public` stays internal, because it does not exist there. A router on `docker-ext` without `public` is not reachable from the internet, because the FortiGate only forwards to the entrypoint `public`. CI catches the rest.

- **DNS (AdGuard):** rewrite `*.${DOMAIN}` → `docker-int`, plus one entry per public service → `docker-ext` (`auth`, `dash`, `gps`, `stream`, `immi`, `spotify`, `next`, `traefik` …). An exact entry takes precedence over the wildcard in AdGuard. If `docker-int` fails, [`adguardhome-nas`](../stacks/adguardhome-nas/compose.yaml) on the NAS takes over (secondary DNS server in DHCP, configuration via `adguardhome-sync`).
- Routers with entrypoint `public` in a stack on `docker-int` are only reachable internally there, Traefik logs the missing entrypoint.
- **Wildcard certificate** `*.${DOMAIN}` via DNS challenge (lego, `IPV64_API_KEY`). No individual subdomains appear in the Certificate Transparency logs. Set on the entrypoints, the services need no labels for it.
- **Internal is the default:**

  | Entrypoint | Port | Purpose |
  |---|---|---|
  | `web` | 80 | Redirect to HTTPS |
  | `websecure` | 443 | LAN and VPN, default for every router (`asDefault`), IP allowlist for private networks |
  | `public` | 8443 | Internet, target of the port forward on the firewall |

  A service is only public if its router sets `entrypoints: websecure,public`. This is only allowed for routers from [`scripts/public-routers.txt`](../scripts/public-routers.txt), CI checks it.
- **New middlewares:** test on a single router first, not directly on the entrypoint `public`. A bug there takes down all public services.
- **Socket proxy:** Traefik reads the Docker API read-only via `linuxserver/socket-proxy`, in an internal network without internet access.
- **NAS services** (`dockhand`, `infisical`, `unifi`, `uptime`, …) and the dashboard (`traefik`) via the file provider. The configuration is inline in the compose file (`configs:` with `content:`), so `${DOMAIN}` and `${NAS_IP}` are filled in and no file has to sit next to the compose file.
- **Networks:** only a stack's web service is additionally on the external network `proxy`, databases stay on the stack's `default` network. CI checks that every service with `traefik.enable` is on the network `proxy`. On a new host, run `docker network create proxy` once.

Example:

```yaml
services:
  jellyfin:
    networks: [default, proxy]
    labels:
      traefik.enable: "true"
      traefik.http.routers.stream.rule: Host(`stream.${DOMAIN:?}`)
      traefik.http.routers.stream.entrypoints: websecure,public   # public services only
      traefik.http.services.stream.loadbalancer.server.port: "8096"

networks:
  proxy:
    external: true
```

After adding a route for an app that needs to know its own address, update the address there, e.g. Nextcloud (`trusted_proxies`, `overwriteprotocol`, `overwrite.cli.url`), SABnzbd (`host_whitelist`), Infisical (`SITE_URL`), Forgejo (`ROOT_URL`, `SSH_DOMAIN`).

### Login via Authentik

- **Apps with OIDC** log in directly with Authentik.
- **Apps without their own login:** middleware `authentik@file` (ForwardAuth) on the public router. No login in LAN/VPN.
- **Per service in Authentik:** application with proxy provider "Forward auth (single application)", external host `https://<name>.${DOMAIN}`, assigned to the embedded outpost.
- **Callback** `/outpost.goauthentik.io/` goes to Authentik for all subdomains (router `auth-outpost`).
- **From `docker-int`:** `traefik-int` asks Authentik via the Traefik on `docker-ext` (`extra_hosts` with `EXT_IP`), the callback takes the same path. On `docker-ext`, `docker-int` is in `forwardedHeaders.trustedIPs` (`INT_IP`), otherwise Traefik overwrites `X-Forwarded-Host`.

## Sources

- [Dockhand manual](https://dockhand.pro/manual/)
- [Dockhand license (BSL 1.1)](https://github.com/Finsys/dockhand)
- [Dockhand issue #793: secrets after Docker restart](https://github.com/Finsys/dockhand/issues/793)
- [Infisical: Docker Compose (self-hosted)](https://infisical.com/docs/self-hosting/deployment-options/docker-compose)
- [Renovate: Docker](https://docs.renovatebot.com/docker/)
- [Traefik: ACME DNS challenge, provider list](https://doc.traefik.io/traefik/https/acme/#providers)
- [Traefik: entrypoints (asDefault)](https://doc.traefik.io/traefik/routing/entrypoints/)
- [linuxserver/socket-proxy](https://github.com/linuxserver/docker-socket-proxy)
