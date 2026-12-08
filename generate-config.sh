#!/usr/bin/env bash
# Генератор конфигурации XRay VLESS + Reality
# Запуск: ./generate-config.sh

set -euo pipefail

# Цвета
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info()  { echo -e "${BLUE}[INFO]${NC} $*"; }
log_ok()    { echo -e "${GREEN}[OK]${NC} $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_err()   { echo -e "${RED}[ERR]${NC} $*"; }

# Проверка зависимостей
check_deps() {
    local missing=()
    for cmd in xray openssl jq curl dig; do
        if ! command -v "$cmd" &>/dev/null; then
            missing+=("$cmd")
        fi
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        log_err "Отсутствуют зависимости: ${missing[*]}"
        log_info "Установите: sudo apt update && sudo apt install -y xray openssl jq curl dnsutils"
        exit 1
    fi
}

# Выбор декоративного домена
choose_dest_domain() {
    local domains=(
        "www.google.com"
        "cloudflare.com"
        "www.microsoft.com"
        "github.com"
        "www.bing.com"
        "cdn.jsdelivr.net"
        "www.cloudflare.com"
        "www.apple.com"
    )

    echo
    log_info "Выберите декоративный домен (dest) для Reality:"
    echo "  Это домен, под который будет маскироваться ваш трафик."
    echo "  Лучше выбирать популярный домен, который реально посещаете."
    echo

    for i in "${!domains[@]}"; do
        printf "  %d) %s\n" $((i+1)) "${domains[i]}"
    done
    echo "  9) Ввести свой домен"

    local choice
    while true; do
        read -rp "Ваш выбор [1-9]: " choice
        if [[ "$choice" =~ ^[1-8]$ ]]; then
            DEST_DOMAIN="${domains[$((choice-1))]}"
            break
        elif [[ "$choice" == "9" ]]; then
            read -rp "Введите домен (например, example.com): " DEST_DOMAIN
            [[ -n "$DEST_DOMAIN" ]] && break
        else
            log_warn "Неверный ввод, попробуйте снова"
        fi
    done

    log_ok "Выбран домен: $DEST_DOMAIN"
}

# Проверка доступности домена
check_dest() {
    log_info "Проверка доступности $DEST_DOMAIN:443..."

    # DNS резолвинг
    if ! dig +short "$DEST_DOMAIN" A | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'; then
        log_warn "DNS не резолвит $DEST_DOMAIN, но продолжаем..."
    fi

    # TLS handshake тест
    if timeout 5 openssl s_client -connect "$DEST_DOMAIN:443" -servername "$DEST_DOMAIN" </dev/null 2>/dev/null | grep -q "Verify return code: 0"; then
        log_ok "TLS handshake успешен, сертификат валиден"
    else
        log_warn "TLS handshake не прошёл проверку, но Reality может работать"
    fi
}

# Генерация UUID
generate_uuid() {
    UUID=$(xray uuid)
    log_ok "UUID: $UUID"
}

# Генерация ключей Reality
generate_reality_keys() {
    log_info "Генерация ключей Reality..."
    local key_pair
    key_pair=$(xray x25519)
    PRIVATE_KEY=$(echo "$key_pair" | grep "Private key:" | awk '{print $3}')
    PUBLIC_KEY=$(echo "$key_pair" | grep "Public key:" | awk '{print $3}')

    if [[ -z "$PRIVATE_KEY" || -z "$PUBLIC_KEY" ]]; then
        log_err "Не удалось сгенерировать ключи"
        exit 1
    fi
    log_ok "Private Key: $PRIVATE_KEY"
    log_ok "Public Key:  $PUBLIC_KEY"
}

# Генерация Short IDs
generate_short_ids() {
    SHORT_ID_1=$(openssl rand -hex 4)
    SHORT_ID_2=$(openssl rand -hex 4)
    SHORT_ID_3=$(openssl rand -hex 4)
    SHORT_ID_4=$(openssl rand -hex 4)
    log_ok "Short IDs: $SHORT_ID_1, $SHORT_ID_2, $SHORT_ID_3, $SHORT_ID_4"
}

# Рендеринг конфига
render_config() {
    log_info "Рендеринг config.json..."

    sed \
        -e "s/{{UUID}}/$UUID/g" \
        -e "s/{{DEST_DOMAIN}}/$DEST_DOMAIN/g" \
        -e "s/{{PRIVATE_KEY}}/$PRIVATE_KEY/g" \
        -e "s/{{SHORT_ID_1}}/$SHORT_ID_1/g" \
        -e "s/{{SHORT_ID_2}}/$SHORT_ID_2/g" \
        -e "s/{{SHORT_ID_3}}/$SHORT_ID_3/g" \
        -e "s/{{SHORT_ID_4}}/$SHORT_ID_4/g" \
        config.json.template > config.json

    log_ok "config.json создан"
}

# Генерация клиентской ссылки и QR
generate_client_link() {
    local server_ip
    server_ip=$(curl -s -4 ifconfig.me || curl -s -4 icanhazip.com || echo "YOUR_SERVER_IP")

    # VLESS URL
    local link="vless://${UUID}@${server_ip}:443?security=reality&sni=${DEST_DOMAIN}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SHORT_ID_1}&type=tcp&flow=xtls-rprx-vision&encryption=none#VPS-NL-Reality"

    echo
    log_ok "=== КЛИЕНТСКАЯ ССЫЛКА ==="
    echo "$link"
    echo

    # QR-код в терминале (если есть qrencode)
    if command -v qrencode &>/dev/null; then
        echo "QR-код:"
        qrencode -t ANSIUTF8 "$link"
    else
        log_info "Для QR-кода установите qrencode: sudo apt install qrencode"
    fi

    # Сохраняем клиентский конфиг
    cat > client-config.json <<EOF
{
  "vless_link": "$link",
  "server": "$server_ip",
  "port": 443,
  "uuid": "$UUID",
  "dest_domain": "$DEST_DOMAIN",
  "public_key": "$PUBLIC_KEY",
  "short_id": "$SHORT_ID_1",
  "flow": "xtls-rprx-vision",
  "security": "reality",
  "network": "tcp",
  "sni": "$DEST_DOMAIN",
  "fp": "chrome"
}
EOF

    log_ok "client-config.json сохранён"
}

# Проверка порта 443
check_port_443() {
    log_info "Проверка порта 443 на сервере..."
    if ss -tlnp 2>/dev/null | grep -q ':443 '; then
        log_warn "Порт 443 уже занят:"
        ss -tlnp | grep ':443 '
        log_warn "Остановите занимающий процесс или используйте другой порт"
    else
        log_ok "Порт 443 свободен"
    fi
}

# Основная функция
main() {
    echo "╔══════════════════════════════════════════════════════════╗"
    echo "║     XRay VLESS + Reality Config Generator                ║"
    echo "║     Для VPS в Нидерландах (IP: 93.113.171.19)            ║"
    echo "╚══════════════════════════════════════════════════════════╝"

    check_deps
    choose_dest_domain
    check_dest
    generate_uuid
    generate_reality_keys
    generate_short_ids
    render_config
    check_port_443
    generate_client_link

    echo
    log_ok "=== ГОТОВО ==="
    echo
    echo "Следующие шаги на VPS:"
    echo "  1. sudo cp config.json /usr/local/etc/xray/config.json"
    echo "  2. sudo systemctl restart xray"
    echo "  3. sudo systemctl enable xray"
    echo "  4. sudo journalctl -u xray -f  # проверка логов"
    echo
    echo "Импортируйте ссылку или QR-код в клиент (v2rayNG, Shadowrocket, NekoBox и др.)"
}

main "$@"