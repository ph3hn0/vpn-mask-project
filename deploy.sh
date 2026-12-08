#!/usr/bin/env bash
# Полное развертывание XRay Reality на чистом VPS (Ubuntu/Debian)
# Запуск: curl -fsSL <raw_url> | bash
# Или: wget -O deploy.sh <raw_url> && bash deploy.sh

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log() { echo -e "${BLUE}[DEPLOY]${NC} $*"; }
ok()  { echo -e "${GREEN}[OK]${NC} $*"; }
warn(){ echo -e "${YELLOW}[WARN]${NC} $*"; }
err() { echo -e "${RED}[ERR]${NC} $*"; exit 1; }

# Проверка root
[[ $EUID -eq 0 ]] || err "Запустите от root: sudo bash deploy.sh"

# Определение ОС
. /etc/os-release
log "OS: $PRETTY_NAME"

# 1. Обновление и базовые пакеты
log "Установка зависимостей..."
apt update && apt install -y curl wget jq qrencode dnsutils net-tools iproute2 openssl ufw

# 2. Установка XRay
log "Установка XRay..."
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" || err "XRay install failed"
ok "XRay установлен"

# 3. Включение BBR
log "Включение BBR..."
echo "net.core.default_qdisc=fq" >> /etc/sysctl.conf
echo "net.ipv4.tcp_congestion_control=bbr" >> /etc/sysctl.conf
sysctl -p >/dev/null
ok "BBR включён"

# 4. Файрвол — открыть 443 (TCP) и 22 (SSH)
log "Настройка UFW..."
ufw --force enable
ufw allow 22/tcp comment "SSH"
ufw allow 443/tcp comment "XRay Reality"
ufw reload
ok "UFW настроен (22, 443 открыты)"

# 5. Генерация конфига через наш скрипт
log "Генерация конфигурации Reality..."
cd /root
if [[ ! -f generate-config.sh ]]; then
    # Скачиваем генератор если нет локально
    curl -fsSL -o generate-config.sh https://raw.githubusercontent.com/<YOUR_REPO>/main/generate-config.sh
    chmod +x generate-config.sh
fi

# Неинтерактивный режим: используем www.google.com как дефолт
export DEST_DOMAIN="www.google.com"
export NON_INTERACTIVE=1

# Запуск генератора (модифицированный для неинтерактивки)
UUID=$(xray uuid)
KEY_PAIR=$(xray x25519)
PRIVATE_KEY=$(echo "$KEY_PAIR" | awk '/Private key:/ {print $3}')
PUBLIC_KEY=$(echo "$KEY_PAIR" | awk '/Public key:/ {print $3}')
SHORT_ID_1=$(openssl rand -hex 4)
SHORT_ID_2=$(openssl rand -hex 4)
SHORT_ID_3=$(openssl rand -hex 4)
SHORT_ID_4=$(openssl rand -hex 4)

SERVER_IP=$(curl -s -4 ifconfig.me || curl -s -4 icanhazip.com)

# Рендерим конфиг
sed \
    -e "s/{{UUID}}/$UUID/g" \
    -e "s/{{DEST_DOMAIN}}/www.google.com/g" \
    -e "s/{{PRIVATE_KEY}}/$PRIVATE_KEY/g" \
    -e "s/{{SHORT_ID_1}}/$SHORT_ID_1/g" \
    -e "s/{{SHORT_ID_2}}/$SHORT_ID_2/g" \
    -e "s/{{SHORT_ID_3}}/$SHORT_ID_3/g" \
    -e "s/{{SHORT_ID_4}}/$SHORT_ID_4/g" \
    config.json.template > /usr/local/etc/xray/config.json 2>/dev/null || {
    # Если нет шаблона — создаём напрямую
    cat > /usr/local/etc/xray/config.json <<EOF
{
  "log": {"loglevel": "warning", "access": "/var/log/xray/access.log", "error": "/var/log/xray/error.log"},
  "inbounds": [{
    "port": 443,
    "protocol": "vless",
    "settings": {
      "clients": [{"id": "$UUID", "flow": "xtls-rprx-vision", "email": "main@www.google.com"}],
      "decryption": "none"
    },
    "streamSettings": {
      "network": "tcp",
      "security": "reality",
      "realitySettings": {
        "show": false,
        "dest": "www.google.com:443",
        "xver": 0,
        "serverNames": ["www.google.com", "google.com"],
        "privateKey": "$PRIVATE_KEY",
        "shortIds": ["$SHORT_ID_1", "$SHORT_ID_2", "$SHORT_ID_3", "$SHORT_ID_4"]
      },
      "tcpSettings": {"acceptProxyProtocol": false, "header": {"type": "none"}}
    },
    "sniffing": {"enabled": true, "destOverride": ["http", "tls", "quic"], "routeOnly": false}
  }],
  "outbounds": [{"protocol": "freedom", "tag": "direct"}, {"protocol": "blackhole", "tag": "block"}],
  "routing": {"rules": [{"type": "field", "ip": ["geoip:private"], "outboundTag": "block"}]}
}
EOF
}
ok "Конфиг записан в /usr/local/etc/xray/config.json"

# 6. Запуск XRay
log "Запуск XRay..."
systemctl daemon-reload
systemctl enable xray
systemctl restart xray
sleep 2

if systemctl is-active --quiet xray; then
    ok "XRay запущен и добавлен в автозагрузку"
else
    err "XRay не запустился. Логи: journalctl -u xray -f"
fi

# 7. Вывод клиентской ссылки
LINK="vless://${UUID}@${SERVER_IP}:443?security=reality&sni=www.google.com&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SHORT_ID_1}&type=tcp&flow=xtls-rprx-vision&encryption=none#VPS-NL-Reality"

echo
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    🎉 ГОТОВО!                                ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo
echo "📋 КЛИЕНТСКАЯ ССЫЛКА (скопируйте полностью):"
echo "$LINK"
echo
echo "📱 QR-КОД (отсканируйте в v2rayNG / Shadowrocket / NekoBox):"
qrencode -t ANSIUTF8 "$LINK"
echo
echo "🔑 ПАРАМЕТРЫ ДЛЯ РУЧНОГО ВВОДА:"
echo "  Address:      $SERVER_IP"
echo "  Port:         443"
echo "  UUID:         $UUID"
echo "  Flow:         xtls-rprx-vision"
echo "  Network:      tcp"
echo "  Security:     reality"
echo "  SNI:          www.google.com"
echo "  Public Key:   $PUBLIC_KEY"
echo "  Short ID:     $SHORT_ID_1"
echo "  Fingerprint:  chrome"
echo "  ALPN:         h2, http/1.1"
echo
echo "📁 Файлы:"
echo "  Конфиг сервера: /usr/local/etc/xray/config.json"
echo "  Логи:           journalctl -u xray -f"
echo
echo "🔄 СМЕНА ДОМЕНА (если заблокируют):"
echo "  wget -O rotate-dest.sh https://raw.githubusercontent.com/<YOUR_REPO>/main/utils/rotate-dest.sh"
echo "  bash rotate-dest.sh"
echo
echo "✅ Готово! Импортируйте ссылку/QR в клиент и пользуйтесь."