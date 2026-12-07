#!/usr/bin/env bash
set -euo pipefail

echo ""
echo "  =========================================="
echo "    rslama Installer (macOS / Linux)"
echo "    https://github.com/XsoraS/rslama"
echo "  =========================================="
echo ""

OS="$(uname -s)"
INSTALL_DIR="$HOME/.local/bin"
mkdir -p "$INSTALL_DIR"

if [ "$OS" = "Darwin" ]; then
  ASSET="rslama-macos-arm64.tar.gz"
else
  ASSET="rslama-linux-x64.tar.gz"
fi

URL="https://github.com/XsoraS/rslama/releases/latest/download/${ASSET}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[1/3] Downloading ${ASSET}..."
curl -fsSL "$URL" -o "$TMP_DIR/$ASSET"

echo "[2/3] Extracting to ${INSTALL_DIR}..."
tar -xzf "$TMP_DIR/$ASSET" -C "$TMP_DIR"
install -m 755 "$TMP_DIR/rslama" "$INSTALL_DIR/rslama"
install -m 755 "$TMP_DIR/rslama-app" "$INSTALL_DIR/rslama-app"

if [ "$OS" = "Linux" ]; then
  echo "[3/3] Creating Linux desktop launcher (~/.local/share/applications/rslama.desktop)..."
  mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons"
  [ -f "$TMP_DIR/assets/rslama-logo.png" ] && cp "$TMP_DIR/assets/rslama-logo.png" "$HOME/.local/share/icons/rslama.png"
  cat > "$HOME/.local/share/applications/rslama.desktop" <<EOF
[Desktop Entry]
Name=rslama
Comment=Native Rust Local AI App
Exec=$INSTALL_DIR/rslama-app
Icon=$HOME/.local/share/icons/rslama.png
Terminal=false
Type=Application
Categories=Development;Utility;
EOF
fi

echo ""
echo "  rslama installed to ${INSTALL_DIR}!"
echo "  Run: rslama-app  (or: rslama --help)"
echo ""
