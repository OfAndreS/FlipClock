#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DESKTOP_DIR="${HOME}/.local/share/applications"
ICON_PATH="${APP_DIR}/assets/icon.png"
ELECTRON_BIN="${APP_DIR}/node_modules/electron/dist/electron"

if [ ! -d "${APP_DIR}/node_modules" ] || \
   [ ! -f "${APP_DIR}/node_modules/.package-lock.json" ] || \
   [ "${APP_DIR}/package.json" -nt "${APP_DIR}/node_modules/.package-lock.json" ] || \
   { [ -f "${APP_DIR}/package-lock.json" ] && [ "${APP_DIR}/package-lock.json" -nt "${APP_DIR}/node_modules/.package-lock.json" ]; }; then
  echo "Instalando/atualizando dependências..."
  (cd "${APP_DIR}" && npm install)
fi

if [ ! -x "${ELECTRON_BIN}" ]; then
  echo "Baixando binário do Electron..."
  (cd "${APP_DIR}" && node node_modules/electron/install.js)
fi

echo "Compilando FlipClock..."
(cd "${APP_DIR}" && npm run build)

mkdir -p "${DESKTOP_DIR}"

cat > "${DESKTOP_DIR}/flipclock.desktop" <<EOF
[Desktop Entry]
Name=FlipClock
Comment=Cronômetro e Timer 3D Flip Clock em Liquid Glass
Path=${APP_DIR}
Exec="${ELECTRON_BIN}" "${APP_DIR}" --gtk-version=3 --ozone-platform-hint=auto --no-sandbox
Icon=${ICON_PATH}
Terminal=false
Type=Application
Categories=Utility;Office;
StartupWMClass=flipclock
EOF

chmod +x "${DESKTOP_DIR}/flipclock.desktop"
update-desktop-database "${DESKTOP_DIR}" 2>/dev/null || true

echo "Pronto! O FlipClock foi atualizado no menu de aplicativos do Zorin OS."
