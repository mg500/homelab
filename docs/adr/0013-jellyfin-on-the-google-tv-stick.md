# 0013. Jellyfin on the Google TV stick: downmix audio in the app, prefer 1080p SDR

Status: accepted (2026-12-08)

## Context

Playback runs on a Google TV stick (Chromecast with Google TV **HD**, Amlogic S805X2) at 1080p without HDR, with a stereo speaker. The stick has no decoder for AC3 and EAC3 and no passthrough.

A movie (AV1, Dolby Vision with HDR10, audio EAC3 5.1) froze on the stick after 5 seconds, in the browser it played. The server sent the audio unchanged as EAC3 because the app reports EAC3 as supported in its device profile. Since Jellyfin 10.10 the device profile comes from the client, custom profiles on the server no longer exist.

For the Google TV stick, HDR material has to be tone-mapped to SDR on the server.

## Decision

In the Jellyfin app on the stick, "Downmix audio to stereo" is on and the AC3 bitstream is off. The server then converts the audio to AAC. We prefer 1080p SDR releases (H264, HEVC or AV1) that the stick plays directly.

## Alternatives

- **Adjust the device profile on the server:** no longer exists since Jellyfin 10.10.
- **Pass the audio through:** the stick cannot do that.
- **HDR releases with tone mapping on the server:** no better quality on the stick, only load. Remains as a fallback, the iGPU can do it ([0012](0012-igpu-on-docker-ext.md)).
- **Different player** (Apple TV 4K with Infuse or Swiftfin): plays almost everything directly and converts HDR to SDR itself. Only worth it with an HDR-capable screen.

## Consequences

- The setting is per device. A new player needs it again.
- No surround sound. Nothing is lost with a stereo speaker.
- Revisit with a new player, a surround system or an HDR-capable screen.

## References

- [docs/igpu-transcoding.md](../igpu-transcoding.md): starting point, log before and after
