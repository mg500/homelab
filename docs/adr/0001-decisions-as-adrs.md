# 0001. Record decisions as ADRs

Status: accepted (2026-11-08)

## Context

The reasons for important decisions in the homelab are scattered: in topic docs (e.g. `docs/igpu-transcoding.md`), in commit messages, in `TODO.md` in the private repo and partly only in notes outside the repo. Topic docs get overwritten with every change. Why something was once decided this way and what was rejected along the way then only remains in the Git history.

## Decision

Important decisions get their own Architecture Decision Record (ADR) in `docs/adr/`, following Michael Nygard's format: context, decision, alternatives, consequences. An accepted ADR is not changed anymore. A new decision supersedes it with a new ADR, additions come as a dated addendum ([README](README.md)).

The remaining docs are split by purpose (based on Diátaxis):

- **ADR:** why, with alternatives (`docs/adr/`)
- **How-to:** setup steps (e.g. `docs/proxmox-bootstrap.md`)
- **Reference and explanation:** how it is configured and why it behaves that way (e.g. `docs/igpu-transcoding.md`), with links to the ADRs
- **Open items:** `TODO.md` in the private repo

An ADR is worth it when there were real alternatives, the decision is hard to reverse, or it would otherwise be questioned again later. Settings without trade-offs belong in the reference.

**Public and private:** This repo is public. An ADR must not contain anything that helps an attacker: known vulnerabilities and missing updates (e.g. a firewall without support), details on firewall rules and port forwards, IPs, domains, user names. If a rationale depends on them, the ADR only states the general point ("the firewall routes slowly between VLANs"), the details are in the private repo, and the ADR refers to it ("details in the private repo"). CI (`FORBIDDEN_PATTERNS`) finds domains and IPs, but not vulnerabilities in prose. That remains a check while writing.

## Alternatives

- **Everything in topic docs:** simple, but the rationale gets lost when revising, and decisions spanning several topics have no place.
- **Commit messages only:** hard to find, no overview.
- **Wiki (Wiki.js, Docmost):** separate from the code, does not change together with the stacks and is unreachable when the homelab itself is down.

## Consequences

- With every larger change, briefly check whether an ADR is due.
- Earlier decisions are added when needed. Until then the reasons stay in the topic docs.
- Topic docs get shorter over time, the rationales move into ADRs.

## References

- Michael Nygard: "Documenting Architecture Decisions" (2011)
- Diátaxis: diataxis.fr
