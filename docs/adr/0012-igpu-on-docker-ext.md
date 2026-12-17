# 0012. iGPU on docker-ext for Jellyfin and Immich

Status: accepted (2026-12-08)

## Context

The Proxmox node has an Intel HD 630 (i5-7500T, 7th generation, QuickSync). It encodes and decodes H264, HEVC and HEVC 10-bit and decodes VP9. It cannot do AV1.

Without a GPU, Jellyfin transcoded in software (decode AV1, tone mapping, encode H264). That ran at ~2x real time but put a heavy load on the node's four cores. Immich only transcodes when new videos are uploaded.

A passed-through PCI device can only be used by one VM at a time. The iGPU was attached to the old VM 100, which is dissolved in the move to `docker-int` and `docker-ext`. Jellyfin and Immich run on `docker-ext`.

## Decision

We pass the whole iGPU through to `docker-ext` (resource mapping in Proxmox). Jellyfin uses it for decoding, tone mapping and encoding, Immich for encoding when transcoding videos. Immich's machine learning stays on the CPU.

## Alternatives

The first three were not weighed at the time and have been classified afterwards.

- **Leave the GPU on VM 100:** VM 100 is being dissolved.
- **Share the GPU between several VMs (GVT-g):** the HD 630 supports it, but Intel no longer develops GVT-g, and it is laborious under Proxmox. Only `docker-ext` needs the GPU.
- **Jellyfin in an LXC container with `/dev/dri`:** no passthrough, but outside Compose, Dockhand and the VM backup. Proxmox advises against Docker in an LXC container.
- **Immich machine learning with OpenVINO:** Immich lists OpenVINO for Iris Xe and Arc, older integrated GPUs tend to cause problems according to the docs. OpenVINO needs more RAM than the CPU variant, and the ML jobs only run after uploads.

## Consequences

- VM 100 has no `hostpci` anymore and does not start automatically, so it does not grab the GPU again after the node reboots.
- The CPU still decodes AV1. That is the largest share of the transcoding load.
- Tone mapping in Jellyfin needs an Intel OpenCL runtime that still supports the 7th generation. How it gets into the image is in the reference.
- Revisit when a second VM needs the GPU or new hardware arrives (AV1 from the 11th generation, SR-IOV from the 12th).

## References

- [docs/igpu-transcoding.md](../igpu-transcoding.md): settings, measurements
- [docs/proxmox-bootstrap.md](../proxmox-bootstrap.md#6-pass-through-the-igpu-for-quicksync): pass through the iGPU
- Implementation: [tofu/main.tf](../../tofu/main.tf) (`pci_mapping`), role [quicksync](../../ansible/roles/quicksync/tasks/main.yml), stacks [jellyfin](../../stacks/jellyfin/compose.yaml) and [immich](../../stacks/immich/compose.yaml)
- [Immich: hardware transcoding](https://immich.app/docs/features/hardware-transcoding), [Immich: ML hardware acceleration](https://immich.app/docs/features/ml-hardware-acceleration)
