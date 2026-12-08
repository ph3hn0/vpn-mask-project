# VPN Mask Project — Обход блокировок IP на VPS

## Проблема
- VPS в Нидерландах (IP: 93.113.171.19)
- AmneziaWG (WireGuard) блокируется ежедневно по IP
- Провайдер детектирует WireGuard по фингерпринту рукопожатия

## Решение: XRay VLESS + Reality
Маскировка VPN-трафика под легальный HTTPS-трафик к популярному домену (Google, Cloudflare, Bing, GitHub и др.).

### Почему Reality?
- ✅ Использует **реальный TLS сертификат** целевого домена (не самоподписанный)
- ✅ Выглядит как обычное HTTPS-соединение к `www.google.com` / `cloudflare.com` / etc.
- ✅ Никаких нестандартных портов — работает на 443
- ✅ Поддерживает все клиенты: v2rayNG, Shadowrocket, V2Box, NekoBox, sing-box
- ✅ Работает на **одном VPS** без дополнительных ресурсов

---

## Быстрый старт

### 1. Подготовка VPS
```bash
# На VPS (Ubuntu 22.04/24.04, Debian 12)
wget -O install.sh https://raw.githubusercontent.com/XTLS/Xray-install/main/install-release.sh
bash install.sh
```

### 2. Генерация конфигурации
```bash
cd vpn-mask-project
chmod +x generate-config.sh
./generate-config.sh
```

Скрипт:
- Сгенерирует UUID и ключи Reality
- Подберёт оптимальный декоративный домен (dest)
- Создаст `config.json` для XRay
- Выведет QR-код и ссылку для клиента

### 3. Запуск
```bash
# Скопируйте config.json в /usr/local/etc/xray/config.json
sudo cp config.json /usr/local/etc/xray/config.json
sudo systemctl restart xray
sudo systemctl enable xray
```

### 4. Проверка
```bash
# Логи
sudo journalctl -u xray -f

# Проверка порта
ss -tlnp | grep 443
```

---

## Структура проекта
```
vpn-mask-project/
├── README.md                 # Этот файл
├── generate-config.sh        # Генератор конфига (интерактивный)
├── config.json.template      # Шаблон конфигурации XRay
├── client-config.json        # Пример конфига для клиента (после генерации)
├── docker-compose.yml        # Альтернатива: запуск в Docker
├── utils/
│   ├── check-port.sh         # Проверка доступности 443
│   ├── test-tls.sh           # Тест TLS-маскировки
│   └── rotate-dest.sh        # Ротация декоративного домена (если заблокируют)
└── docs/
    ├── client-setup.md       # Настройка клиентов (Android/iOS/PC)
    └── troubleshooting.md    # Типичные проблемы
```

---

## Как это работает (под капотом)

```
Клиент (ваш телефон/ПК)                    VPS (Нидерланды)
      │                                        │
      ├── TLS ClientHello (SNI: www.google.com)  │
      │  ├─ Версия TLS 1.3                      │
      │  ├─ Поддерживаемые шифры                │
      │  ├─ Расширения: ALPN=h2, server_name    │
      │  └─ **Reality: уникальный fingerprint** │
      │                                        │
      ▼                                        ▼
┌─────────────────────────────────────────────────────────────┐
│  DPI провайдера видит:                                      │
│  "Обычное HTTPS-соединение к www.google.com:443"            │
│  - Валидный сертификат Google                                │
│  - Стандартный TLS 1.3 handshake                             │
│  - Никаких аномалий                                          │
└─────────────────────────────────────────────────────────────┘
      │                                        │
      │     XRay расшифровывает Reality        │
      │     → получает VLESS-пакет             │
      │     → форвардит в интернет             │
      ▼                                        ▼
```

---

## Рекомендуемые декоративные домены (dest)

| Домен | Плюсы | Минусы |
|-------|-------|--------|
| `www.google.com` | Максимальная популярность | Может быть в списке блокировок в РФ |
| `cloudflare.com` | Очень частый, CDN | - |
| `www.microsoft.com` | Корпоративный трафик | - |
| `github.com` | Разработчики, CI/CD | - |
| `www.bing.com` | Поисковик | - |
| `cdn.jsdelivr.net` | CDN, много поддоменов | - |

**Совет:** используйте домен, который **реально посещаете** или который популярен в вашей регионе. Скрипт `generate-config.sh` проверит доступность и задержку.

---

## Клиенты

| Платформа | Приложения |
|-----------|------------|
| Android | v2rayNG, NekoBox, SagerNet, Karing |
| iOS/macOS | Shadowrocket, Stash, FoXray, Potatso |
| Windows | v2rayN, NekoBox, V2Box |
| Linux | NekoBox, v2rayA, CLI |

Все поддерживают импорт по QR-коду или ссылке `vless://...`

---

## Если всё равно заблокируют

1. **Смените декоративный домен** (`dest` в конфиге) — запустите `./utils/rotate-dest.sh`
2. **Проверьте порт 443** — не занят ли другими сервисами (nginx, apache)
3. **Включите `sniffing`** в конфиге для лучшей маскировки HTTP-трафика
4. **Рассмотрите Hysteria2** — альтернатива на QUIC (UDP), если TCP блокируют агрессивно

---

## Безопасность

- **UUID** — ваш пароль, никому не показывайте
- **Private Key Reality** — критически секретен, храните только на сервере
- **Public Key Reality** — передается клиенту (в QR-коде/ссылке)
- Регулярно обновляйте XRay: `bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)"`

---

## Лицензия
MIT — используйте свободно.