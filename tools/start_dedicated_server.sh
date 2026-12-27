#!/usr/bin/env bash
set -euo pipefail

PORT="${1:-7777}"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if command -v godot4 >/dev/null 2>&1; then
  GODOT_BIN="godot4"
elif command -v godot >/dev/null 2>&1; then
  GODOT_BIN="godot"
else
  echo "[ERROR] godot4/godot not found in PATH. Install Godot 4.3+ Linux headless binary."
  exit 1
fi

echo "Starting Gruesome Gorilla 20-player dedicated server on UDP :${PORT}..."
exec "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" -- --server --port="${PORT}"
