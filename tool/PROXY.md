# Прокси для сайта колледжа

Сайт `http://www.ishnk.ru` доступен не у всех провайдеров, а зарубежные
облачные прокси (Cloudflare Worker и подобные) не подходят — нужен именно
российский IP. Поэтому приложение ходит не напрямую, а через маленький
прокси на российском IP.

```
Flutter (Android / Web)
        │  HTTPS
        ▼
Прокси на российском IP  ──►  http://www.ishnk.ru/2025/...
        │
        └── CloudPub (бесплатно) или Nginx + Let's Encrypt
```

Прокси умеет только две вещи: `GET/POST /json/*` и `GET/POST /site/*`.
Хост сайта зашит в конфиг, поэтому это не открытый прокси в интернет.

> **Важно:** полностью бесплатного «облачного» хостинга с Node.js в России
> сейчас нет — все требуют карту или дают только пробный период.
> Зато есть **CloudPub** — российский бесплатный туннель (аналог ngrok).
> Прокси крутится на твоём ПК или старом телефоне, а наружу отдаётся
> обычный HTTPS-адрес. Это самый простой путь без платежей.

---

## Вариант 0. InfinityFree — уже используется

Прокси загружен в корень сайта `http://zvonok-ink.page.gd`:

1. Файл `tool/proxy.php` лежит в корне (рядом с `index.html`).
2. Проверка: `http://zvonok-ink.page.gd/proxy.php/healthz` — открывать
   в браузере, он должен вернуть `"ok": true`.
3. Расписание:
   `http://zvonok-ink.page.gd/proxy.php/site/schedule/group/504/2026-12-11`.

Адрес прописан в `lib/services/college_api.dart`, ничего в GitHub Actions
настраивать не нужно.

> **Ограничение InfinityFree.** У бесплатного тарифа включена защита от
> ботов: первый заход с нового клиента отдаёт HTML-страницу с `aes.js`
> и ставит cookie `__test` на 6 часов. Браузер её решает сам, а мобильное
> приложение — нет, поэтому приложение вместо JSON получит эту страницу.
> Для приложения нужен хостинг без такой защиты либо туннель (вариант 1).

---

## Вариант 1. CloudPub — бесплатно, российский сервис

Понадобится любое устройство с российским интернетом, которое может быть
включено: домашний ПК, ноутбук, мини-ПК, Raspberry Pi или старый Android.

### 1. Запусти прокси

