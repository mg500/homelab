# iGPU transcoding: Jellyfin and Immich with QuickSync

Jellyfin and Immich on `docker-ext` transcode with the Proxmox node's iGPU (Intel HD 630 in the i5-7500T, QuickSync). This page describes how it is configured and why it behaves the way it does.

Decisions: [ADR 0012](adr/0012-igpu-on-docker-ext.md) (iGPU on docker-ext, Immich ML on the CPU), [ADR 0013](adr/0013-jellyfin-on-the-google-tv-stick.md) (audio and video formats on the Google TV stick).

Prerequisite: [pass through the iGPU](proxmox-bootstrap.md#6-pass-through-the-igpu-for-quicksync).

## Player

Google TV stick, 1080p without HDR, no AC3/EAC3. Audio setting and formats: [ADR 0013](adr/0013-jellyfin-on-the-google-tv-stick.md).

## Where the iGPU is set up

The iGPU passes from the node through the VM into the containers, each layer needs its own setting:

| Where | What |
|---|---|
| Proxmox | VM 100: `hostpci0` removed, `onboot=0`, so it does not grab the GPU again after the node reboots. Its disks are unchanged. |
| OpenTofu (`terraform.tfvars`, private) | `docker-ext`: `pci_mapping = "igpu"`. The VM's RAM stays reserved in full, passthrough rules out ballooning. |
| Ansible | Role `quicksync` (VA-API drivers from non-free, Docker waits for `renderD128` at boot), `quicksync_enabled` in `host_vars/docker-ext.yml`. |
| Stack `jellyfin` | `devices: /dev/dri:/dev/dri`. The linuxserver image adds the user to the `render` group itself. The healthcheck fails without `renderD128`. |
| Stack `jellyfin` | `DOCKER_MODS=linuxserver/mods:jellyfin-opencl-intel`, see below. |
| Stack `immich` | `immich-server` with `devices: /dev/dri:/dev/dri`. The services `quicksync` and `vaapi` in Immich's `hwaccel.transcoding.yml` contain nothing else, hence no `extends`. |

`vainfo` in the VM: decode and encode H264, HEVC and HEVC 10-bit, decode VP9. **No AV1:** Intel supports it from the 11th generation only. The CPU still decodes AV1 files (`libdav1d`), the GPU handles tone mapping and encoding.

### OpenCL for tone mapping

The linuxserver image ships no Intel OpenCL runtime. Without it, tone mapping aborts (`Failed to get number of OpenCL platforms: -1001`). The mod `jellyfin-opencl-intel` installs the current runtime and always also `intel-opencl-icd-legacy1` 24.35.30872.22. According to Intel (release page 24.35.30872.22), Kaby Lake is only supported via this legacy1 package ("Legacy", OpenCL 3.0).

Check: `docker exec jellyfin clinfo -l` shows `Intel(R) HD Graphics 630` (last checked 2026-12-08).

### Render node missing in the container

Docker reads `/dev/dri` when a container starts. If `renderD128` is missing then, ffmpeg aborts with `Device creation failed` on `-init_hw_device vaapi`, and clients stall or report a source error (seen 2026-12-18 after a reboot).

- Prevention: the role `quicksync` delays `docker.service` until `renderD128` exists (at most 30 s).
- Detection: the Jellyfin healthcheck turns unhealthy.
- Fix: `docker restart jellyfin`, `docker exec jellyfin ls /dev/dri` then lists `renderD128`.

## Settings in Jellyfin

*Dashboard → Playback → Transcoding*:

| Setting | Value | Why |
|---|---|---|
| Hardware acceleration | Intel QuickSync (QSV), `/dev/dri/renderD128` | |
| Hardware decoding | H264, HEVC, HEVC 10bit, VP9, VP9 10bit, MPEG2, VC1 | **Not AV1**, the HD 630 cannot do it |
| Hardware encoding | on | |
| Low-power encoder | off | Not needed on the 7th generation and rather error-prone (GuC/HuC) |
| Allow HEVC encoding | off | The clients support H264, and that is faster on the HD 630 |
| Tone mapping | on, `bt2390` | HDR → SDR on the GPU, needed for the Google TV stick |
| Throttle transcodes | on | Without throttling, ffmpeg transcodes the whole movie ahead at 2x, even if nobody keeps watching |
| Transcoding thread count | Auto | After the buffer is filled the load drops sharply. If the initial phase slows down other services, set it to 2. The peak then stays at 2 of 4 cores, 1x real time is still enough |

Check: the ffmpeg log (*Dashboard → Logs*, `FFmpeg.Transcode-*`) shows `h264_qsv` instead of `libx264`.

### Measurement (2026-12-08)

A movie in AV1 with Dolby Vision/HDR10 and EAC3 5.1 on the Google TV stick:

| | Before (software) | After (QuickSync) |
|---|---|---|
| Video | `libdav1d` → `tonemapx` (CPU) → `libx264` | `libdav1d` → `tonemap_opencl` (GPU) → `h264_qsv` (GPU) |
| Audio | `copy` (EAC3, the stick freezes) | `libfdk_aac -ac 2` |
| Speed | ~2x, everything on the CPU | ~2.7x, only AV1 decoding on the CPU |

### Why the CPU still spikes briefly

Measured on docker-ext (4 cores) with the same movie: ffmpeg was at ~230 % CPU for the first minutes, then at 3–11 %.

1. **Buffer first, then throttle:** after starting or seeking, ffmpeg transcodes as fast as it can until about 3 minutes of buffer exist. Then throttling pauses ffmpeg, and it only keeps up from there. `ps` and `top` show the average since start in the first view, i.e. the high initial phase.
2. **AV1 on the CPU:** the HD 630 cannot do AV1, `libdav1d` decodes 1080p 10-bit in software. That is the largest share.
3. **Copies between CPU and GPU:** when the CPU decodes, the frames go to the GPU (tone mapping), back to the CPU and then to the encoder. Scaling happens on the CPU before that. HEVC files stay entirely on the GPU.

The best remedy is the right format, 1080p SDR ([ADR 0013](adr/0013-jellyfin-on-the-google-tv-stick.md)). If the initial phase slows down other services, the thread limit helps (see table).

## Settings in Immich

*Administration → Settings → Video transcoding → Hardware acceleration*:

| Setting | Value | Why |
|---|---|---|
| Acceleration API | Quick Sync | According to Immich, prefer the more specific API. If it does not work, VAAPI |
| Hardware decoding | off | Without it the CPU does decoding and tone mapping, which is Immich's default. The docs do not say whether Immich's image ships the legacy OpenCL runtime for Gen9 |
| Target codec | H264 (default) | VP9 with QSV needs at least the 9th generation according to Immich |

Check with the job *Transcode videos → Missing*: Immich reports `Transcoding video … with QSV-accelerated encoding and software decoding`, ffmpeg starts with `-init_hw_device qsv` (last checked 2026-12-08).

Immich only transcodes when new videos are uploaded, not on every playback. The gain is therefore smaller than with Jellyfin. Machine learning runs on the CPU ([ADR 0012](adr/0012-igpu-on-docker-ext.md)). `immich-dev` has `/dev/dri` as well.
