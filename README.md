# ProxyToggle — macOS Menu Bar App

Переключатель системного прокси (HTTP/HTTPS/SOCKS5) для Wi-Fi и Ethernet.  
По умолчанию: HTTP/HTTPS — `127.0.0.1:8080`, SOCKS5 — `127.0.0.1:1080` (как в `ProxyToggle.swift` и `proxy_toggle.sh`).

## Установка (один раз)

```bash
# 1. Перейди в каталог репозитория (или распакованного архива)
cd proxytoggle_v2

# 2. Запусти сборщик
bash build_app.sh
```

Скрипт скомпилирует универсальный бинарь (arm64 + x86_64),  
соберёт `.app` и установит в `/Applications/ProxyToggle.app`.

**Требует:** Xcode Command Line Tools  
```bash
xcode-select --install
```

## Запуск

```bash
open /Applications/ProxyToggle.app
```

Или двойной клик в `/Applications`.

## Автозапуск

После `build_app.sh` приложение регистрируется как **LaunchAgent** (`~/Library/LaunchAgents/ru.ekspl0it.ProxyToggle.plist`) и подхватывается при входе в систему.

Дополнительно можно добавить вручную: **Системные настройки → Основные → Объекты входа → +** → `ProxyToggle.app`.

## Смена прокси-сервера

Открой `ProxyToggle.swift`, найди строки:

```swift
let PROXY_HOST = "127.0.0.1"
let PROXY_PORT = "8080"
let SOCKS_HOST = "127.0.0.1"
let SOCKS_PORT = "1080"
```

В `proxy_toggle.sh` те же константы — в начале файла; для CLI достаточно править скрипт, пересборка `.app` не нужна.

Для приложения из меню: измени значения в `ProxyToggle.swift` и снова запусти `bash build_app.sh`.

## CLI без GUI

```bash
bash proxy_toggle.sh toggle   # переключить
bash proxy_toggle.sh status   # текущий статус
bash proxy_toggle.sh on    # или: off
```

## Удаление

```bash
rm -rf /Applications/ProxyToggle.app
```