Установи [Node.js 18+](https://nodejs.org/) и в папке проекта выполни:

```bash
node tool/proxy_server.js
```

Проверь в соседнем терминале:

```bash
curl http://127.0.0.1:8787/healthz
```

Должен вернуться JSON с `"ok": true`.

### 2. Опубликуй порт через CloudPub

1. Зарегистрируйся на [cloudpub.ru](https://cloudpub.ru) — тариф
   «Бесплатный навсегда».
2. Скачай клиент: приложение с графическим интерфейсом или утилиту `clo`
   (Windows, Linux, macOS, Android).
3. Авторизуйся:

   ```bash
   clo login
   ```

   Либо возьми токен в личном кабинете и выполни `clo set token <токен>`.

4. Опубликуй локальный порт 8787:

   ```bash
   clo publish --name zvonok http 8787
   ```

   В ответе будет ссылка вида:

   ```
   Сервис опубликован: http://localhost:8787 -> https://wildly-suitable-fish.cloudpub.ru
   ```

   Вот этот `https://...cloudpub.ru` и есть адрес прокси.

5. Проверь снаружи:

   ```bash
   curl https://wildly-suitable-fish.cloudpub.ru/healthz
   curl -X POST https://wildly-suitable-fish.cloudpub.ru/json/groups
   ```

### 3. Чтобы работало 24/7

- **Windows/Linux:** `clo service install` и `clo service start` — клиент
  будет запускаться при загрузке системы. В Windows консоль нужна
  от администратора.
- **Старый Android:** установи Termux, Node.js и `clo` (arm64), запусти
  `node tool/proxy_server.js` и `clo publish http 8787`. Телефон держи
  на зарядке и с отключённым сном.
- Если устройство выключится, приложение покажет ошибку прокси. Это
  нормально: сайт колледжа останется недоступен, пока прокси снова не
  поднимется.

> Бесплатный тариф CloudPub имеет ограничения по трафику и скорости.
> Для расписания этого хватает с запасом, но актуальные лимиты смотри
> в личном кабинете.

---

## Вариант 2. PHP-хостинг (пробный период или свой домен)

Подходит любой российский хостинг с PHP 7.4+: бесплатный пробный период,
промо-тариф или самый дешёвый shared-хостинг. Node.js не нужен. Если на
хостинге есть cURL — используется он, если нет — обычный `allow_url_fopen`.

1. Залей в корень сайта два файла из папки `tool/`:
   - `proxy.php`
   - `.htaccess` (только для Apache; на Nginx настрой rewrite вручную)
2. Открой `https://твой-домен/healthz` — должен быть JSON с `"ok": true`.
3. Проверь расписание:

   ```bash
   curl -X POST https://твой-домен/json/groups
   curl -I https://твой-домен/site/schedule/group/549/2026-12-07
   ```

Если хостинг отдаёт 404, значит `.htaccess` не применился — включи
`mod_rewrite` в панели. Как запасной вариант `proxy.php` понимает и
путь с именем файла: укажи в приложении адрес
`https://твой-домен/proxy.php` (он сам разберёт `/json/...` и `/site/...`).
Проверить можно так: `https://твой-домен/proxy.php/healthz`.

Настройки задаются через `SetEnv` в `.htaccess`:

```apache
SetEnv UPSTREAM_PREFIX /2026
SetEnv CACHE_TTL 30
SetEnv RATE_LIMIT_PER_MIN 240
```

Если хостинг работает через PHP-FPM и `SetEnv` не подхватывается, просто
поменяй значение `DEFAULT_UPSTREAM_PREFIX` в начале `proxy.php`.

Кэш и лимиты хранятся в системной временной папке, файлы сайта не трогаются.
Если бесплатный хостинг блокирует исходящие запросы на порт 80, прокси
не заработает — это ограничение хостинга, а не кода.

---

## Вариант 3. Российский VPS (платно, но стабильно)

Подойдёт самый дешёвый VPS с Ubuntu 22.04/24.04. Порядок:

```bash
sudo apt update
sudo apt install -y nodejs nginx certbot python3-certbot-nginx
```

Создай сервис `/etc/systemd/system/zvonok-proxy.service`:

```ini
[Unit]
Description=Zvonok college schedule proxy
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=www-data
WorkingDirectory=/opt/zvonok
Environment=HOST=127.0.0.1
Environment=PORT=8787
Environment=UPSTREAM_HOST=www.ishnk.ru
Environment=UPSTREAM_PORT=80
Environment=UPSTREAM_PREFIX=/2025
Environment=CACHE_TTL_MS=15000
Environment=RATE_LIMIT_PER_MIN=240
ExecStart=/usr/bin/node /opt/zvonok/tool/proxy_server.js
Restart=always
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now zvonok-proxy
```

Nginx (`/etc/nginx/sites-available/zvonok-proxy`):

```nginx
server {
    listen 80;
    server_name proxy.example.ru;

    location / {
        proxy_pass http://127.0.0.1:8787;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_connect_timeout 10s;
        proxy_read_timeout 30s;
    }
}
```

```bash
sudo ln -s /etc/nginx/sites-available/zvonok-proxy /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx -d proxy.example.ru
```

---

## Подключение к приложению

Сейчас в `lib/services/college_api.dart` зашит адрес InfinityFree:

```dart
static const String _webProxy = 'http://zvonok-ink.page.gd/proxy.php';
```

После загрузки `proxy.php` на хостинг проверь в браузере:

```text
http://zvonok-ink.page.gd/proxy.php/healthz
```

Должен вернуться JSON с `"ok": true`. Если меняешь домен или включаешь SSL,
поправь эту строку в `college_api.dart` (для SSL замени `http://` на
`https://`).

**Почему без переменной GitHub Actions:** адрес нужен один и тот же для
APK и веб-сборки, поэтому он прописан в коде. Workflow не передают
`ZVONOK_PROXY`.

**Важно про веб-версию:** GitHub Pages открывается по HTTPS, а бесплатный
хостинг — по HTTP. Браузер заблокирует такие запросы как mixed content.
APK на Android работает (в манифесте разрешён cleartext). Для веб-версии
нужен SSL или HTTPS-туннель (CloudPub).

**Локальная проверка Node-прокси:**

```bash
node tool/proxy_server.js
flutter run -d chrome --dart-define=ZVONOK_PROXY=http://127.0.0.1:8787
```

---

## Настройки Node-прокси

| Переменная | По умолчанию | Что делает |
|---|---|---|
| `PORT` | `8787` | порт Node.js |
| `HOST` | `0.0.0.0` | адрес прослушивания (для VPS поставь `127.0.0.1`) |
| `UPSTREAM_HOST` | `www.ishnk.ru` | сайт колледжа |
| `UPSTREAM_PORT` | `80` | порт сайта |
| `UPSTREAM_PREFIX` | `/2025` | префикс путей; при смене учебного года поменяй на `/2026` |
| `CACHE_TTL_MS` | `15000` | кэш GET-ответов, снижает нагрузку на сайт |
| `RATE_LIMIT_PER_MIN` | `240` | лимит запросов с одного IP |
| `LOG_REQUESTS` | выкл. | `1` — писать каждый запрос в stdout |

Кэш общий для всех пользователей: если 20 человек откроют приложение, сайт
колледжа получит не 120 запросов в минуту, а примерно 6–12.

## Если что-то не работает

| Симптом | Причина |
|---|---|
| `502 upstream_unreachable` | устройство с прокси не видит `www.ishnk.ru`; проверь `curl -I http://www.ishnk.ru/2025/site/` |
| `404 not_allowed` | запрос не на `/json/*` и не на `/site/*` |
| `429 too_many_requests` | сработал лимит; увеличь `RATE_LIMIT_PER_MIN` |
| HTTPS-ошибка в приложении | CloudPub-туннель не запущен или домен смотрит не на тот IP |
| Пустое расписание после смены года | поменяй `UPSTREAM_PREFIX` на `/2026` и перезапусти прокси |
| CloudPub: бесконечное подключение в Termux | `echo "nameserver 8.8.8.8" > /etc/resolv.conf` |

## Безопасность

- Прокси ходит только на один зашитый хост — SSRF через путь невозможен.
- Наружу открыт только HTTPS-туннель или Nginx (`80/443`); Node.js на VPS
  слушает `127.0.0.1`.
- CORS открыт (`*`): расписание и так публичное. Если начнут злоупотреблять,
  добавь лимиты в Nginx или уменьши `RATE_LIMIT_PER_MIN`.
- Никаких токенов и персональных данных прокси не хранит.
- CloudPub: не публикуй другие порты и не отключай авторизацию в личном
  кабинете без необходимости.
