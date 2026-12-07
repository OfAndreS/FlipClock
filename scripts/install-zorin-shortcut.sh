#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DESKTOP_DIR="${HOME}/.local/share/applications"
ICON_PATH="${APP_DIR}/assets/icon.png"
BIN_PATH="${APP_DIR}/build/linux/x64/release/bundle/flipclock"

if command -v flutter >/dev/null 2>&1; then
  FLUTTER_BIN="$(command -v flutter)"
elif [ -x "${HOME}/development/flutter/bin/flutter" ]; then
  FLUTTER_BIN="${HOME}/development/flutter/bin/flutter"
else
  echo "Erro: Flutter SDK não encontrado no PATH nem em ~/development/flutter/bin/flutter."
  exit 1
fi

echo "Instalando dependências e compilando FlipClock (release)..."
(cd "${APP_DIR}" && "${FLUTTER_BIN}" pub get && "${FLUTTER_BIN}" build linux --release)

mkdir -p "${DESKTOP_DIR}"

cat > "${DESKTOP_DIR}/flipclock.desktop" <<EOF
[Desktop Entry]
Name=FlipClock
Comment=Cronômetro e Timer 3D Flip Clock em Liquid Glass
Path=${APP_DIR}/build/linux/x64/release/bundle
Exec="${BIN_PATH}"
Icon=${ICON_PATH}
Terminal=false
Type=Application
Categories=Utility;Office;
StartupWMClass=com.andre.flipclock
EOF

chmod +x "${DESKTOP_DIR}/flipclock.desktop"
update-desktop-database "${DESKTOP_DIR}" 2>/dev/null || true

echo "Pronto! O FlipClock v3 (Flutter) foi atualizado no menu de aplicativos do Zorin OS."
