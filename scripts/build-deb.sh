#!/usr/bin/env bash
set -euo pipefail

# Использование: ./scripts/build-deb.sh <deb_arch> <out_dir> [eclipse_release]
# Например: ./scripts/build-deb.sh amd64 /work/dist
DEB_ARCH="${1:-amd64}"
OUT_DIR="${2:-/work/dist}"
ECLIPSE_RELEASE="${3:-}"

export DEBIAN_FRONTEND=noninteractive

case "$DEB_ARCH" in
  amd64) ECLIPSE_ARCH="x86_64" ;;
  arm64) ECLIPSE_ARCH="aarch64" ;;
  *)
    echo "Неподдерживаемая архитектура: $DEB_ARCH (доступны: amd64, arm64)" >&2
    exit 1
    ;;
esac

echo "=== Установка инструментов упаковки ==="
apt-get update
apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  tar \
  gzip \
  dpkg-dev \
  fakeroot

# Автоматический поиск последнего стабильного R-релиза на download.eclipse.org
BASE_RELEASE_URL="https://download.eclipse.org/technology/epp/downloads/release"
if [ -z "$ECLIPSE_RELEASE" ]; then
  echo "=== Поиск последнего стабильного релиза Eclipse CDT ==="
  CANDIDATES=$(curl -fsSL "${BASE_RELEASE_URL}/" \
    | grep -oE 'href="[0-9]{4}-[0-9]{2}/"' \
    | cut -d'"' -f2 | tr -d '/' | sort -ru || true)

  for rel in $CANDIDATES; do
    test_file="eclipse-cpp-${rel}-R-linux-gtk-${ECLIPSE_ARCH}.tar.gz"
    if curl -fsI "${BASE_RELEASE_URL}/${rel}/R/${test_file}.sha512" >/dev/null 2>&1; then
      ECLIPSE_RELEASE="$rel"
      break
    fi
  done

  if [ -z "$ECLIPSE_RELEASE" ]; then
    ECLIPSE_RELEASE="2026-12"
  fi
fi

PKG_VERSION="${ECLIPSE_RELEASE//-/.}"
TAR_NAME="eclipse-cpp-${ECLIPSE_RELEASE}-R-linux-gtk-${ECLIPSE_ARCH}.tar.gz"
MIRROR_URL="https://www.eclipse.org/downloads/download.php?file=/technology/epp/downloads/release/${ECLIPSE_RELEASE}/R/${TAR_NAME}&r=1"
DIRECT_URL="${BASE_RELEASE_URL}/${ECLIPSE_RELEASE}/R/${TAR_NAME}"
SHA512_URL="${DIRECT_URL}.sha512"

echo "Выбран релиз Eclipse CDT: $ECLIPSE_RELEASE (версия пакета: $PKG_VERSION, архив: $TAR_NAME)"

WORKDIR="/tmp/eclipse-cdt-pkg"
PKG_DIR="$WORKDIR/pkg"
rm -rf "$WORKDIR"
mkdir -p "$WORKDIR" "$PKG_DIR" "$OUT_DIR"

echo "=== Скачивание ${TAR_NAME} ==="
curl -fL --retry 3 "$MIRROR_URL" -o "$WORKDIR/$TAR_NAME" || curl -fL --retry 3 "$DIRECT_URL" -o "$WORKDIR/$TAR_NAME"

if curl -fsSL "$SHA512_URL" -o "$WORKDIR/$TAR_NAME.sha512"; then
  echo "=== Проверка SHA512 ==="
  EXPECTED_HASH=$(awk '{print $1}' "$WORKDIR/$TAR_NAME.sha512" | head -n1)
  ACTUAL_HASH=$(sha512sum "$WORKDIR/$TAR_NAME" | awk '{print $1}')
  if [ "$EXPECTED_HASH" != "$ACTUAL_HASH" ]; then
    echo "Ошибка проверки SHA512! Ожидалось: $EXPECTED_HASH, получено: $ACTUAL_HASH" >&2
    exit 1
  fi
  echo "SHA512 OK"
fi

echo "=== Распаковка в /opt/eclipse-cdt ==="
mkdir -p "$PKG_DIR/opt"
tar -xzf "$WORKDIR/$TAR_NAME" -C "$PKG_DIR/opt"
mv "$PKG_DIR/opt/eclipse" "$PKG_DIR/opt/eclipse-cdt"

