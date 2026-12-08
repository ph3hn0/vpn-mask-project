#!/usr/bin/env bash
# Проверка доступности порта 443 и TLS-маскировки

set -euo pipefail

SERVER_IP="${1:-93.113.171.19}"
DEST_DOMAIN="${2:-www.google.com}"

echo "=== Проверка порта 443 на $SERVER_IP ==="
echo

# 1. TCP порт
echo "1. TCP соединение на порт 443:"
if timeout 5 bash -c "cat < /dev/null > /dev/tcp/$SERVER_IP/443" 2>/dev/null; then
    echo "   ✅ Порт 443 открыт"
else
    echo "   ❌ Порт 443 НЕДОСТУПЕН (файрвол, не запущен xray, другой процесс)"
fi

# 2. TLS handshake
echo
echo "2. TLS handshake (SNI: $DEST_DOMAIN):"
if timeout 10 openssl s_client -connect "$SERVER_IP:443" -servername "$DEST_DOMAIN" </dev/null 2>/dev/null | grep -q "Verify return code: 0"; then
    echo "   ✅ TLS handshake успешен, сертификат валиден"
else
    echo "   ❌ TLS handshake провален"
    echo "   Детали:"
    timeout 10 openssl s_client -connect "$SERVER_IP:443" -servername "$DEST_DOMAIN" </dev/null 2>&1 | tail -20
fi

# 3. Проверка Reality (попытка подключения как клиент)
echo
echo "3. Проверка Reality (требует настроенный клиент):"
echo "   Используйте клиент (v2rayNG/Shadowrocket) для полной проверки"
echo "   Или запустите: xray run -config /path/to/client-config.json -test"

# 4. Проверка с локального хоста (если запускаем на самом VPS)
if [[ "$SERVER_IP" == "127.0.0.1" || "$SERVER_IP" == "localhost" ]]; then
    echo
    echo "4. Локальная проверка процесса xray:"
    if systemctl is-active --quiet xray; then
        echo "   ✅ xray активен"
        ss -tlnp | grep ':443 ' | head -3
    else
        echo "   ❌ xray не запущен"
        echo "   Запустите: sudo systemctl start xray"
    fi
fi