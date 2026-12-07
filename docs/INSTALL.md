# Installing Bluetooth Battery

This guide covers installing, updating, configuring, and removing the Bluetooth Battery bar widget for Omarchy quattro. For an overview, see the [README](../README.md).

## Requirements

- Omarchy quattro with `omarchy-shell` and the Omarchy bar (Quickshell 0.3.x).
- BlueZ, which Omarchy installs by default.
- A checkout or download of this repository.
- Optional: a librepods-compatible daemon for AirPods AACP data. See [AirPods and the librepods daemon](#airpods-and-the-librepods-daemon).

The plugin is a bar widget only. It does not ship a daemon, a service, or a system package.

## Install from GitHub

Add the plugin directly from its public repository, then enable and place it:

```bash
omarchy plugin add https://github.com/Echeq/omarchy-bluetooth-battery.git
omarchy plugin enable echeq.bluetooth-battery
omarchy bar put echeq.bluetooth-battery --section right
```

Later updates: `omarchy plugin update echeq.bluetooth-battery`.

## Install from a checkout

Clone this repository from its GitHub page, or download and unpack it, then enter the checkout directory:

```bash
git clone https://github.com/Echeq/omarchy-bluetooth-battery.git
cd omarchy-bluetooth-battery
```

The checkout folder can have any name. The installed folder must be named `echeq.bluetooth-battery`; the scripts and the manual steps below handle that.

### Script install (stable copy)

```bash
./scripts/install.sh
```

This copies the plugin to `~/.config/omarchy/plugins/echeq.bluetooth-battery`, rescans plugins, enables the widget, and places it in the right bar section. A copy is independent of the checkout, so you can move or delete the checkout afterwards.

If the target already exists, the script stops instead of overwriting it. Pass `--force` to move the old target to a timestamped `.bak` path first. Pass `--yes` for non-interactive runs; `--help` lists all options.

### Development install (symlink)

```bash
./scripts/install.sh --link
```

This links `~/.config/omarchy/plugins/echeq.bluetooth-battery` to the checkout, so QML and JavaScript edits are read from the repository. Reload the shell after pulling changes (see [Updates](#persistence-and-updates)).

### Replace the stock widget during install

```bash
./scripts/install.sh --replace-stock
```

This installs the plugin and disables `omarchy.bluetooth`, removing the stock widget from the bar. Read [Replacing the stock Bluetooth widget](#replacing-the-stock-bluetooth-widget) before using it.

## Manual install

If an older copy exists, remove it first so no stale QML remains. Then, from the repository checkout:

```bash
mkdir -p ~/.config/omarchy/plugins/echeq.bluetooth-battery
rm -rf ~/.config/omarchy/plugins/echeq.bluetooth-battery
mkdir -p ~/.config/omarchy/plugins/echeq.bluetooth-battery
cp -R manifest.json Panel.qml DeviceDetail.qml Model.js i18n README.md LICENSE ~/.config/omarchy/plugins/echeq.bluetooth-battery/
omarchy-shell shell rescanPlugins
omarchy plugin enable echeq.bluetooth-battery
omarchy bar put echeq.bluetooth-battery --section right
```

The installed folder name must be exactly `echeq.bluetooth-battery`, matching the plugin id in `manifest.json`.

## Verify the install

```bash
omarchy plugin list | grep echeq.bluetooth-battery
omarchy-shell shell listShellConfig | grep -o 'echeq.bluetooth-battery'
```

The first command should list the plugin as enabled and as a third-party bar widget. The second should show it in the bar layout, normally in the `right` section. If the widget does not appear, see [Troubleshooting](#troubleshooting).

## Replacing the stock Bluetooth widget

The plugin works alongside `omarchy.bluetooth`. To use it instead of the stock widget:

```bash
omarchy plugin disable omarchy.bluetooth --yes
```

Verified behavior: the stock widget is disabled and removed from the bar, while `echeq.bluetooth-battery` remains enabled and in its bar section. No further bar edit is needed.

> The stock panel also provides forget, audio-output switching, and keyboard navigation. This plugin focuses on battery, device details, and connecting. If you rely on those stock actions, keep both widgets or use the stock one for them.

Revert at any time:

```bash
omarchy plugin enable omarchy.bluetooth
omarchy bar put omarchy.bluetooth --section right
```

## Configuration

Settings are stored per bar-widget instance in the bar layout entry. Defaults come from `manifest.json`:

| Key | Type | Default | Range | Purpose |
| --- | --- | --- | --- | --- |
| `lowThreshold` | integer | `20` | 1–80 | Battery percentage below which a chip turns red. |
| `maxBarDevices` | integer | `3` | 1–10 | Maximum number of device chips shown in the bar. |
| `showBarDevices` | boolean | `true` | — | Show one chip per connected device. `false` shows a single icon with the lowest battery. |

Set a value from the shell:

```bash
omarchy bar set echeq.bluetooth-battery lowThreshold 25 --json
omarchy bar set echeq.bluetooth-battery maxBarDevices 2 --json
omarchy bar set echeq.bluetooth-battery showBarDevices false --json
```

Read the result back:

```bash
omarchy-shell shell listShellConfig | grep -o '"showBarDevices":[a-z]*'
```

The popup also has a bar-view toggle. It writes `showBarDevices` back through the same setting, so the choice survives shell restarts and later bar edits.

The equivalent entry in `~/.config/omarchy/shell.json` looks like this:

```json
{"id":"echeq.bluetooth-battery","lowThreshold":20,"maxBarDevices":3,"showBarDevices":true}
```

Prefer `omarchy bar set` and `omarchy bar put` over hand-editing `shell.json`; they validate the layout and notify the running shell.

## AirPods and the librepods daemon

Some AirPods models expose a single `org.bluez.Battery1` level, or none at all. The AACP protocol provides headset, left, right, and case levels plus noise mode, but BlueZ does not speak it. A separate [librepods](https://github.com/thisisgm/omarchy-pods) daemon can; the plugin reads its `status.json` and prefers AACP data while the headset is connected. Without the daemon, the plugin still shows the connection, last connection, and any `Battery1` level BlueZ exposes.

The daemon is not bundled with this plugin. Install it separately:

```bash
git clone https://github.com/thisisgm/omarchy-pods /tmp/omarchy-pods
cd /tmp/omarchy-pods
./setup
```

`setup` installs build dependencies with `sudo` (`cmake`, `ninja`, `qt6-connectivity`, `qt6-tools`, `qt6-declarative`, `pkgconf`, `libpulse`), builds the GPL-3.0 daemon, installs it under `~/.local`, and enables the `librepods.service` user unit.

Verify and inspect:

```bash
systemctl --user is-enabled librepods.service
systemctl --user is-active librepods.service
ls -l ~/.local/state/librepods/status.json
```

The plugin reads `$XDG_STATE_HOME/librepods/status.json`, falling back to `~/.local/state/librepods/status.json`.

Per-pod and case values depend on the model and firmware. When a value is absent, the plugin shows whatever level is available rather than inventing one.

> Security: the librepods daemon is a separate GPL-3.0 program, not part of this MIT-licensed plugin. Its `setup` script runs `sudo` to install distribution packages and builds software from source. Review the repository and the script before running it. This plugin only reads the documented `status.json` file and does not copy GPL code.

If the AirPods show `br-connection-page-timeout`, see [Troubleshooting](#troubleshooting).

## Persistence and updates

### Where the plugin lives

- The plugin is installed under `~/.config/omarchy/plugins/echeq.bluetooth-battery`. Omarchy updates do not overwrite it.
- `omarchy plugin enable` and `omarchy bar put` write `~/.config/omarchy/shell.json`. The enabled state and bar placement survive reboot, shell restarts, and Omarchy updates.
- A development install is a symlink, so the plugin files remain in this repository.

Back up the shell configuration before large changes:

```bash
cp ~/.config/omarchy/shell.json ~/.config/omarchy/shell.json.bak
```

### Update the plugin

- **Git-installed** (`omarchy plugin add` with this repository's URL): `omarchy plugin update echeq.bluetooth-battery`.
- **Manual or script copy**: re-run `./scripts/install.sh` from an updated checkout, then `omarchy-shell shell rescanPlugins`.
- **Development symlink**: pull the repository, then reload the plugin:

  ```bash
  git pull
  omarchy-shell shell reloadPlugins
  ```

### librepods service

`librepods.service` is a systemd user service. It persists across reboots when enabled; `setup` enables it. Check it with:

```bash
systemctl --user is-enabled librepods.service
```

## Data and state

The connection history is plugin state, not configuration. It lives at:

```
Quickshell.stateDir + "/bluetooth-battery-history.json"
```

`Quickshell.stateDir` is per shell instance, typically a hash-named directory under `~/.local/state/quickshell/by-shell/`. Find existing files with:

```bash
ls ~/.local/state/quickshell/by-shell/*/bluetooth-battery-history.json
```

The file is updated on connected and disconnected transitions and is bounded to 50 entries. BlueZ exposes no last-connected timestamp, so history starts when the plugin first observes a device; a device already connected at install time shows "Connected now" until it disconnects once. Deleting the file resets history and cached last-known levels.

The optional daemon writes its own state at `$XDG_STATE_HOME/librepods/status.json`. This plugin never writes there.

## Troubleshooting

### `br-connection-page-timeout`

The headset is not reachable. Disconnect it from an iPhone or Mac, power it off and on, put it in pairing mode, then connect from the popup. Being connected to another host is the most common cause.

### No battery percentage

- BlueZ only exposes a level when the device provides `org.bluez.Battery1`, or when the plugin has a history entry.
- AirPods need the librepods daemon for AACP levels.
- A value marked `~` is the last known reading, not a live one. Open the detail view to see the source and age.
- Coarse values in 10% steps can sit still for a long time; this is the device firmware, not the widget.

### Weird or truncated names

Vendor names are sometimes a MAC, UUID, or serial. The plugin strips MAC-derived suffixes, hides serial-like names in favor of a category and short address, and keeps known devices visible. Rename the device in its detail view to set a BlueZ alias that other apps also see.

### Two bars for AirPods Pro, one for AirPods Max

This is intentional. Pro-series earbuds report left, right, and case levels, so the detail view shows a bar per component. AirPods Max reports one headset level.

### Disconnect keeps bouncing back

The librepods daemon can auto-reconnect a paired headset. Stop the daemon or disconnect from the other host:

```bash
systemctl --user stop librepods.service
```

Re-enable it with `systemctl --user start librepods.service`. Also check that no iPhone or Mac is claiming the headset.

### Plugin does not load or does not appear

```bash
omarchy-shell shell reloadPlugins
omarchy-shell shell rescanPlugins
omarchy plugin list | grep echeq.bluetooth-battery
omarchy-shell shell listShellConfig | grep -o 'echeq.bluetooth-battery'
```

Confirm the folder is `~/.config/omarchy/plugins/echeq.bluetooth-battery` and contains `manifest.json` and `Panel.qml`. If the plugin is enabled but missing from the bar, run:

```bash
omarchy bar put echeq.bluetooth-battery --section right
```

### Return to the stock Bluetooth widget

```bash
omarchy plugin enable omarchy.bluetooth
omarchy bar put omarchy.bluetooth --section right
```

The stock widget and this plugin can both stay in the bar.

## Uninstall

Run the uninstall script from a checkout:

```bash
./scripts/uninstall.sh
```

Or remove it manually:

```bash
omarchy plugin disable echeq.bluetooth-battery --yes
rm -rf ~/.config/omarchy/plugins/echeq.bluetooth-battery
omarchy-shell shell rescanPlugins
omarchy plugin enable omarchy.bluetooth
omarchy bar put omarchy.bluetooth --section right
```

The last two commands restore the stock Bluetooth widget. To remove leftover plugin state, delete the history file listed in [Data and state](#data-and-state). If you installed librepods only for this plugin, stop and disable its user service separately; the plugin does not manage it.

## Security

The widget runs unsandboxed inside `omarchy-shell` and has the same access as the shell process. In normal operation it:

- reads BlueZ device and battery state over D-Bus, including device names, addresses, and battery levels;
- reads the optional librepods `status.json`;
- writes a BlueZ device alias when you rename a device;
- writes local history to `Quickshell.stateDir + "/bluetooth-battery-history.json"`.

It makes no network requests. Report vulnerabilities privately as described in [SECURITY.md](../SECURITY.md), not in a public issue.
