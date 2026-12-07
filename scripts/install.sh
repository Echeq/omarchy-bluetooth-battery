#!/usr/bin/env bash
# Install the Bluetooth Battery bar widget into the user's Omarchy plugin folder.
# No sudo, no writes outside the plugin target.

set -euo pipefail

ID="echeq.bluetooth-battery"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
TARGET="$HOME/.config/omarchy/plugins/$ID"

LINK=0
REPLACE_STOCK=0
FORCE=0
ASSUME_YES=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [--link] [--replace-stock] [--force] [--yes]

Install the Bluetooth Battery widget for the current user.
No sudo is required; only \$HOME/.config/omarchy/plugins/$ID is written.

Options:
  --link           Symlink the plugin target to this repository (development).
  --replace-stock  Disable the stock omarchy.bluetooth widget after installing.
  --force          Move an existing non-symlink target to
                   "$TARGET.bak.<timestamp>" before installing.
  --yes            Non-interactive mode (passes --yes to Omarchy where supported).
  -h, --help       Show this help.
EOF
}

log() {
  printf '%s\n' "$*"
}

die() {
  printf 'install.sh: %s\n' "$*" >&2
  exit 1
}

while (( $# > 0 )); do
  case "$1" in
    --link)
      LINK=1
      ;;
    --replace-stock)
      REPLACE_STOCK=1
      ;;
    --force)
      FORCE=1
      ;;
    --yes)
      ASSUME_YES=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      die "unknown option: $1"
      ;;
  esac
  shift
done

command -v omarchy >/dev/null 2>&1 ||
  die "'omarchy' was not found. Install Omarchy and make sure 'omarchy' is on PATH."
command -v omarchy-shell >/dev/null 2>&1 ||
  die "'omarchy-shell' was not found. Install Omarchy and make sure 'omarchy-shell' is on PATH."

mkdir -p -- "$(dirname -- "$TARGET")"

# True when TARGET is a symlink that resolves to this repository.
target_is_repo_symlink() {
  [ -L "$TARGET" ] || return 1
  local resolved
  resolved="$(readlink -f -- "$TARGET" 2>/dev/null || true)"
  [ -n "$resolved" ] && [ "$resolved" = "$REPO_ROOT" ]
}

if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
  if target_is_repo_symlink; then
    log "Target is already a development symlink to $REPO_ROOT; leaving it in place."
    LINK=1
    FORCE=0
  else
    if (( FORCE == 0 )); then
      die "Target already exists: $TARGET. Re-run with --force to move it to $TARGET.bak.$(date +%s) and replace it."
    fi
    BACKUP="$TARGET.bak.$(date +%s)"
    while [ -e "$BACKUP" ] || [ -L "$BACKUP" ]; do
      BACKUP="$TARGET.bak.$(date +%s).$$"
    done
    mv -- "$TARGET" "$BACKUP"
    log "Moved existing target to $BACKUP"
  fi
fi

if (( LINK == 1 )); then
  if [ ! -L "$TARGET" ]; then
    ln -s -- "$REPO_ROOT" "$TARGET"
    log "Linked $TARGET -> $REPO_ROOT"
  fi
else
  mkdir -p -- "$TARGET"
  for item in manifest.json Panel.qml DeviceDetail.qml Model.js i18n README.md LICENSE; do
    src="$REPO_ROOT/$item"
    if [ ! -e "$src" ]; then
      if [ "$item" = "LICENSE" ]; then
        log "warning: $src not found; skipping LICENSE."
        continue
      fi
      die "required file not found: $src"
    fi
    rm -rf -- "$TARGET/$item"
    cp -R -- "$src" "$TARGET/$item"
  done
  log "Copied plugin files to $TARGET"
fi

log "Rescanning Omarchy shell plugins..."
omarchy-shell shell rescanPlugins

log "Enabling $ID..."
omarchy plugin enable "$ID"

log "Placing $ID in the right bar section..."
omarchy bar put "$ID" --section right

if (( REPLACE_STOCK == 1 )); then
  log "Disabling the stock omarchy.bluetooth widget..."
  if ! omarchy plugin disable omarchy.bluetooth --yes; then
    log "warning: could not disable omarchy.bluetooth (it may already be disabled)."
  fi
fi

cat <<EOF

Installed $ID.

Verification:
  omarchy plugin list | grep -F 'echeq.bluetooth-battery'
  omarchy bar get echeq.bluetooth-battery showBarDevices
  omarchy-shell shell listShellConfig | grep -o 'echeq.bluetooth-battery'

Revert (restores the stock Bluetooth widget):
  "$SCRIPT_DIR/uninstall.sh"
EOF

# ASSUME_YES is accepted for scripted installs; Omarchy's enable/bar commands
# have no confirmation prompt, and disable takes --yes above.
: "$ASSUME_YES"
