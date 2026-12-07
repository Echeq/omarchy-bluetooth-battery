# Contributing to Bluetooth Battery

Thanks for taking the time to contribute. Bluetooth Battery is an Omarchy bar widget that shows the battery level and connection history of Bluetooth devices. This guide covers how to report problems, propose changes, and get a development environment running.

## Ways to contribute

- **Bugs** — report incorrect battery values, missing devices, layout problems, or crashes with a clear reproduction.
- **Features** — suggest improvements to the popup, bar chips, device detail view, or settings.
- **Translations** — improve or extend the strings in `i18n/en.json` and `i18n/es.json`.
- **Testing** — try the widget on different Omarchy and BlueZ versions, device classes, and AirPods models, then report what works and what does not.
- **Docs** — fix unclear instructions, add screenshots, or document device-specific behavior.

## Before you open an issue

- Search existing issues and pull requests first; your problem may already be reported.
- Open an issue to discuss larger features before writing code, so the design and scope can be agreed on.
- Small, obvious fixes such as typos or one-line bug fixes can go straight to a pull request.

## Development setup

1. Clone the repository from GitHub, then `cd` into the `omarchy-bluetooth-battery` clone folder.

2. For live development, symlink the checkout into the Omarchy plugin directory instead of copying it:

   ```bash
   mkdir -p ~/.config/omarchy/plugins
   ln -s "$PWD" ~/.config/omarchy/plugins/echeq.bluetooth-battery
   omarchy-shell shell reloadPlugins
   ```

3. Run the tests:

   ```bash
   npm test
   ```

   The suite contains 35 Node tests and covers the pure logic in `Model.js`.

4. Run the checks:

   ```bash
   qmllint Panel.qml DeviceDetail.qml
   omarchy plugin validate .
   omarchy agent look plugin "$PWD"
   ```

Open `demo/index.html` in a browser for the static visual preview with sample data.

## Code guidelines

- Use the Omarchy theme tokens (`Style`, `Color`, theme colors) rather than hardcoded colors, sizes, or fonts.
- Render device-provided data such as names and model strings with `Text.PlainText` so they cannot be interpreted as markup.
- Never interpolate values into shell commands; call typed process or D-Bus APIs instead.
- Use `Style.duration()` for animations so motion follows the active theme and accessibility settings.
- Keep logic in `Model.js` pure and covered by tests; keep QML thin and free of untested business rules.
- Add every new user-facing string to both `i18n/en.json` and `i18n/es.json`.
- Keep device data handling defensive: values from BlueZ and from `status.json` may be missing, stale, or malformed.

## AirPods and librepods

AirPods battery and noise mode can come from a librepods-compatible daemon that writes `$XDG_STATE_HOME/librepods/status.json`. That daemon is a separate program licensed under GPL-3.0. Do not bundle it and do not copy GPL code into this MIT-licensed plugin. The plugin only reads the documented `status.json` file.

## Pull requests

- Keep one problem per pull request; split unrelated changes.
- Describe what changed and why, and link the related issue.
- List the verification commands you ran from the setup section above.
- Include a screenshot or short recording for any UI change.
- Update the README, both i18n files, and the tests when behavior changes.

## Licensing of contributions

By contributing, you agree that your work is licensed under the MIT License, the same license as this project.

## Security

Do not file public issues for vulnerabilities. See [SECURITY.md](SECURITY.md) for how to report them privately.
