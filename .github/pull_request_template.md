## What

<!-- What changes in this pull request? -->

## Why

<!-- What problem does it solve, and why this approach? -->

## Verification

```bash
node --test
omarchy plugin validate .
qmllint Panel.qml DeviceDetail.qml
```

If the UI changed, also run:

```bash
omarchy agent look plugin "$PWD"
```

## Screenshots / recording

<!-- Before and after for UI changes; write "n/a" otherwise. -->

## Checklist

- [ ] Tests pass (`node --test`)
- [ ] `qmllint` passes, or remaining warnings are explained
- [ ] New UI strings use i18n keys present in both `i18n/en.json` and `i18n/es.json`
- [ ] User-visible text uses `PlainText` formatting where applicable
- [ ] No GPL code is bundled into this MIT-licensed plugin
