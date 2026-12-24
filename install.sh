#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="vex-ru/eclipsecdt-install"
BASE_RELEASE_URL="https://download.eclipse.org/technology/epp/downloads/release"

_CLEANUP_DIR=""
cleanup() {
  if [ -n "${_CLEANUP_DIR:-}" ] && [ -d "$_CLEANUP_DIR" ]; then
    rm -rf "$_CLEANUP_DIR"
  fi
}
trap cleanup EXIT

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${BLUE}[INFO]${NC} $*"; }
ok()   { echo -e "${GREEN}[OK]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
err()  { echo -e "${RED}[ERR]${NC} $*" >&2; }

run_root() {
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    err "Требуются права суперпользователя (root / sudo)."
    exit 1
  fi
}

usage() {
  cat <<EOF
Установщик Eclipse IDE for C/C++ Developers — https://github.com/${REPO_SLUG}

Использование:
  bash install.sh [опции]

Опции:
  --direct      Установить напрямую с download.eclipse.org (минуя GitHub Releases)
  --uninstall   Удалить установленный Eclipse CDT
  -h, --help    Показать эту справку
EOF
}

uninstall_eclipse() {
  info "Удаление Eclipse CDT..."
  if dpkg -s eclipse-cdt >/dev/null 2>&1; then
    run_root apt-get remove -y eclipse-cdt
  else
    run_root rm -rf /opt/eclipse-cdt \
      /usr/bin/eclipse-cdt /usr/bin/eclipse \
      /usr/share/applications/eclipse-cdt.desktop \
      /usr/share/icons/hicolor/*/apps/eclipse-cdt.png \
      /usr/share/pixmaps/eclipse-cdt.xpm
  fi
  ok "Eclipse CDT удалён."
}

install_direct() {
  local arch eclipse_arch rel="" candidates tar_name url
  arch=$(dpkg --print-architecture 2>/dev/null || uname -m)
  case "$arch" in
    amd64|x86_64)  eclipse_arch="x86_64" ;;
    arm64|aarch64) eclipse_arch="aarch64" ;;
    *)
      err "Неподдерживаемая архитектура: $arch"
      exit 1
      ;;
  esac

  info "Прямая установка Eclipse CDT с официального сайта eclipse.org ($eclipse_arch)..."
  run_root apt-get update
  if apt-cache show libgtk-3-0t64 >/dev/null 2>&1; then
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
      curl ca-certificates tar gzip libgtk-3-0t64 libxtst6 libxrender1 libgl1 build-essential gdb desktop-file-utils
  else
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
      curl ca-certificates tar gzip libgtk-3-0 libxtst6 libxrender1 libgl1 build-essential gdb desktop-file-utils
  fi

  candidates=$(curl -fsSL "${BASE_RELEASE_URL}/" \
    | grep -oE 'href="[0-9]{4}-[0-9]{2}/"' \
    | cut -d'"' -f2 | tr -d '/' | sort -ru || true)
  for c in $candidates; do
    if curl -fsI "${BASE_RELEASE_URL}/${c}/R/eclipse-cpp-${c}-R-linux-gtk-${eclipse_arch}.tar.gz.sha512" >/dev/null 2>&1; then
      rel="$c"
      break
    fi
  done
  [ -z "$rel" ] && rel="2026-12"

  tar_name="eclipse-cpp-${rel}-R-linux-gtk-${eclipse_arch}.tar.gz"
  url="https://www.eclipse.org/downloads/download.php?file=/technology/epp/downloads/release/${rel}/R/${tar_name}&r=1"

  _CLEANUP_DIR=$(mktemp -d /tmp/eclipse-direct.XXXXXX)
  local tmp_dir="$_CLEANUP_DIR"

  info "Скачивание ${tar_name}..."
  curl -fL --progress-bar "$url" -o "$tmp_dir/$tar_name" \
    || curl -fL --progress-bar "${BASE_RELEASE_URL}/${rel}/R/${tar_name}" -o "$tmp_dir/$tar_name"

  info "Распаковка в /opt/eclipse-cdt..."
  run_root rm -rf /opt/eclipse-cdt
  run_root tar -xzf "$tmp_dir/$tar_name" -C /opt
  run_root mv /opt/eclipse /opt/eclipse-cdt

  run_root tee /usr/bin/eclipse-cdt >/dev/null <<'EOF'
#!/usr/bin/env bash
exec /opt/eclipse-cdt/eclipse "$@"
EOF
  run_root chmod 0755 /usr/bin/eclipse-cdt
  run_root ln -sf eclipse-cdt /usr/bin/eclipse

  run_root tee /usr/share/applications/eclipse-cdt.desktop >/dev/null <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Eclipse CDT
Name[ru]=Eclipse IDE (C/C++)
Comment=Eclipse IDE for C/C++ Developers
Exec=eclipse-cdt %F
Icon=/opt/eclipse-cdt/icon.xpm
Categories=Development;IDE;
Terminal=false
StartupNotify=true
StartupWMClass=Eclipse
EOF
  run_root update-desktop-database -q /usr/share/applications || true
  ok "Eclipse CDT (${rel}) установлен!"
}

install_from_release() {
  if ! command -v dpkg >/dev/null 2>&1 || ! command -v apt-get >/dev/null 2>&1; then
    err "Этот скрипт предназначен для Debian/Ubuntu-совместимых систем (apt/dpkg)."
    exit 1
  fi

  local arch
  arch=$(dpkg --print-architecture)
  if [ "$arch" != "amd64" ] && [ "$arch" != "arm64" ]; then
    err "Архитектура $arch не поддерживается."
    exit 1
  fi

  if ! command -v curl >/dev/null 2>&1; then
    info "Установка curl..."
    run_root apt-get update
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y curl ca-certificates
  fi

  local api_url="https://api.github.com/repos/${REPO_SLUG}/releases/latest"
  info "Поиск последнего релиза в ${REPO_SLUG} (${arch})..."

  local release_json deb_url sums_url
  release_json=$(curl -fsSL "$api_url" || true)

  deb_url=$(printf '%s\n' "$release_json" \
    | grep -oE '"browser_download_url": *"[^"]+"' \
    | cut -d'"' -f4 \
    | grep -E "_${arch}\.deb$" \
    | head -n1 || true)

  sums_url=$(printf '%s\n' "$release_json" \
    | grep -oE '"browser_download_url": *"[^"]+"' \
    | cut -d'"' -f4 \
    | grep -E 'SHA256SUMS\.txt$' \
    | head -n1 || true)

  if [ -z "$deb_url" ]; then
    warn "Готовый релиз не найден (или недоступен GitHub API). Переключаемся на прямую установку с eclipse.org..."
    install_direct
    return
  fi

  _CLEANUP_DIR=$(mktemp -d /tmp/eclipse-install.XXXXXX)
  local tmp_dir="$_CLEANUP_DIR"
  local deb_file="$tmp_dir/$(basename "$deb_url")"

  info "Скачивание $(basename "$deb_url")..."
  curl -fL --progress-bar "$deb_url" -o "$deb_file"

  if [ -n "$sums_url" ] && command -v sha256sum >/dev/null 2>&1; then
    info "Проверка контрольной суммы SHA256..."
    curl -fsSL "$sums_url" -o "$tmp_dir/SHA256SUMS.txt"
    (
      cd "$tmp_dir"
      grep "$(basename "$deb_file")" SHA256SUMS.txt | sha256sum -c -
    )
  fi

  info "Установка Eclipse CDT и инструментов C/C++ (gcc, g++, gdb, make)..."
  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$deb_file"

  ok "Eclipse CDT успешно установлен!"
  echo -e "Запуск из терминала: ${GREEN}eclipse-cdt${NC} (или ${GREEN}eclipse${NC}) или через меню приложений («Eclipse CDT»)."
}

main() {
  local mode="install"
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --direct)    mode="direct" ;;
      --uninstall) mode="uninstall" ;;
      -h|--help)   usage; exit 0 ;;
      *) err "Неизвестный аргумент: $1"; usage; exit 1 ;;
    esac
    shift
  done

  case "$mode" in
    uninstall) uninstall_eclipse ;;
    direct)    install_direct ;;
    install)   install_from_release ;;
  esac
}

main "$@"