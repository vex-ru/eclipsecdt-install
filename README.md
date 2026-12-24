# Eclipse CDT — установка в Linux одной командой

[![Package & Test](https://github.com/vex-ru/eclipsecdt-install/actions/workflows/build-release.yml/badge.svg)](https://github.com/vex-ru/eclipsecdt-install/actions/workflows/build-release.yml)
[![GitHub Release](https://img.shields.io/github/v/release/vex-ru/eclipsecdt-install?label=%D0%A0%D0%B5%D0%BB%D0%B8%D0%B7)](https://github.com/vex-ru/eclipsecdt-install/releases/latest)
[![Лицензия скриптов: MIT](https://img.shields.io/badge/%D0%A1%D0%BA%D1%80%D0%B8%D0%BF%D1%82%D1%8B-MIT-blue.svg)](LICENSE)
[![Лицензия Eclipse: EPL-2.0](https://img.shields.io/badge/Eclipse%20CDT-EPL--2.0-purple.svg)](https://www.eclipse.org/legal/epl-2.0/)
![Совместимость](https://img.shields.io/badge/OS-Ubuntu%2022%20%7C%2024%20%7C%2026%20%7C%20Zorin%20OS%20%7C%20Astra%20Linux-brightgreen)

**Eclipse CDT Install** — автоматическая упаковка официального релиза [**Eclipse IDE for C/C++ Developers**](https://www.eclipse.org/downloads/packages/) в `.deb`-пакет и установка одной командой со всеми нужными инструментами разработки.

> ⚡️ **Установите Eclipse CDT одной командой в терминале Linux:**
> ```bash
> curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash
> ```

---

## ✨ Что входит в установку

- ✅ **Официальный релиз с сайта `eclipse.org`**: без перекомпиляции и сторонних сборок, с проверкой `SHA512`.
- ✅ **Java уже в комплекте (JustJ JRE)**: не нужно отдельно искать и настраивать JDK — среда запускается сразу после установки.
- ✅ **Готовый C/C++ тулчейн**: при установке автоматически подтягиваются `gcc`, `g++`, `make` (`build-essential`) и отладчик `gdb`.
- ✅ **Интеграция с системой**: иконка и ярлык в меню приложений, команды `eclipse-cdt` / `eclipse` в терминале, чистое удаление через `apt`.

---

## 🐧 Поддерживаемые операционные системы

| Дистрибутив | Версии | Архитектура | Статус в CI |
|---|---|---|---|
| **Ubuntu** | 22.04 LTS, 24.04 LTS, 26.04 LTS | `amd64`, `arm64` | ✅ Автотест в Docker |
| **Zorin OS** | 17, 18 | `amd64` | ✅ Совместим (база Ubuntu 22/24) |
| **Astra Linux** | 1.7 (Debian 10), 1.8 (Debian 12) | `amd64`, `arm64` | ✅ Автотест в Docker |
| **Debian / Linux Mint / Pop!_OS** | Debian 10–12, Mint 21–22 | `amd64`, `arm64` | ✅ Поддерживается |

---

## 📦 Установка, запуск и удаление

### Способ 1: Установка одной командой (рекомендуется)

```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash
```

Прямая установка с `download.eclipse.org` (минуя GitHub Releases):
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash -s -- --direct
```

### Способ 2: Ручная установка `.deb`-пакета

1. Скачайте `eclipse-cdt_*_amd64.deb` (или `arm64.deb`) из раздела [Releases](https://github.com/vex-ru/eclipsecdt-install/releases/latest).
2. Установите через `apt`:
   ```bash
   sudo apt update
   sudo apt install ./eclipse-cdt_*.deb
   ```

### Запуск

Из меню приложений («Eclipse CDT» / «Eclipse IDE (C/C++)») или в терминале:
```bash
eclipse-cdt
```

### Удаление

```bash
sudo apt remove eclipse-cdt
```
Или одной командой:
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash -s -- --uninstall
```

---

## 🔧 Устранение неполадок

### Проблемы с отображением окон / меню в Wayland
Если на сессии Wayland наблюдаются артефакты всплывающих окон, запустите Eclipse через XWayland:
```bash
GDK_BACKEND=x11 eclipse-cdt
```

### Дополнительные инструменты (опционально)
Для проектов с CMake или Clang вы можете доустановить их командой:
```bash
sudo apt install cmake clang
```

---

## 📜 Лицензия

- **Eclipse IDE / CDT**: [Eclipse Public License 2.0 (EPL-2.0)](https://www.eclipse.org/legal/epl-2.0/).
- **Скрипты упаковки и установки**: [MIT](LICENSE).
