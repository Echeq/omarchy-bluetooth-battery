# Security Policy

## Supported versions

Security fixes are provided for the latest `0.4.x` release. Older versions are not supported; upgrade to `0.4.x` before reporting a problem.

## Reporting a vulnerability

Do not open a public issue for a vulnerability.

- Once this repository is public, use GitHub's **private vulnerability reporting** from the repository's **Security** tab.
- If that is not available, contact the repository maintainers through their GitHub profile and ask for a private channel before sharing details.

Please include enough information to reproduce and assess the issue. You will get an acknowledgement and a status update as the report is triaged.

## Scope

This plugin is a bar widget that runs unsandboxed inside `omarchy-shell` (Quickshell). It has the same access as the shell process it loads into. In normal operation it:

- reads BlueZ and UPower state over D-Bus, including device names, addresses, and battery levels;
- reads an optional librepods `status.json` for AirPods battery and noise mode;
- writes a BlueZ device alias when you rename a device;
- writes local history to `Quickshell.stateDir + "/bluetooth-battery-history.json"`.

It does not make network requests. Issues in scope include, for example, code execution or injection through device-provided strings, unsafe handling of `status.json` contents, writes outside the intended state file, and path or command injection. Vulnerabilities in BlueZ, Quickshell, Omarchy, or the separate librepods daemon belong in their own projects.

## What to include

- The plugin version from `manifest.json`.
- Your Omarchy, Quickshell, and BlueZ versions (for example `omarchy --version`, `quickshell --version`, `bluetoothctl --version`).
- Steps to reproduce, with the device class or model involved.
- Relevant logs or D-Bus output. Redact device names, MAC addresses, and serial numbers if they are sensitive.
