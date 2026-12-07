[English](README.md) | [简体中文](README.zh-CN.md)

# Bluetooth Battery

> A third-party Omarchy bar widget that shows per-device Bluetooth battery chips, charging state, and last-connection history.

## Demo

![Bluetooth Battery popup](demo/preview-crop.png)

Static preview with sample data. The installed widget follows the active Omarchy theme.

## Features

- One battery chip per connected device in the bar, up to `maxBarDevices`, lowest battery first, red below `lowThreshold`.
- Category-aware icons and names: headphones, earbuds, mouse, keyboard, microphone, phone, speaker, gamepad, watch, TV, and a generic fallback.
- Popup with connected, remembered, and nearby devices.
- Live battery levels with a charging animation; coarse or cached values are marked `~`.
- Last-connection history for remembered devices.
- Friendly names, falling back to category and short address when BlueZ reports a MAC, UUID, or serial-like name.
- Inline rename that writes the BlueZ alias, so the name persists across apps.
- Detail view with model, address, battery components, charging, noise mode, case lid, adapter, and paired/trusted state.
- Refresh, Bluetooth power switch, and scan/pair from the popup.

## Requirements

- Omarchy quattro with `omarchy-shell` (Quickshell 0.3.x) and its bar.
- BlueZ, which Omarchy already provides.
- Optional: a librepods-compatible daemon for AirPods AACP battery and noise data.

## Installation

Clone the public repository and run the installer:

```bash
git clone https://github.com/Echeq/omarchy-bluetooth-battery.git
cd omarchy-bluetooth-battery
./scripts/install.sh
```

Or install it in one command directly from the repository:

```bash
omarchy plugin add https://github.com/Echeq/omarchy-bluetooth-battery.git
omarchy plugin enable echeq.bluetooth-battery
omarchy bar put echeq.bluetooth-battery --section right
```

For a development symlink, use `./scripts/install.sh --link`. For manual steps, persistence, updates, and the annotated commands, see [docs/INSTALL.md](docs/INSTALL.md).

The install is per-user: the enabled state, bar placement, and settings live in `~/.config/omarchy/shell.json` and survive reboots and Omarchy updates; see [Persistence and updates](docs/INSTALL.md#persistence-and-updates).

The installed folder must be named `echeq.bluetooth-battery`.

Community plugin, not affiliated with the Omarchy project.

## Replacing the stock Bluetooth widget

The plugin can sit next to `omarchy.bluetooth`, or replace it:

```bash
omarchy plugin disable omarchy.bluetooth --yes
```

The stock widget is disabled and removed from the bar; this plugin stays enabled and placed. Revert with:

```bash
omarchy plugin enable omarchy.bluetooth
omarchy bar put omarchy.bluetooth --section right
```

> The stock panel also provides forget, audio-output switching, and keyboard navigation. This plugin focuses on battery, details, and connecting.

## Usage

- **Left-click** the bar widget to open the popup; **right-click** a device chip to open its details.
- **Click a device row** (either button) for details; use the back arrow to return.
- **Rename** in the detail view to set a BlueZ alias.
- **Refresh** restarts discovery and reloads daemon and history state.
- **Scan / Stop** and **Pair / Connect / Disconnect** act on nearby and known devices.
- The **power switch** in the popup header toggles the Bluetooth radio.

## Configuration

Settings are per bar-widget instance and live in the bar layout entry.

| Key | Type | Default | Purpose |
| --- | --- | --- | --- |
| `lowThreshold` | integer, 1–80 | `20` | Battery percentage below which a chip turns red. |
| `maxBarDevices` | integer, 1–10 | `3` | Maximum number of device chips in the bar. |
| `showBarDevices` | boolean | `true` | Show one chip per device; `false` shows a single icon with the lowest battery. Also a toggle in the popup. |

Example bar layout entry:

```json
{"id":"echeq.bluetooth-battery","lowThreshold":20,"maxBarDevices":3,"showBarDevices":true}
```

Change a value from the shell with, for example:

```bash
omarchy bar set echeq.bluetooth-battery lowThreshold 25 --json
```

## Battery accuracy

- BlueZ exposes battery only when the device provides `org.bluez.Battery1`; many devices report coarse values in 10% steps and update rarely.
- Remembered devices show the last known value with `~`; the detail view shows the source and age (`AACP (librepods)`, `BlueZ`, or `Last known`).
- Charging inferred from a rising sample is approximate and expires after 15 minutes; AACP charging is authoritative.
- No software can make a device report more precisely than its firmware allows.

## AirPods battery

BlueZ may expose only a single `Battery1` level for AirPods. A librepods-compatible daemon provides headset, pod, and case levels plus noise mode over AACP, and the plugin prefers that data while the headset is connected. The daemon is separate and not bundled. Setup and security notes are in [docs/INSTALL.md](docs/INSTALL.md#airpods-and-the-librepods-daemon).

## Troubleshooting

- `br-connection-page-timeout`: the headset is not reachable. Disconnect it from an iPhone or Mac, power it on, and put it in pairing mode.
- No battery: BlueZ may not expose a level, and AirPods need librepods. A `~` value is the last known reading, not a live one.
- Odd names: rename the device, or accept the category and short-address fallback.
- Two component bars on AirPods Pro are intentional (left, right, case); AirPods Max shows one.
- Plugin missing: run `omarchy-shell shell reloadPlugins`, then `omarchy-shell shell rescanPlugins`, and check `omarchy plugin list`.

More fixes, including reverting to the stock widget, are in [docs/INSTALL.md](docs/INSTALL.md#troubleshooting).

## Development

```bash
npm test
qmllint Panel.qml DeviceDetail.qml
omarchy plugin validate .
omarchy agent look plugin "$PWD"
```

Use `./scripts/install.sh --link` for a live symlink. Open `demo/index.html` in a browser for the static preview.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, and follow [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md). Report vulnerabilities privately as described in [SECURITY.md](SECURITY.md).

## License

MIT. See [LICENSE](LICENSE).
