# 0004. Traefik instead of Nginx Proxy Manager

Status: accepted (2026-11-08)

## Context

Nginx Proxy Manager (NPM) kept the routes in its own database, maintained via its web UI. That put routing outside the Git repo and the GitOps workflow. There are many services, most of them internal only, some public. There was already experience with Traefik from an earlier k3s lab.

## Decision

Traefik is the reverse proxy. The routes are labels directly on the service in the compose file. A wildcard certificate comes via DNS challenge. The internal entrypoint is the default. A router is only public if it is on an allowlist in the repo, CI checks that. Each Docker VM has its own instance ([0005](0005-two-docker-vms-by-vlan.md)).

## Alternatives

- **Keep NPM:** routing not in Git.
- Other reverse proxies (e.g. Caddy) were not weighed. Traefik is closer to an industry standard and known from Kubernetes as an ingress.

## Consequences

- Routing changes via commits, CI checks public routers and the network `proxy`.
- No individual subdomains appear in the Certificate Transparency log.
- Traefik needs the Docker API, it reads it only via a socket proxy.
- A bug in a middleware on the public entrypoint takes down all public services. So test new middlewares on a single router first.

## References

- [docs/updates-and-deploy.md](../updates-and-deploy.md#reverse-proxy-with-traefik): entrypoints, labels, login
- [stacks/traefik/compose.yaml](../../stacks/traefik/compose.yaml), [stacks/traefik-int/compose.yaml](../../stacks/traefik-int/compose.yaml)
