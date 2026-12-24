# Eclipse CDT — установка в Linux одной командой

[![Test Install](https://github.com/vex-ru/eclipsecdt-install/actions/workflows/test-install.yml/badge.svg)](https://github.com/vex-ru/eclipsecdt-install/actions/workflows/test-install.yml)
[![Лицензия скрипта: MIT](https://img.shields.io/badge/%D0%A1%D0%BA%D1%80%D0%B8%D0%BF%D1%82-MIT-blue.svg)](LICENSE)
[![Лицензия Eclipse: EPL-2.0](https://img.shields.io/badge/Eclipse%20CDT-EPL--2.0-purple.svg)](https://www.eclipse.org/legal/epl-2.0/)
![Поддержка](https://img.shields.io/badge/OS-Ubuntu%20%7C%20Zorin%20OS%20%7C%20Astra%20Linux%20%7C%20Fedora%20%7C%20ALT%20%7C%20Arch-brightgreen)

Простая установка **Eclipse IDE for C/C++ Developers** одной командой напрямую из официального архива [`eclipse.org`](https://www.eclipse.org/downloads/packages/) — без сборки `.deb`-пакетов и без ручной настройки Java.

> ⚡️ **Установите Eclipse CDT одной командой в терминале Linux:**
> ```bash
> curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash
> ```

---

## ✨ Что делает скрипт

1. Определяет ваш дистрибутив и устанавливает системные библиотеки GTK3, а также компиляторы и отладчик (`gcc`, `g++`, `make`, `gdb`).
2. Находит последний стабильный `R`-релиз **Eclipse CDT** на `download.eclipse.org` и проверяет контрольную сумму **`SHA512`**.
3. Распаковывает среду в `/opt/eclipse-cdt` (Java JustJ JRE уже в комплекте).
4. Создаёт команды `eclipse-cdt` и `eclipse`, устанавливает иконку и ярлык в меню приложений.

---

## 🐧 Поддерживаемые дистрибутивы и репозитории

| Семейство / Пакетный менеджер | Дистрибутивы | Автотест в CI |
|---|---|---|
| **APT (deb)** | **Ubuntu** 22.04 / 24.04 / 26.04, **Zorin OS** 17 / 18, **Astra Linux** 1.7 / 1.8, Debian, Linux Mint | ✅ Тестируется в Docker |
| **DNF (rpm)** | **Fedora**, РЕД ОС, Rocky / AlmaLinux | ✅ Тестируется в Docker |
| **APT-RPM** | **ALT Linux** (Альт Образование / Рабочая станция) | ⚙️ Поддерживается |
| **Pacman** | **Arch Linux**, Manjaro, EndeavourOS | ⚙️ Поддерживается |

---

## 📦 Установка, запуск и удаление

### Установка последней версии
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash
```

### Установка конкретной версии (например `2026-12`)
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash -s -- --release 2026-12
```

### Запуск
- Из меню приложений: **«Eclipse CDT»** / **«Eclipse IDE (C/C++)»**
- Из терминала:
  ```bash
  eclipse-cdt
  ```

### Полное удаление
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/eclipsecdt-install/main/install.sh | bash -s -- --uninstall
```

---

## 🔧 Устранение неполадок

### Проблемы с отображением меню в Wayland
При графических артефактах под Wayland запустите Eclipse в режиме XWayland:
```bash
GDK_BACKEND=x11 eclipse-cdt
```

---

## 📜 Лицензия

- **Eclipse IDE / CDT**: [Eclipse Public License 2.0 (EPL-2.0)](https://www.eclipse.org/legal/epl-2.0/).
- **Скрипт установки**: [MIT](LICENSE).
