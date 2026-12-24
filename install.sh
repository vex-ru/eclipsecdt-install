#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="vex-ru/eclipsecdt-install"
BASE_RELEASE_URL="https://download.eclipse.org/technology/epp/downloads/release"
INSTALL_DIR="/opt/eclipse-cdt"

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
Установщик Eclipse IDE for C/C++ Developers (без .deb, напрямую с eclipse.org)
Репозиторий: https://github.com/${REPO_SLUG}

Использование:
  bash install.sh [опции]

Опции:
  --release <YYYY-MM>   Установить конкретный релиз (например: 2026-12)
  --uninstall           Удалить Eclipse CDT из системы
  -h, --help            Показать эту справку
EOF
}

uninstall_eclipse() {
  info "Удаление Eclipse CDT..."
  run_root rm -rf "$INSTALL_DIR" \
    /usr/bin/eclipse-cdt \
    /usr/bin/eclipse \
    /usr/share/applications/eclipse-cdt.desktop \
    /usr/share/icons/hicolor/*/apps/eclipse-cdt.png \
    /usr/share/pixmaps/eclipse-cdt.xpm

  if command -v update-desktop-database >/dev/null 2>&1; then
    run_root update-desktop-database -q /usr/share/applications || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    run_root gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
  fi
  ok "Eclipse CDT полностью удалён."
}

install_deps() {
  local os_id=""
  if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    os_id="${ID,,}"
  fi

  info "Установка системных зависимостей (GTK3, gcc/g++, gdb, make)..."

  # 1. ALT Linux (использует apt-rpm, поэтому проверяем до Debian/Ubuntu)
  if [ "$os_id" = "altlinux" ] || { command -v apt-get >/dev/null 2>&1 && command -v rpm >/dev/null 2>&1; }; then
    run_root apt-get update
    run_root apt-get install -y \
      curl ca-certificates tar gzip \
      libgtk+3 libXtst libXrender libGL \
      gcc-c++ gdb make desktop-file-utils
    return
  fi

  # 2. Debian / Ubuntu / Zorin OS / Astra Linux / Linux Mint
  if command -v apt-get >/dev/null 2>&1 && command -v dpkg >/dev/null 2>&1; then
    run_root apt-get update
    local gtk_pkg="libgtk-3-0"
    if apt-cache show libgtk-3-0t64 >/dev/null 2>&1; then
      gtk_pkg="libgtk-3-0t64"
    fi

    local extra_pkgs=()
    if apt-cache show libwebkit2gtk-4.1-0 >/dev/null 2>&1; then
      extra_pkgs+=(libwebkit2gtk-4.1-0)
    elif apt-cache show libwebkit2gtk-4.0-37 >/dev/null 2>&1; then
      extra_pkgs+=(libwebkit2gtk-4.0-37)
    fi

    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
      curl ca-certificates tar gzip \
      "$gtk_pkg" libxtst6 libxrender1 libgl1 \
      build-essential gdb desktop-file-utils "${extra_pkgs[@]}"
    return
  fi

  # 3. Fedora / РЕД ОС / RHEL / Rocky / AlmaLinux
  if command -v dnf >/dev/null 2>&1; then
    local pkgs=(ca-certificates tar gzip gtk3 libXtst libXrender mesa-libGL gcc gcc-c++ gdb make desktop-file-utils)
    command -v curl >/dev/null 2>&1 || pkgs+=(curl)
    run_root dnf install -y "${pkgs[@]}"
    return
  fi

  # 4. Arch Linux / Manjaro / EndeavourOS
  if command -v pacman >/dev/null 2>&1; then
    run_root pacman -Sy --noconfirm --needed \
      curl ca-certificates tar gzip \
      gtk3 libxtst libxrender libglvnd \
      base-devel gdb desktop-file-utils
    return
  fi

  err "Не найден поддерживаемый пакетный менеджер (apt-get / dnf / pacman)."
  exit 1
}

detect_eclipse_arch() {
  local arch
  if command -v dpkg >/dev/null 2>&1; then
    arch=$(dpkg --print-architecture)
  else
    arch=$(uname -m)
  fi

  case "$arch" in
    amd64|x86_64)  echo "x86_64" ;;
    arm64|aarch64) echo "aarch64" ;;
    *)
      err "Неподдерживаемая архитектура: $arch (доступны: x86_64/amd64, aarch64/arm64)"
      exit 1
      ;;
  esac
}

resolve_latest_release() {
  local eclipse_arch="$1"
  local candidates rel=""

  candidates=$(curl -fsSL "${BASE_RELEASE_URL}/" \
    | grep -oE 'href="[0-9]{4}-[0-9]{2}/"' \
    | cut -d'"' -f2 | tr -d '/' | sort -ru || true)

  for c in $candidates; do
    if curl -fsI "${BASE_RELEASE_URL}/${c}/R/eclipse-cpp-${c}-R-linux-gtk-${eclipse_arch}.tar.gz.sha512" >/dev/null 2>&1; then
      rel="$c"
      break
    fi
  done

  if [ -z "$rel" ]; then
    rel="2026-12"
  fi
  echo "$rel"
}

install_eclipse() {
  local requested_rel="${1:-}"
  local eclipse_arch rel tar_name mirror_url direct_url sha_url

  eclipse_arch=$(detect_eclipse_arch)
  install_deps

  if [ -n "$requested_rel" ]; then
    rel="$requested_rel"
  else
    info "Поиск последнего стабильного релиза Eclipse CDT на eclipse.org..."
    rel=$(resolve_latest_release "$eclipse_arch")
  fi

  tar_name="eclipse-cpp-${rel}-R-linux-gtk-${eclipse_arch}.tar.gz"
  mirror_url="https://www.eclipse.org/downloads/download.php?file=/technology/epp/downloads/release/${rel}/R/${tar_name}&r=1"
  direct_url="${BASE_RELEASE_URL}/${rel}/R/${tar_name}"
  sha_url="${direct_url}.sha512"

  _CLEANUP_DIR=$(mktemp -d /tmp/eclipse-cdt.XXXXXX)
  local tmp_dir="$_CLEANUP_DIR"

  info "Скачивание ${tar_name} (релиз ${rel} R)..."
  curl -fL --progress-bar --retry 3 "$mirror_url" -o "$tmp_dir/$tar_name" \
    || curl -fL --progress-bar --retry 3 "$direct_url" -o "$tmp_dir/$tar_name"

  if curl -fsSL "$sha_url" -o "$tmp_dir/$tar_name.sha512"; then
    info "Проверка контрольной суммы SHA512..."
    local expected actual
    expected=$(awk '{print $1}' "$tmp_dir/$tar_name.sha512" | head -n1)
    actual=$(sha512sum "$tmp_dir/$tar_name" | awk '{print $1}')
    if [ "$expected" != "$actual" ]; then
      err "Контрольная сумма SHA512 не совпала! Ожидалось: $expected, получено: $actual"
      exit 1
    fi
    ok "SHA512 совпадает."
  else
    warn "Файл .sha512 недоступен, пропускаем проверку."
  fi

  info "Распаковка в ${INSTALL_DIR}..."
  run_root rm -rf "$INSTALL_DIR"
  run_root mkdir -p /opt
  run_root tar -xzf "$tmp_dir/$tar_name" -C /opt
  run_root mv /opt/eclipse "$INSTALL_DIR"

  info "Настройка команд запуска, иконок и ярлыка..."
  run_root tee /usr/bin/eclipse-cdt >/dev/null <<EOF
#!/usr/bin/env bash
exec ${INSTALL_DIR}/eclipse "\$@"
EOF
  run_root chmod 0755 /usr/bin/eclipse-cdt
  run_root ln -sf eclipse-cdt /usr/bin/eclipse

  local installed_icon=0
  for sz in 16 32 48 128 256; do
    local icon_src
    icon_src=$(find "$INSTALL_DIR" -name "eclipse${sz}.png" | head -n1 || true)
    if [ -n "$icon_src" ]; then
      run_root install -D -m 0644 "$icon_src" "/usr/share/icons/hicolor/${sz}x${sz}/apps/eclipse-cdt.png"
      installed_icon=1
    fi
  done

  if [ "$installed_icon" -eq 0 ] && [ -f "$INSTALL_DIR/icon.xpm" ]; then
    run_root install -D -m 0644 "$INSTALL_DIR/icon.xpm" /usr/share/pixmaps/eclipse-cdt.xpm
  fi

  run_root mkdir -p /usr/share/applications
  run_root tee /usr/share/applications/eclipse-cdt.desktop >/dev/null <<'EOF'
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

  if command -v update-desktop-database >/dev/null 2>&1; then
    run_root update-desktop-database -q /usr/share/applications || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    run_root gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
  fi

  ok "Eclipse CDT (${rel} R) успешно установлен в ${INSTALL_DIR}!"
  echo -e "Запуск из терминала: ${GREEN}eclipse-cdt${NC} (или ${GREEN}eclipse${NC}) или через меню приложений («Eclipse CDT»)."
}

main() {
  local mode="install"
  local release=""

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --release)
        shift
        release="${1:?Укажите версию после --release, например: 2026-12}"
        ;;
      --uninstall)
        mode="uninstall"
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        err "Неизвестный аргумент: $1"
        usage
        exit 1
        ;;
    esac
    shift
  done

  case "$mode" in
    uninstall) uninstall_eclipse ;;
    install)   install_eclipse "$release" ;;
  esac
}

main "$@"