#!/usr/bin/env bash
# ============================================================
#  proxy_toggle.sh — System HTTP/HTTPS/SOCKS proxy toggle
#  Reads/writes macOS networksetup for active Wi-Fi interface
#  Usage: proxy_toggle.sh [on|off|status|toggle]
# ============================================================

# ---- НАСТРОЙКИ (измени под свой прокси) --------------------
PROXY_HOST="127.0.0.1"
PROXY_PORT="8080"
SOCKS_HOST="127.0.0.1"
SOCKS_PORT="1080"
# ------------------------------------------------------------

# Определяем первый активный сетевой сервис (Wi-Fi или Ethernet)
# Алгоритм:
#   1. route get default → BSD-имя интерфейса (en0, en1, ...)
#   2. networksetup -listnetworkserviceorder → BSD-имя → Display Name
get_active_service() {
    # Получаем BSD-имя интерфейса с дефолтным маршрутом
    local iface
    iface=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
    [[ -z "$iface" ]] && iface=$(route -n get 0.0.0.0 2>/dev/null | awk '/interface:/{print $2}')

    if [[ -z "$iface" ]]; then
        echo "ERROR: no default route found" >&2
        return 1
    fi

    # Ищем Display Name сервиса по BSD-имени в listnetworkserviceorder
    networksetup -listnetworkserviceorder 2>/dev/null \
        | awk -v dev="$iface" '
            /^\([0-9]+\)/ { name=$0; gsub(/^\([0-9]+\) /,"",name) }
            $0 ~ "Device: "dev")" { print name; exit }
        '
}

SERVICE=$(get_active_service)

if [[ -z "$SERVICE" ]]; then
    echo "ERROR: active network service not found" >&2
    exit 1
fi

# ---- Статус ------------------------------------------------
proxy_status() {
    local http https socks
    http=$(networksetup -getwebproxy "$SERVICE" 2>/dev/null | awk '/^Enabled:/{print $2}')
    https=$(networksetup -getsecurewebproxy "$SERVICE" 2>/dev/null | awk '/^Enabled:/{print $2}')
    socks=$(networksetup -getsocksfirewallproxy "$SERVICE" 2>/dev/null | awk '/^Enabled:/{print $2}')
    echo "Service      : $SERVICE"
    echo "HTTP         : $http"
    echo "HTTPS (Secure): $https"
    echo "SOCKS5       : $socks"
}

# ---- Включить ----------------------------------------------
proxy_on() {
    networksetup -setwebproxy         "$SERVICE" "$PROXY_HOST" "$PROXY_PORT"
    networksetup -setsecurewebproxy   "$SERVICE" "$PROXY_HOST" "$PROXY_PORT"
    networksetup -setsocksfirewallproxy "$SERVICE" "$SOCKS_HOST" "$SOCKS_PORT"
    networksetup -setwebproxystate         "$SERVICE" on
    networksetup -setsecurewebproxystate   "$SERVICE" on
    networksetup -setsocksfirewallproxystate "$SERVICE" on
    echo "Proxy ON  ($PROXY_HOST:$PROXY_PORT)"
}

# ---- Выключить ---------------------------------------------
proxy_off() {
    networksetup -setwebproxystate         "$SERVICE" off
    networksetup -setsecurewebproxystate   "$SERVICE" off
    networksetup -setsocksfirewallproxystate "$SERVICE" off
    echo "Proxy OFF"
}

# ---- Переключить -------------------------------------------
proxy_any_on() {
    local http https socks
    http=$(networksetup -getwebproxy "$SERVICE" 2>/dev/null | awk '/^Enabled:/{print $2}')
    https=$(networksetup -getsecurewebproxy "$SERVICE" 2>/dev/null | awk '/^Enabled:/{print $2}')
    socks=$(networksetup -getsocksfirewallproxy "$SERVICE" 2>/dev/null | awk '/^Enabled:/{print $2}')
    [[ "$http" == "Yes" || "$https" == "Yes" || "$socks" == "Yes" ]]
}

proxy_toggle() {
    if proxy_any_on; then
        proxy_off
    else
        proxy_on
    fi
}

# ---- Диспетчер аргументов ----------------------------------
case "${1:-toggle}" in
    on)     proxy_on     ;;
    off)    proxy_off    ;;
    status) proxy_status ;;
    toggle) proxy_toggle ;;
    *)
        echo "Usage: $0 [on|off|status|toggle]"
        exit 1
        ;;
esac
