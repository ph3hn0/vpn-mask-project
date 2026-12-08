# Настройка клиентов для XRay VLESS + Reality

После генерации конфига (`./generate-config.sh`) у вас есть:
- **Ссылка** `vless://...` — для импорта
- **QR-код** — для сканирования камерой телефона
- **client-config.json** — параметры вручную

---

## Android

### v2rayNG (рекомендую)
1. Установите с [GitHub](https://github.com/2dust/v2rayNG/releases) или Google Play
2. `+` → `Import from clipboard` (если скопировали ссылку) или `Scan QR Code`
3. Включите переключатель сверху

### NekoBox for Android
1. [GitHub](https://github.com/MatsuriDayo/NekoBoxForAndroid/releases)
2. `+` → `Import from clipboard` / `Scan QR Code`
3. Профиль → `Enable`

### SagerNet
1. [GitHub](https://github.com/SagerNet/SagerNet/releases)
2. `+` → `Import from URI` / `Scan QR Code`

---

## iOS / macOS

### Shadowrocket (платный, лучший)
1. App Store → Shadowrocket
2. `+` → `Scan QR Code` или `Import from Clipboard`
3. Включите VPN переключатель

### Stash (платный, современный)
1. App Store → Stash
2. `+` → `Scan QR Code` / `Import from Clipboard`

### FoXray (бесплатный)
1. [GitHub](https://github.com/FoXray/FoXray-iOS/releases) / TestFlight
2. `+` → `Import from Clipboard`

### Potatso Lite (бесплатный)
1. App Store → Potatso Lite
2. `+` → `Scan QR Code`

---

## Windows

### v2rayN
1. [GitHub](https://github.com/2dust/v2rayN/releases) → `v2rayN-With-Core-SelfContained.7z`
2. Распакуйте, запустите `v2rayN.exe`
3. Сервер → `Добавить` → `Импортировать из буфера обмена` / `Сканировать QR`
4. Правый клик на сервере → `Установить как активный` → `System Proxy` → `On`

### NekoBox for Windows
1. [GitHub](https://github.com/MatsuriDayo/NekoBoxForWindows/releases)
2. `+` → `Import from Clipboard` / `Scan QR Code`

### V2Box
1. Microsoft Store или [GitHub](https://github.com/V2Box/V2Box-Windows/releases)

---

## Linux

### NekoBox (GUI)
```bash
# AppImage с GitHub
chmod +x NekoBox-*.AppImage
./NekoBox-*.AppImage
```

### v2rayA (Web UI)
```bash
docker run -d --name v2raya --restart=always \
  -p 2017:2017 -v /etc/v2raya:/etc/v2raya \
  mzz2017/v2raya
# Откройте http://localhost:2017
```

### CLI (xray напрямую)
```bash
# Сохраните конфиг как client.json
xray run -config client.json
# Настройте прокси в системе: 127.0.0.1:1080 (socks) / 127.0.0.1:1081 (http)
```

---

## Ручной ввод параметров (если нет QR/ссылки)

Из `client-config.json`:

| Параметр | Значение |
|----------|----------|
| **Address** | IP вашего VPS (93.113.171.19) |
| **Port** | 443 |
| **User ID (UUID)** | из `uuid` |
| **Security** | `reality` |
| **Network** | `tcp` |
| **Flow** | `xtls-rprx-vision` |
| **SNI** | из `dest_domain` (например, `www.google.com`) |
| **Public Key** | из `public_key` |
| **Short ID** | из `short_id` (первый) |
| **Fingerprint** | `chrome` |
| **ALPN** | `h2, http/1.1` (обычно авто) |

---

## Проверка работы

1. **IP-тест**: зайдите на `https://2ip.ru` или `https://whoer.net` — должен показать IP Нидерландов (93.113.171.19)
2. **DNS Leak Test**: `https://dnsleaktest.com` — DNS должны быть не вашего провайдера
3. **WebRTC Leak**: `https://browserleaks.com/webrtc` — не должен видеть ваш реальный IP

---

## Типичные ошибки

| Ошибка | Решение |
|--------|---------|
| `connection refused` | Порт 443 закрыт на VPS (файрвол, не запущен xray) |
| `protocol mismatch` | Несовпадение UUID / Public Key / Short ID |
| `tls handshake failed` | Неверный SNI или домен недоступен |
| `dns resolution failed` | Проверьте DNS в клиенте (включите `Remote DNS`) |
| работает медленно | Попробуйте другой `dest` домен, проверьте MTU |

---

## Советы

- **Всегда используйте Remote DNS** в клиенте (DNS через VPN)
- **Отключите IPv6** в настройках клиента, если есть проблемы
- **Flow `xtls-rprx-vision`** — обязателен для Reality, не меняйте
- **Fingerprint `chrome`** — лучше не менять, это лучшая маскировка