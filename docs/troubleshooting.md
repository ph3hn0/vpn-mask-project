# Troubleshooting — Решение проблем

---

## 1. VPN не подключается вообще

### Проверка на VPS
```bash
# Статус xray
systemctl status xray

# Логи
journalctl -u xray -f

# Порт 443
ss -tlnp | grep ':443'

# Конфиг валиден?
xray run -test -config /usr/local/etc/xray/config.json
```

### Частые причины
| Причина | Решение |
|---------|---------|
| Порт 443 занят nginx/apache | `systemctl stop nginx apache2` или смените порт в конфиге |
| Файрвол блокирует 443 | `ufw allow 443/tcp` / `iptables -A INPUT -p tcp --dport 443 -j ACCEPT` |
| xray не установлен | `bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)"` |
| Неверный конфиг | `xray run -test -config /path/to/config.json` покажет ошибку |

---

## 2. Подключается, но нет интернета

### Проверки
```bash
# На клиенте: пинг до VPS
ping 93.113.171.19

# DNS через VPN
nslookup google.com 1.1.1.1

# Трассировка
traceroute 8.8.8.8
```

### Причины
- **Outbound не работает** — проверьте `freedom` outbound в конфиге
- **DNS не прописан** — включите `Remote DNS` в клиенте
- **IPv6 конфликт** — отключите IPv6 в клиенте / на VPS (`sysctl -w net.ipv6.conf.all.disable_ipv6=1`)

---

## 3. Работает, но блокируют через время (проблема "каждый день новый IP")

### Диагностика: что именно блокируют?
```bash
# С нового IP сразу тестируйте:
# 1. WireGuard рукопожатие (порт 51820 udp) — если блокируют мгновенно
# 2. Reality на 443 — если работает сутки, потом блок

# Тест: подключитесь, не используя VPN, к своему VPS на 443
openssl s_client -connect 93.113.171.19:443 -servername www.google.com
```

### Если блокируют Reality после суток:
1. **Домен в блок-листе** — запустите `./utils/rotate-dest.sh` смените на менее популярный
2. **Short ID детектируется** — сгенерируйте новые (переген конфига)
3. **Фингерпринт uTLS** — обновите xray до последней версии
4. **Провайдер учит IP** — попробуйте **Hysteria2** (UDP, QUIC, другой профиль)

---

## 4. Медленная скорость / высокий пинг

### Проверки
```bash
# MTU проблема (частая на WireGuard/Reality)
# На клиенте установите MTU 1280 или 1200

# BBR на VPS (ускоряет TCP)
sysctl net.ipv4.tcp_congestion_control
# Должно быть: bbr
# Если нет:
echo "net.ipv4.tcp_congestion_control=bbr" >> /etc/sysctl.conf
sysctl -p
```

### Оптимизации
- **MTU 1280** в настройках клиента (WireGuard/Reality)
- **BBR** на сервере (обязательно)
- **Ближний(dest) домен** — выбирайте домен с хорошим пингом до вашего VPS
- **Прямой перинг** — если VPS в NL, лучше `cdn.jsdelivr.net` или `cloudflare.com`

---

## 5. Ошибки в логах xray

| Ошибка | Причина | Решение |
|--------|---------|---------|
| `invalid uuid` | UUID не совпадает | Переген конфиг, обновите клиент |
| `invalid public key` | Public Key не совпадает | Тот же Private Key на сервере, Public в клиенте |
| `short id mismatch` | Short ID не совпадает | Используйте один из 4 из конфига |
| `tls: handshake failure` | SNI/дест недоступен | Проверьте `dest` домен, смените через `rotate-dest.sh` |
| `connection reset by peer` | DPI режет соединение | Смените dest, обновите xray, попробуйте Hysteria2 |

---

## 6. Проверка "чистоты" IP

```bash
# Проверка на черных списках
# https://www.spamhaus.org/query/ip/93.113.171.19
# https://mxtoolbox.com/SuperTool.aspx?action=blacklist%3a93.113.171.19
# https://2ip.ru/checker/

# Если IP в спам-листах — может мешать к некоторым сайтам
# Решение: попросить хостера сменить IP или взять новый VPS
```

---

## 7. Альтернативы, если Reality не работает

### Hysteria2 (UDP, QUIC, очень быстрый, хорошо обходит DPI)
```bash
# Установка
bash <(curl -fsSL https://get.hy2.sh/)

# Конфиг /etc/hysteria/config.yaml
# listen: :443
# tls: cert/key (самоподписанный или letsencrypt)
# auth: password
# masquerade: https://www.google.com
```

### TUIC (новый, на QUIC, похож на Hysteria2)
```bash
# https://github.com/EAimTY/tuic
```

### Shadowsocks 2022 (AEAD шифры, проще, но легче детектируется)
```bash
# В AmneziaVPN есть Shadowsocks 2022
# Метод: 2022-blake3-aes-256-gcm
```

### AmneziaWG → XRay (миграция)
Если хотите оставить AmneziaWG для части устройств:
```bash
# На VPS запустите оба:
# - xray на 443 (Reality) — основной
# - amneziawg на 51820 (udp) — резерв
# В клиенте переключайтесь
```

---

## 8. Мониторинг и авто-восстановление

### Простой watchdog (cron каждые 5 мин)
```bash
# /usr/local/bin/vpn-watchdog.sh
#!/bin/bash
if ! systemctl is-active --quiet xray; then
    systemctl restart xray
    logger "VPN Watchdog: xray restarted"
fi
```

```bash
chmod +x /usr/local/bin/vpn-watchdog.sh
echo "*/5 * * * * root /usr/local/bin/vpn-watchdog.sh" > /etc/cron.d/vpn-watchdog
```

### Уведомления в Telegram (опционально)
```bash
# В watchdog добавьте:
curl -s "https://api.telegram.org/bot<TOKEN>/sendMessage" \
  -d chat_id=<CHAT_ID> \
  -d text="⚠️ XRay перезапущен на VPS $(hostname)"
```

---

## 9. Чек-лист перед обращением за помощью

- [ ] `systemctl status xray` — active (running)?
- [ ] `ss -tlnp | grep :443` — xray слушает 443?
- [ ] `xray run -test -config /usr/local/etc/xray/config.json` — OK?
- [ ] Порт 443 открыт в файрволе (ufw/iptables/cloud firewall)?
- [ ] UUID / Public Key / Short ID / SNI **полностью совпадают** в клиенте и сервере?
- [ ] В клиенте включен **Remote DNS**?
- [ ] Пробовали сменить **dest домен** (`rotate-dest.sh`)?
- [ ] Обновлён xray до последней версии?
- [ ] Включён **BBR** на VPS?

---

## 10. Полезные ссылки

- [XRay документация](https://xtls.github.io/)
- [Reality-spec](https://github.com/XTLS/Reality-spec)
- [v2rayNG releases](https://github.com/2dust/v2rayNG/releases)
- [Shadowrocket](https://apps.apple.com/app/shadowrocket/id932747118)
- [Проверка TLS фингерпринта](https://tlsfingerprint.io/)
- [Проверка IP/DNS/WebRTC](https://browserleaks.com/)