# Запускаемый скрипт в /usr/bin
mkdir -p "$PKG_DIR/usr/bin"
cat > "$PKG_DIR/usr/bin/eclipse-cdt" <<'EOF'
#!/usr/bin/env bash
exec /opt/eclipse-cdt/eclipse "$@"
EOF
chmod 0755 "$PKG_DIR/usr/bin/eclipse-cdt"
ln -s eclipse-cdt "$PKG_DIR/usr/bin/eclipse"

# Иконки из состава Eclipse (или SVG-фоллбэк)
INSTALLED_ICON=0
for sz in 16 32 48 128 256; do
  icon_src=$(find "$PKG_DIR/opt/eclipse-cdt" -name "eclipse${sz}.png" | head -n1 || true)
  if [ -n "$icon_src" ]; then
    install -D -m 0644 "$icon_src" "$PKG_DIR/usr/share/icons/hicolor/${sz}x${sz}/apps/eclipse-cdt.png"
    INSTALLED_ICON=1
  fi
done

if [ "$INSTALLED_ICON" -eq 0 ] && [ -f "$PKG_DIR/opt/eclipse-cdt/icon.xpm" ]; then
  install -D -m 0644 "$PKG_DIR/opt/eclipse-cdt/icon.xpm" "$PKG_DIR/usr/share/pixmaps/eclipse-cdt.xpm"
fi

# Ярлык в меню приложений
mkdir -p "$PKG_DIR/usr/share/applications"
cat > "$PKG_DIR/usr/share/applications/eclipse-cdt.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Eclipse CDT
Name[ru]=Eclipse IDE (C/C++)
Comment=Eclipse IDE for C/C++ Developers
Comment[ru]=Среда разработки Eclipse CDT для C и C++
Exec=eclipse-cdt %F
Icon=eclipse-cdt
Categories=Development;IDE;
Keywords=c;cpp;c++;eclipse;cdt;ide;разработка;
Terminal=false
StartupNotify=true
StartupWMClass=Eclipse
EOF

# Формируем DEBIAN/control (учтены Ubuntu 22/24/26, Zorin OS 17/18, Astra Linux 1.7/1.8)
INSTALLED_SIZE=$(du -sk "$PKG_DIR/opt" "$PKG_DIR/usr" | awk '{s+=$1} END {print s}')
mkdir -p "$PKG_DIR/DEBIAN"

cat > "$PKG_DIR/DEBIAN/control" <<EOF
Package: eclipse-cdt
Version: ${PKG_VERSION}
Section: devel
Priority: optional
Architecture: ${DEB_ARCH}
Installed-Size: ${INSTALLED_SIZE}
Maintainer: vex-ru <https://github.com/vex-ru/eclipsecdt-install>
Homepage: https://www.eclipse.org/cdt/
Depends: libc6, libgtk-3-0t64 | libgtk-3-0, libxtst6, libxrender1, libgl1, build-essential, gdb, desktop-file-utils
Recommends: libwebkit2gtk-4.1-0 | libwebkit2gtk-4.0-37, cmake, clang
Description: Eclipse IDE for C/C++ Developers (with bundled JRE)
 Official Eclipse CDT package from eclipse.org bundled with JustJ JRE
 and preconfigured dependencies for C/C++ development (GCC, G++, GDB, Make).
EOF

cat > "$PKG_DIR/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
exit 0
EOF

cat > "$PKG_DIR/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
exit 0
EOF

chmod 0755 "$PKG_DIR/DEBIAN/postinst" "$PKG_DIR/DEBIAN/postrm"

DEB_NAME="eclipse-cdt_${PKG_VERSION}_${DEB_ARCH}.deb"
echo "=== Сборка пакета $OUT_DIR/$DEB_NAME ==="
fakeroot dpkg-deb -Zxz --build "$PKG_DIR" "$OUT_DIR/$DEB_NAME"
echo "$PKG_VERSION" > "$OUT_DIR/VERSION"
echo "$ECLIPSE_RELEASE" > "$OUT_DIR/ECLIPSE_RELEASE"
ls -lh "$OUT_DIR/$DEB_NAME"