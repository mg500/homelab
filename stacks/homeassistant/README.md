# Home Assistant

Official image without add-ons. `network_mode: host` for mDNS and CoIoT multicast (Shelly Gen1), so no labels: the route is in traefik-int's file provider (`host.docker.internal:8123`).

## Reverse proxy

Since HA ~2026.8 in the UI instead of `configuration.yaml`. After the first start, directly via `http://<docker-int>:8123`, otherwise 400 Bad Request:

*Settings → System → Network → Reverse proxy*: X-Forwarded-For on, trusted proxies `172.16.0.0/12` (Traefik comes via the network `proxy`).

## Shelly in another VLAN

- Add devices by IP (mDNS does not cross VLANs), DHCP reservation per device.
- Gen1: set the CoIoT peer `<docker-int>:5683` in the Shelly UI, then restart the Shelly.
- Gen2+ on battery: outbound WebSocket to `ws://<docker-int>:8123/api/shelly/ws`.
