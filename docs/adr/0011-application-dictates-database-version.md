# 0011. The application dictates the database version

Status: accepted (2026-12-04), MongoDB part superseded by [0021](0021-unifi-on-docker-int.md)

## Context

Many stacks bring their own database (Postgres, Redis, Valkey, MongoDB). Renovate does not know which version an application supports. A Postgres major needs a dump and restore, it does not start with the old data directory. Tags like `postgres:16-alpine` only name the major version. Immich specifies its Postgres image in the release notes. MongoDB 5.0 and later needs AVX, which the NAS lacks.

## Decision

For databases Renovate only offers patches and digests, the images are pinned to digests for that. Moving to a new minor or major version happens by hand when the application requires it (release notes, official compose file) or support ends. Immich's Postgres image is blocked for Renovate, MongoDB stays below 5.0.

## Alternatives

- **Treat databases like other images:** an automatic minor can break the application, a major does not start.
- **Always the latest version by hand:** same risks, more effort, no benefit for the application.

## Consequences

- The end of support of the databases has to be tracked manually. The overview is in the reference.
- A major upgrade is manual work: dump, new version, restore, backup beforehand.
- The stacks run different versions of the same database.

## References

- [renovate.json5](../../renovate.json5), [docs/updates-and-deploy.md](../updates-and-deploy.md#databases)
- [endoflife.date](https://endoflife.date)
