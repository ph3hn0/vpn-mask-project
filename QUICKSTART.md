# Quick Start — Развертывание за 5 минут

## Вариант 1: Автоматический (рекомендую)

На VPS (Ubuntu 22.04/24.04, Debian 12) от **root**:

```bash
# Одной командой (замените на реальный URL когда выложите на GitHub):
curl -fsSL https://raw.githubusercontent.com/ph3hn0/vpn-mask-project/main/deploy.sh | bash

# Или скачайте и запустите:
wget https://raw.githubusercontent.com/ph3hn0/vpn-mask-project/main/deploy.sh
chmod +x deploy.sh
./deploy.sh
```

Скрипт сам:
1. Установит XRay + зависимости
2. Включит BBR (ускорение TCP)
3. Настроит файрвол (UFW: 22, 443)
4. Сгенерирует Reality конфиг (dest: www.google.com)
5. Запустит XRay и добавит в автозагрузку
6. Выведет **ссылку** и **QR-код** для клиента

---

## Вариант 2: Ручной (если хотите контролировать каждый шаг)

```bash
# 1. На VPS
git clone https://github.com/<YOUR_REPO>/vpn-mask-project.git
cd vpn-mask-project

# 2. Генерация конфига (интерактивно выберете dest домен)
chmod +x generate-config.sh
./generate-config.sh

# 3. Установка XRay (если не стоит)
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)"

# 4. Применение конфига
sudo cp config.json /usr/local/etc/xray/config.json
sudo systemctl restart xray
sudo systemctl enable xray

# 5. Проверка
sudo journalctl -u xray -f
```

---

## После развертывания

### Импорт в клиент
- **Android**: v2rayNG / NekoBox — `+` → `Import from clipboard` / `Scan QR Code`
- **iOS/macOS**: Shadowrocket / Stash / FoXray — `+` → `Scan QR Code`
- **Windows**: v2rayN / NekoBox — `Сервер` → `Импортировать из буфера обмена`
- **Linux**: NekoBox / v2rayA / CLI

### Проверка работы
1. Откройте `https://2ip.ru` — должен быть IP **93.113.171.19** (Нидерланды)
2. `https://dnsleaktest.com` — DNS не вашего провайдера
3. `https://browserleaks.com/webrtc` — нет утечки реального IP

---

## Если заблокируют (через неделю/месяц)

```bash
# На VPS одной командой смените маскировочный домен:
wget -O rotate.sh https://raw.githubusercontent.com/<YOUR_REPO>/main/utils/rotate-dest.sh
chmod +x rotate.sh
sudo ./rotate.sh
# Выберите другой домен из списка (cloudflare.com, github.com, microsoft.com и т.д.)
# Клиент: обновите SNI на новый домен (Short ID и Public Key те же)
```

---

## Файлы проекта (что за что)

| Файл | Назначение |
|------|------------|
| `deploy.sh` | Полная автоматическая установка на чистый VPS |
| `generate-config.sh` | Интерактивный генератор конфига (UUID, ключи, dest) |
| `config.json.template` | Шаблон конфигурации XRay |
| `docker-compose.yml` | Альтернатива: запуск в Docker |
| `utils/check-port.sh` | Проверка доступности 443 и TLS |
| `utils/test-tls.sh` | Анализ TLS-фингерпринта (как видит DPI) |
| `utils/rotate-dest.sh` | Смена маскировочного домена без перегенерации ключей |
| `docs/client-setup.md` | Настройка всех популярных клиентов |
| `docs/troubleshooting.md` | Решение всех типичных проблем |

---

## Архитектура решения

```
┌─────────────────────────────────────────────────────────────────┐
│                    ВАШ ТЕЛЕФОН / ПК                             │
│  v2rayNG / Shadowrocket / NekoBox (VLESS + Reality)            │
└──────────────────────────┬──────────────────────────────────────┘
                           │ TLS 1.3 (uTLS Chrome fingerprint)
                           │ SNI: www.google.com
                           │ Public Key + Short ID
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│  DPI ПРОВАЙДЕРА ВИДИТ:                                          │
│  "HTTPS к www.google.com:443"                                   │
│  - Валидный сертификат Google (через Reality)                  │
│  - Стандартный ClientHello Chrome 120+                         │
│  - Никаких признаков VPN                                        │
└──────────────────────────┬──────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│  VPS НИДЕРЛАНДЫ (93.113.171.19)                                  │
│  XRay: Reality inbound на :443                                 │
│  - Расшифровывает Reality → VLESS                              │
│  - Форвардит трафик в интернет (freedom outbound)              │
└─────────────────────────────────────────────────────────────────┘
```

---

## Почему это работает лучше AmneziaWG?

| Характеристика | AmneziaWG (WireGuard) | XRay VLESS + Reality |
|----------------|----------------------|---------------------|
| **Фингерпринт** | Яркий, уникальный рукопожатие | Имитирует Chrome HTTPS |
| **Порт** | 51820/udp (нестандартный) | 443/tcp (стандартный HTTPS) |
| **TLS** | Нет (свой протокол) | Настоящий TLS 1.3 от Google |
| **Сертификат** | Самоподписанный / нет | Валидный Google/Cloudflare |
| **DPI обход** | ❌ Блокируют за минуты | ✅ Работает месяцами |
| **Смена IP помогает** | ❌ Протокол сразу виден | ✅ Да, если не детектируют SNI |

---

## Контакты / Поддержка

- Проблемы: создайте Issue в репозитории
- Логи для диагностики: `journalctl -u xray -f`
- Проверка порта: `./utils/check-port.sh 93.113.171.19 www.google.com`

---

**Готово!** 🎉 Ваш VPN теперь маскируется под обычный HTTPS-трафик к Google. Провайдер видит просто "пользователь заходит на google.com".