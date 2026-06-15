#!/usr/bin/env bash
# capture-bugreport.sh — Capture a bugreport from an adb-connected Android device.
# Usage:
#   capture-bugreport.sh [--output DIR] [--timeout SECS]
#
# Default: output to /tmp/bugreport-<timestamp>/, timeout 300s.

set -euo pipefail

OUTPUT_DIR=""
TIMEOUT=300

while [[ $# -gt 0 ]]; do
  case "$1" in
    --output|-o) OUTPUT_DIR="$2"; shift 2 ;;
    --timeout|-t) TIMEOUT="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: capture-bugreport.sh [--output DIR] [--timeout SECS]"
      echo ""
      echo "Options:"
      echo "  --output, -o    Output directory (default: /tmp/bugreport-<timestamp>)"
      echo "  --timeout, -t   Timeout in seconds (default: 300)"
      exit 0 ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# Defaults
if [[ -z "$OUTPUT_DIR" ]]; then
  OUTPUT_DIR="/tmp/bugreport-$(date +%Y%m%d-%H%M%S)"
fi

# Preflight checks
if ! command -v adb &>/dev/null; then
  echo "ERROR: adb not found in PATH" >&2
  exit 1
fi

DEVICE_COUNT=$(adb devices | grep -c "device$" || true)
if [[ "$DEVICE_COUNT" -eq 0 ]]; then
  echo "ERROR: No adb device connected. Connect a device and try again." >&2
  exit 1
fi
echo "Device(s) found: $DEVICE_COUNT"

mkdir -p "$OUTPUT_DIR"

echo "Capturing bugreport (timeout: ${TIMEOUT}s)..."
echo "Output directory: $OUTPUT_DIR"
echo ""

# Capture bugreport
# adb bugreport <dir> writes a zip file into <dir>
if ! timeout "$TIMEOUT" adb bugreport "$OUTPUT_DIR" 2>&1; then
  echo "ERROR: Bugreport capture timed out or failed after ${TIMEOUT}s" >&2
  exit 1
fi

# Find the zip file
ZIP_FILE=$(find "$OUTPUT_DIR" -name "bugreport-*.zip" -type f | sort -r | head -1)
if [[ -z "$ZIP_FILE" ]]; then
  echo "ERROR: No bugreport zip found in $OUTPUT_DIR" >&2
  exit 1
fi
echo "Zip file: $ZIP_FILE ($(du -h "$ZIP_FILE" | cut -f1))"

# Extract
EXTRACT_DIR="$OUTPUT_DIR/extracted"
mkdir -p "$EXTRACT_DIR"
echo "Extracting to $EXTRACT_DIR..."
unzip -q -o "$ZIP_FILE" -d "$EXTRACT_DIR"

# Find main bugreport txt
BUGREPORT_TXT=$(find "$EXTRACT_DIR" -name "bugreport-*.txt" -type f | sort -r | head -1)
if [[ -z "$BUGREPORT_TXT" ]]; then
  echo "WARNING: No bugreport-*.txt found in extracted contents. Listing files:"
  ls -la "$EXTRACT_DIR"
  exit 1
fi

echo ""
echo "Bugreport captured successfully!"
echo "  Zip:       $ZIP_FILE"
echo "  Text:      $BUGREPORT_TXT"
echo "  Text size: $(du -h "$BUGREPORT_TXT" | cut -f1)"
echo "  Directory: $EXTRACT_DIR"
echo ""

# Quick summary
echo "=== Quick Battery Summary ==="
grep -A 5 "Battery History" "$BUGREPORT_TXT" 2>/dev/null | head -8 || echo "(Battery History section not found)"
echo ""
grep -A 3 "Estimated power use" "$BUGREPORT_TXT" 2>/dev/null | head -6 || echo "(Estimated power use section not found)"
echo ""

# List other key files
echo "=== Other key files in $EXTRACT_DIR ==="
find "$EXTRACT_DIR" -name "*.txt" -o -name "*.log" | head -20
echo ""
echo "Next: parse key sections from $BUGREPORT_TXT"
