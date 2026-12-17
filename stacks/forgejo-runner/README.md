# Forgejo Runner

Fetches jobs from `https://git.${DOMAIN}` (outbound only) and runs them in a separate Docker (dind), not in the host's Docker: jobs see neither the containers nor the secrets of the other stacks.

**Limit:** dind runs privileged. A job that breaks out is root on docker-int. So only own repos, no pull requests from foreign forks, no runners for other users. Real isolation only with a separate VM.

## Registration

Forgejo → *Site administration → Actions → Runners → Create new runner*, UUID and token as `RUNNER_UUID` and `RUNNER_TOKEN` in Infisical.

In workflows `runs-on: docker` or `ubuntu-latest` (labels in `runner.labels`, both Debian with Node).
