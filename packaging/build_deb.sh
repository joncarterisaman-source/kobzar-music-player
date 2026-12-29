#!/usr/bin/env bash
set -euo pipefail

# Пакування Linux release-бандлу плеєра «Кобзар» у Debian-пакет (.deb)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

PACKAGE_NAME="kobzar"
ARCH="amd64"
MAINTAINER="Kobzar Project <dev@kobzar.ua>"

PUBSPEC_FILE="${PROJECT_ROOT}/pubspec.yaml"
BUNDLE_DIR="${PROJECT_ROOT}/build/linux/x64/release/bundle"
ICON_FILE="${PROJECT_ROOT}/assets/icon/kobzar_icon.png"
DESKTOP_FILE="${PROJECT_ROOT}/packaging/kobzar.desktop"
DIST_DIR="${PROJECT_ROOT}/dist"

# Читаємо версію з pubspec.yaml (без +build суфікса)
VERSION="1.1.0"
if [[ -f "${PUBSPEC_FILE}" ]]; then
  RAW_VERSION="$(sed -nE 's/^version:[[:space:]]*([^[:space:]+]+).*/\1/p' "${PUBSPEC_FILE}" | head -n 1)"
  if [[ -n "${RAW_VERSION}" ]]; then
    VERSION="${RAW_VERSION}"
  fi
fi

OUTPUT_DEB="${DIST_DIR}/${PACKAGE_NAME}_${VERSION}_${ARCH}.deb"

# Перевірки наявності необхідних файлів та інструментів
if ! command -v dpkg-deb >/dev/null 2>&1; then
  echo "ПОМИЛКА: утиліту 'dpkg-deb' не знайдено. Встановіть пакет 'dpkg'." >&2
  exit 1
fi

if [[ ! -d "${BUNDLE_DIR}" ]]; then
  echo "ПОМИЛКА: не знайдено зібраний Linux bundle: ${BUNDLE_DIR}" >&2
  echo "Спочатку виконайте: flutter build linux --release" >&2
  exit 1
fi

if [[ ! -f "${BUNDLE_DIR}/kobzar" ]]; then
  echo "ПОМИЛКА: у бандлі відсутній виконуваний файл ${BUNDLE_DIR}/kobzar" >&2
  exit 1
fi

if [[ ! -f "${ICON_FILE}" ]]; then
  echo "ПОМИЛКА: не знайдено іконку: ${ICON_FILE}" >&2
  exit 1
fi

if [[ ! -f "${DESKTOP_FILE}" ]]; then
  echo "ПОМИЛКА: не знайдено .desktop файл: ${DESKTOP_FILE}" >&2
  exit 1
fi

# Тимчасовий робочий каталог (автоматично очищується при завершенні)
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kobzar-deb-build.XXXXXX")"
cleanup() {
  rm -rf "${WORK_DIR}"
}
trap cleanup EXIT

PKG_ROOT="${WORK_DIR}/${PACKAGE_NAME}_${VERSION}_${ARCH}"

echo "→ Підготовка структури пакета ${PACKAGE_NAME} ${VERSION} (${ARCH})..."
mkdir -p \
  "${PKG_ROOT}/DEBIAN" \
  "${PKG_ROOT}/opt/${PACKAGE_NAME}" \
  "${PKG_ROOT}/usr/bin" \
  "${PKG_ROOT}/usr/share/applications" \
  "${PKG_ROOT}/usr/share/icons/hicolor/512x512/apps" \
  "${PKG_ROOT}/usr/share/pixmaps"

# Копіювання Flutter Linux release bundle
cp -a "${BUNDLE_DIR}/." "${PKG_ROOT}/opt/${PACKAGE_NAME}/"

# Виставлення коректних прав доступу в /opt/kobzar
find "${PKG_ROOT}/opt/${PACKAGE_NAME}" -type d -exec chmod 0755 {} +
find "${PKG_ROOT}/opt/${PACKAGE_NAME}" -type f -exec chmod 0644 {} +
chmod 0755 "${PKG_ROOT}/opt/${PACKAGE_NAME}/kobzar"

# Launcher-скрипт у /usr/bin/kobzar
cat > "${PKG_ROOT}/usr/bin/${PACKAGE_NAME}" <<'EOF'
#!/bin/sh
exec /opt/kobzar/kobzar "$@"
EOF
chmod 0755 "${PKG_ROOT}/usr/bin/${PACKAGE_NAME}"

# FreeDesktop .desktop файл та іконка
install -m 0644 "${DESKTOP_FILE}" "${PKG_ROOT}/usr/share/applications/${PACKAGE_NAME}.desktop"
install -m 0644 "${ICON_FILE}" "${PKG_ROOT}/usr/share/icons/hicolor/512x512/apps/${PACKAGE_NAME}.png"
install -m 0644 "${ICON_FILE}" "${PKG_ROOT}/usr/share/pixmaps/${PACKAGE_NAME}.png"

# Обчислення Installed-Size у кілобайтах
INSTALLED_SIZE="$(du -sk "${PKG_ROOT}/opt" "${PKG_ROOT}/usr" | awk '{sum += $1} END {print sum}')"

# Файл метаданих DEBIAN/control
cat > "${PKG_ROOT}/DEBIAN/control" <<EOF
Package: ${PACKAGE_NAME}
Version: ${VERSION}
Section: sound
Priority: optional
Architecture: ${ARCH}
Installed-Size: ${INSTALLED_SIZE}
Maintainer: ${MAINTAINER}
Depends: libgtk-3-0, libgstreamer1.0-0, libgstreamer-plugins-base1.0-0, gstreamer1.0-plugins-good, gstreamer1.0-alsa, libasound2 | libasound2t64, libstdc++6, libgcc-s1
Recommends: gstreamer1.0-plugins-ugly, gstreamer1.0-plugins-bad, gstreamer1.0-libav, xdg-desktop-portal
Description: Кобзар — український музичний плеєр
 Кросплатформний музичний плеєр із вбудованою колекцією українських
 мелодій (тембри Бандура, Сопілка, Фортепіано), еквалайзером,
 візуалізатором звуку, текстами пісень, підтримкою власних файлів
 MP3/WAV/OGG/FLAC/M4A та експортом у формат WAV.
EOF
chmod 0644 "${PKG_ROOT}/DEBIAN/control"

# Хуки оновлення кешу іконок і бази .desktop файлів
cat > "${PKG_ROOT}/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
exit 0
EOF
chmod 0755 "${PKG_ROOT}/DEBIAN/postinst"

cat > "${PKG_ROOT}/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
exit 0
EOF
chmod 0755 "${PKG_ROOT}/DEBIAN/postrm"

# Нормалізація прав на каталог DEBIAN
chmod 0755 "${PKG_ROOT}/DEBIAN"

# Створення каталогу dist/ та пакування .deb
mkdir -p "${DIST_DIR}"
rm -f "${OUTPUT_DEB}"

echo "→ Збірка пакета: ${OUTPUT_DEB}"
if dpkg-deb --help 2>&1 | grep -q -- '--root-owner-group'; then
  dpkg-deb --build --root-owner-group "${PKG_ROOT}" "${OUTPUT_DEB}"
else
  dpkg-deb --build "${PKG_ROOT}" "${OUTPUT_DEB}"
fi

echo "✓ Готово: ${OUTPUT_DEB}"
echo
dpkg-deb -I "${OUTPUT_DEB}"
