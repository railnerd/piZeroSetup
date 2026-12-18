#!/usr/bin/env bash
set -euo pipefail

BOOT_DIR="${1:-/Volumes/bootfs}"
CONFIG_FILE="$BOOT_DIR/config.txt"
CMDLINE_FILE="$BOOT_DIR/cmdline.txt"

if [[ ! -f "$CONFIG_FILE" || ! -f "$CMDLINE_FILE" ]]; then
  echo "Error: Could not find config.txt and cmdline.txt in '$BOOT_DIR'." >&2
  echo "Usage: $0 [bootfs_mount_path]" >&2
  exit 1
fi

# Create one-time backups if they do not already exist
if [[ ! -f "$CONFIG_FILE.bak" ]]; then
  cp "$CONFIG_FILE" "$CONFIG_FILE.bak"
fi
if [[ ! -f "$CMDLINE_FILE.bak" ]]; then
  cp "$CMDLINE_FILE" "$CMDLINE_FILE.bak"
fi

# 1. Update config.txt idempotently
if ! grep -Eq '^[[:space:]]*dtoverlay=dwc2,dr_mode=peripheral([[:space:]]|$)' "$CONFIG_FILE"; then
  # Ensure file ends with a newline before appending
  if [[ -s "$CONFIG_FILE" && -n "$(tail -c 1 "$CONFIG_FILE")" ]]; then
    printf '\n' >> "$CONFIG_FILE"
  fi

  last_section="$(grep -E '^[[:space:]]*\[[^]]+\]' "$CONFIG_FILE" | tail -n 1 | tr -d '[:space:]' || true)"
  if [[ "$last_section" != "[all]" ]]; then
    printf '[all]\n' >> "$CONFIG_FILE"
  fi

  printf 'dtoverlay=dwc2,dr_mode=peripheral\n' >> "$CONFIG_FILE"
fi

# 2. Update cmdline.txt idempotently (must remain a single line)
cmdline="$(tr -d '\r\n' < "$CMDLINE_FILE")"

if ! grep -Eq '(^|[[:space:]])rootwait([[:space:]]|$)' <<< "$cmdline"; then
  echo "Error: 'rootwait' not found in '$CMDLINE_FILE'." >&2
  exit 1
fi

if ! grep -Eq '(^|[[:space:]])modules-load=dwc2,g_serial([[:space:]]|$)' <<< "$cmdline"; then
  if grep -Eq '(^|[[:space:]])modules-load=' <<< "$cmdline"; then
    echo "Error: Existing 'modules-load=' parameter found in '$CMDLINE_FILE'. Please merge 'dwc2,g_serial' manually." >&2
    exit 1
  fi
  cmdline="$(sed -E 's/(^|[[:space:]])rootwait([[:space:]]|$)/\1rootwait modules-load=dwc2,g_serial\2/' <<< "$cmdline")"
fi

if ! grep -Eq '(^|[[:space:]])systemd\.wants=serial-getty@ttyGS0\.service([[:space:]]|$)' <<< "$cmdline"; then
  if grep -Eq '(^|[[:space:]])modules-load=dwc2,g_serial([[:space:]]|$)' <<< "$cmdline"; then
    cmdline="$(sed -E 's/(^|[[:space:]])modules-load=dwc2,g_serial([[:space:]]|$)/\1modules-load=dwc2,g_serial systemd.wants=serial-getty@ttyGS0.service\2/' <<< "$cmdline")"
  else
    cmdline="$(sed -E 's/(^|[[:space:]])rootwait([[:space:]]|$)/\1rootwait systemd.wants=serial-getty@ttyGS0.service\2/' <<< "$cmdline")"
  fi
fi

printf '%s\n' "$cmdline" > "$CMDLINE_FILE"

echo "=== Changes to $CONFIG_FILE ==="
diff -u "$CONFIG_FILE.bak" "$CONFIG_FILE" || true

echo ""
echo "=== Changes to $CMDLINE_FILE ==="
diff -u "$CMDLINE_FILE.bak" "$CMDLINE_FILE" || true

echo ""
echo "Setup complete. Next steps:"
echo "  1. Eject the SD card: diskutil eject \"$BOOT_DIR\""
echo "  2. Insert the SD card into the Pi Zero 2 W and connect a data USB cable to the inner 'USB' port (not 'PWR IN')."
echo "  3. Wait ~30-60s for boot, then connect: screen /dev/cu.usbmodem* 115200"
