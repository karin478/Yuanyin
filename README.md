![A yellow duck wearing headphones on a teal sound wave](docs/banner.png)

# Yuanyin · 原音

**Keep music and video at their usual volume during calls on macOS.**

[简体中文](README.zh-CN.md) · [Download for Mac](../../releases/latest) · [Privacy](SECURITY.md) · [Build from source](#build-from-source) · [MIT](LICENSE)

A call starts. Your song gets quieter even though the volume slider hasn't moved. Yuanyin is a small menu bar app that routes other apps' sound back to the same speakers while the call is active. Your volume keys still work. No audio driver, account or subscription.

**macOS 14.2+** · Apple silicon and Intel · English and Simplified Chinese

## Get started

1. Download the universal ZIP and its matching `.sha256` file from [Releases](../../releases). Check the ZIP before opening it. The command below is for version 1.0.0, run from the download folder.
   ```sh
   shasum -a 256 -c Yuanyin-1.0.0-macOS-universal.zip.sha256
   ```
2. Unzip and move **Yuanyin.app** into Applications. Quit any earlier copy before launching. The ZIP contains an ad hoc signed build without Apple notarization. Gatekeeper may block downloaded builds. If so, use the source build below. Keep macOS security protections enabled.
3. Allow **System Audio Recording**. Yuanyin needs this permission to relay playback. If you declined, use the menu to open **System Settings → Privacy & Security → Screen & System Audio Recording**. Only system audio access is needed. A rebuild or update may prompt again.
4. Start music at a comfortable level in a separate app, then join a call. Click the waveform in the menu bar. A filled circle signals active routing. Toggle **Keep volume during calls** to compare. If you previously turned the volume up to compensate, lower it first.

## Choose the call app

| Under **Call app** | What happens |
| --- | --- |
| **Automatic** (default) | Looks for simultaneous audio input and output from the same app or a recognized helper. No list of required calling apps. |
| **Manual only** | Waits for a selection. Useful if a recording or streaming app triggers automatic mode. |
| **An active playback process** | Treats that process as the call and relays other audio. Choose the call, not your music player. Useful for split-process apps, listen-only calls or a muted mic. |

Manual selection lasts until that process stops output, the route disappears, you pause, sleep or quit. Apps can keep their output open after a call. Select **Manual only** to clear a selection or return to **Automatic**. The mode is remembered, the process identity is not.

**Open at Login** is optional and off by default. To uninstall, turn it off, quit Yuanyin and move the app to the Trash.

## Compatibility

- **What works best** — A single output-only device with a mono or stereo Float32 stream, such as the built-in speakers, with a separate microphone. Yuanyin follows the call output. When multiple routes qualify, it prefers the default output and skips ambiguous choices.
- **What was tested** — The audio technique was verified in a live WeChat call on macOS 26 using built-in speakers. The generalized release has automated tests for unknown apps, helper processes, multiple calls, route changes and manual selection. Other clients and hardware are not individually certified.
- **Browser calls** — Tabs can share an audio process. A tab playing music may be excluded together with the call. Try a separate player or browser.
- **Limits** — Yuanyin targets the system's audio ducking. It cannot reverse volume changes inside an app, protected playback or Bluetooth headset bandwidth changes. For safety it skips devices exposing microphone inputs on the same device and devices with multiple output streams. Other audio routers may conflict.
- **If audio changes unexpectedly** — Pause or quit Yuanyin. After switching devices, select **Reconnect** if offered. A call played over speakers can still pick up room sound through the call app's microphone.

## What happens to the audio?

Yuanyin reads Core Audio process activity. During routing, a private [Core Audio process tap](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps) reads other playback on the chosen device. It excludes itself, detected input apps and the selected call family. Detection is approximate. An unrecognized call process could be relayed too. The original path is muted only while the tap is read.

The relay holds a near-unity duck request of `0.999`. In tested versions of macOS the mixer exempts requesting clients from one another's attenuation. After a short fade, audio samples pass through at unity gain. No master volume changes. The implementation uses undocumented `AudioDeviceDuck` and TCC permission APIs. An OS update may break them.

**Audio stays in memory.** Yuanyin does not open the microphone, save recordings, collect analytics or send data over the network. Read the [privacy and security notes](SECURITY.md) before granting access.

## Build from source

Install Apple's Command Line Tools with a macOS 14.2+ SDK, then run these commands from the source folder.

```sh
make verify
open build/Yuanyin.app
```

`make test` uses synthetic data. `make package` builds both architectures, signs the bundle locally, verifies the unpacked ZIP and writes a SHA-256 file in `dist/`. Only `make check-hardware` creates a temporary inactive audio graph for a local device check. It never starts playback or capture.

See [contributing and release instructions](CONTRIBUTING.md) and [artwork prompts](docs/artwork.md). The ducking approach draws on [FineTune's investigation](https://github.com/ronitsingh10/FineTune/pull/482) and [Apple's voice processing talk](https://developer.apple.com/videos/play/wwdc2023/10235/). Independent project, unaffiliated with the calling apps.
