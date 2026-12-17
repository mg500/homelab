# Authentik

First start (server and worker run as UID 1000):

```sh
mkdir -p ${DATA_ROOT}/authentik/{data,custom-templates}
chown -R 1000:1000 ${DATA_ROOT}/authentik/{data,custom-templates}
```

Then create the admin account: `https://auth.${DOMAIN}/if/flow/initial-setup/`

ForwardAuth per service: [docs/updates-and-deploy.md](../../docs/updates-and-deploy.md#login-via-authentik).
