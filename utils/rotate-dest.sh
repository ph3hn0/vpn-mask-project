#!/usr/bin/env bash
# Ротация декоративного домена (dest) для Reality
# Используйте если текущий домен попал в блокировку

set -euo pipefail

CONFIG_PATH="${1:-/usr/local/etc/xray/config.json}"
BACKUP_PATH="${CONFIG_PATH}.bak.$(date +%Y%m%d_%H%M%S)"

# Список резервных доменов (популярные, с валидными сертификатами)
DEST_DOMAINS=(
    "www.google.com"
    "cloudflare.com"
    "www.microsoft.com"
    "github.com"
    "www.bing.com"
    "cdn.jsdelivr.net"
    "www.cloudflare.com"
    "www.apple.com"
    "www.youtube.com"
    "www.netflix.com"
    "www.spotify.com"
    "www.adobe.com"
)

echo "=== Ротация декоративного домена Reality ==="
echo "Текущий конфиг: $CONFIG_PATH"
echo

# Бэкап
cp "$CONFIG_PATH" "$BACKUP_PATH"
echo "✅ Бэкап создан: $BACKUP_PATH"

# Текущий домен
CURRENT_DEST=$(jq -r '.inbounds[0].streamSettings.realitySettings.dest' "$CONFIG_PATH" | cut -d: -f1)
echo "Текущий dest: $CURRENT_DEST"
echo

# Выбор нового домена
echo "Доступные домены для ротации:"
for i in "${!DEST_DOMAINS[@]}"; do
    domain="${DEST_DOMAINS[i]}"
    marker=""
    [[ "$domain" == "$CURRENT_DEST" ]] && marker=" ← ТЕКУЩИЙ"
    printf "  %2d) %s%s\n" $((i+1)) "$domain" "$marker"
done
echo "  99) Ввести свой домен"
echo

read -rp "Выберите новый домен [1-99]: " choice

if [[ "$choice" == "99" ]]; then
    read -rp "Введите домен: " NEW_DEST
else
    NEW_DEST="${DEST_DOMAINS[$((choice-1))]}"
fi

[[ -z "$NEW_DEST" ]] && { echo "❌ Домен не выбран"; exit 1; }

echo "Новый dest: $NEW_DEST"

# Проверка доступности
echo "Проверка $NEW_DEST:443..."
if timeout 5 openssl s_client -connect "$NEW_DEST:443" -servername "$NEW_DEST" </dev/null 2>/dev/null | grep -q "Verify return code: 0"; then
    echo "✅ TLS OK"
else
    echo "⚠️  TLS проверка не прошла, но продолжаем (Reality может работать)"
fi

# Обновление конфига
echo "Обновление конфига..."
jq --arg dest "$NEW_DEST:443" \
   --argjson serverNames "[\"$NEW_DEST\", \"www.$NEW_DEST\"]" \
   '.inbounds[0].streamSettings.realitySettings.dest = $dest |
    .inbounds[0].streamSettings.realitySettings.serverNames = $serverNames' \
   "$CONFIG_PATH" > "${CONFIG_PATH}.tmp" && mv "${CONFIG_PATH}.tmp" "$CONFIG_PATH"

echo "✅ Конфиг обновлен"

# Перезапуск xray
echo "Перезапуск xray..."
if systemctl is-active --quiet xray; then
    systemctl restart xray
    sleep 2
    if systemctl is-active --quiet xray; then
        echo "✅ xray перезапущен успешно"
    else
        echo "❌ Ошибка запуска xray, откат..."
        mv "$BACKUP_PATH" "$CONFIG_PATH"
        systemctl restart xray
        exit 1
    fi
else
    echo "⚠️ xray не был активен, запустите вручную: sudo systemctl start xray"
fi

echo
echo "=== ГОТОВО ==="
echo "Новый dest: $NEW_DEST"
echo "Обновите клиент: смените SNI на $NEW_DEST в настройках подключения"
echo "(Short ID и Public Key остались теми же)"