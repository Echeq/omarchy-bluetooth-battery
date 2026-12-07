#!/usr/bin/env bash
# Uninstall the Bluetooth Battery bar widget for the current user.
# No sudo. The optional librepods daemon and its state are left untouched.

set -euo pipefail

ID="echeq.bluetooth-battery"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TARGET="$HOME/.config/omarchy/plugins/$ID"

ASSUME_YES=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [--yes]

Remove the Bluetooth Battery widget and restore the stock Bluetooth widget.
No sudo is required; only \$HOME/.config/omarchy/plugins/$ID is removed.

Options:
  --yes       Do not ask for confirmation.
  -h, --help  Show this help.
EOF
}

log() {
  printf '%s\n' "$*"
}

die() {
  printf 'uninstall.sh: %s\n' "$*" >&2
  exit 1
}

while (( $# > 0 )); do
  case "$1" in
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

if (( ASSUME_YES == 0 )); then
  printf 'Remove %s and restore omarchy.bluetooth? [y/N] ' "$ID"
  read -r answer
  case "$answer" in
    y|Y|yes|YES)
      ;;
    *)
      log "Aborted."
      exit 0
      ;;
  esac
fi

log "Disabling $ID..."
if ! omarchy plugin disable "$ID" --yes; then
  log "warning: $ID was not enabled or is not installed; continuing."
fi

if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
  rm -rf -- "$TARGET"
  log "Removed $TARGET"
else
  log "Nothing to remove at $TARGET"
fi

log "Rescanning Omarchy shell plugins..."
omarchy-shell shell rescanPlugins

log "Restoring the stock omarchy.bluetooth widget..."
omarchy plugin enable omarchy.bluetooth
omarchy bar put omarchy.bluetooth --section right

cat <<'EOF'

The optional librepods.service and its separately installed GPL daemon were
left untouched. This script did not read or modify ~/.local/state/librepods.

To stop and disable the daemon yourself:
  systemctl --user stop librepods.service
  systemctl --user disable librepods.service

To remove its state directory as well (your choice):
  rm -rf ~/.local/state/librepods
EOF

# SCRIPT_DIR is resolved for consistency with install.sh and future use.
: "$SCRIPT_DIR"
