# Beszel

Before the first start, create the hub's key pair, otherwise it generates its own and `BESZEL_KEY` does not match:

```sh
mkdir -p ${DATA_ROOT}/beszel/data
ssh-keygen -t ed25519 -N "" -C beszel -f ${DATA_ROOT}/beszel/data/id_ed25519
```

- Content of `id_ed25519.pub` as `BESZEL_KEY` (also in the stack `beszel-agent`).
- Create an admin in the hub, then under *Add System*:
  - NAS: `/beszel_socket/beszel.sock`
  - VMs: IP and port 45876
