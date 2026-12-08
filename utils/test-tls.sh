#!/usr/bin/env bash
# Тест TLS-фингерпринта — проверяем, как DPI видит наш трафик

set -euo pipefail

SERVER_IP="${1:-93.113.171.19}"
DEST_DOMAIN="${2:-www.google.com}"

echo "=== Анализ TLS-фингерпринта (как видит DPI) ==="
echo "Сервер: $SERVER_IP:443"
echo "SNI:    $DEST_DOMAIN"
echo

# 1. Полный TLS handshake дамп
echo "1. Полный ClientHello (как отправляет xray Reality):"
echo "   (xray использует uTLS с фейковым Chrome fingerprint)"
echo

# 2. Проверка через openssl (эталонный браузерный handshake)
echo "2. Эталонный handshake (openssl - браузер):"
timeout 10 openssl s_client -connect "$SERVER_IP:443" -servername "$DEST_DOMAIN" -tls1_3 </dev/null 2>&1 | grep -A2 -B2 -i "cipher\|protocol\|version\|verify" | head -30

echo
echo "3. Проверка JA3 фингерпринта (если есть tlsfingerprint.io):"
echo "   Можно проверить на: https://tlsfingerprint.io/"
echo "   Введите: $SERVER_IP:443 с SNI $DEST_DOMAIN"

# 4. Сравнение с реальным доменом
echo
echo "4. Сравнение с реальным $DEST_DOMAIN:"
REAL_IP=$(dig +short "$DEST_DOMAIN" A | head -1)
if [[ -n "$REAL_IP" ]]; then
    echo "   Реальный IP $DEST_DOMAIN: $REAL_IP"
    echo "   Тестируем реальный домен для сравнения..."
    timeout 10 openssl s_client -connect "$REAL_IP:443" -servername "$DEST_DOMAIN" </dev/null 2>&1 | grep -E "Protocol|Cipher|Verify" | head -5
else
    echo "   Не удалось резолвить $DEST_DOMAIN"
fi

echo
echo "=== Интерпретация ==="
echo "✅ Если Protocol: TLSv1.3 и Cipher: TLS_AES_256_GCM_SHA384 (или CHACHA20) — отлично"
echo "✅ Verify return code: 0 — сертификат валиден (Reality использует настоящий)"
echo "⚠️  Если handshake отличается от реального домена — DPI может детектировать"
echo
echo "Reality (uTLS) имитирует Chrome 120+ — это лучшее маскирование на данный момент"