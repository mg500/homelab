# Prometheus, Loki, Grafana

Metrics and logs on `docker-int`: Alloy forwards the container logs to Loki, Prometheus scrapes CrowdSec, Grafana shows both.

```mermaid
flowchart LR
    ext_alloy["alloy<br/>docker-ext"] -- ":3500" --> alloy["alloy"]
    alloy --> loki["Loki"]
    crowdsec["crowdsec<br/>docker-ext"] -- ":6060" --> prom["Prometheus"]
    prom & loki --> grafana["Grafana"]
```

First start, folders owned by the images' users:

```sh
mkdir -p ${DATA_ROOT}/prometheus/{data,grafana,loki}
sudo chown 65534:65534 ${DATA_ROOT}/prometheus/data
sudo chown 10001:10001 ${DATA_ROOT}/prometheus/loki
sudo chown 472:0 ${DATA_ROOT}/prometheus/grafana
```

## Dashboards

- In the repo under `grafana/dashboards/<folder>/*.json`, one subfolder = one folder in Grafana, reloaded every 60 s.
- To change: edit in Grafana, *Export → JSON*, replace the file, commit. Saving in the UI does not work.
- CrowdSec: from [crowdsecurity/grafana-dashboards](https://github.com/crowdsecurity/grafana-dashboards) (`dashboards_v5`), `${DS_PROMETHEUS}` replaced with `prometheus`.
