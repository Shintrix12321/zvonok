<?php

declare(strict_types=1);

/**
 * Прокси «Звонка» для хостинга SprintHost (тариф с PHP).
 *
 * Приложение обращается так:
 *   http://shintrix8.xsph.ru/proxy.php/json/groups
 *   http://shintrix8.xsph.ru/proxy.php/site/schedule/group/504/2026-12-11
 *
 * Прокси переписывает путь в:
 *   http://www.ishnk.ru/2025/json/groups
 *   http://www.ishnk.ru/2025/site/schedule/group/504/2026-12-11
 *
 * Важно: запросы к сайту колледжа идут ТОЛЬКО по HTTP (порт 80).
 * На бесплатном тарифе SprintHost исходящий HTTPS недоступен, а сайт
 * колледжа и так работает по HTTP.
 *
 * Требования: PHP 7.4+ и либо расширение curl, либо allow_url_fopen.
 * Настройки можно переопределить через SetEnv в .htaccess:
 *   SetEnv UPSTREAM_PREFIX /2026
 *   SetEnv CACHE_TTL 30
 *   SetEnv RATE_LIMIT_PER_MIN 240
 */

@ini_set('display_errors', '0');

const DEFAULT_UPSTREAM_HOST = 'www.ishnk.ru';
const DEFAULT_UPSTREAM_PORT = 80;
const DEFAULT_UPSTREAM_PREFIX = '/2025';
const DEFAULT_CACHE_TTL = 15;
const DEFAULT_RATE_LIMIT = 240;
const CACHE_MAX_BYTES = 3 * 1024 * 1024;

function envInt(string $name, int $fallback): int
{
    $value = getenv($name);
    if ($value === false || $value === '') {
        return $fallback;
    }

    return (int) $value;
}

function envString(string $name, string $fallback): string
{
    $value = getenv($name);
    if ($value === false || $value === '') {
        return $fallback;
    }

    return $value;
}

function normalizePrefix(string $value): string
{
    $prefix = '/' . trim($value, '/');

    return $prefix === '/' ? '' : $prefix;
}

/**
 * Папка для кэша и счётчиков. Лежит в системном temp, поэтому не мешает
 * файлам сайта и не требует прав на запись в корень хостинга.
 */
function cacheDir(): ?string
{
    $dir = sys_get_temp_dir() . '/zvonok-proxy-' . substr(md5(__DIR__), 0, 8);
    if (!is_dir($dir) && !@mkdir($dir, 0700, true) && !is_dir($dir)) {
        return null;
    }

    return is_writable($dir) ? $dir : null;
}

function cors(): void
{
    header('Access-Control-Allow-Origin: *');
    header('Access-Control-Allow-Methods: GET, POST, HEAD, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, X-Requested-With, Accept');
    header('Access-Control-Expose-Headers: X-Proxy-Cache');
    header('Access-Control-Max-Age: 86400');
}

function sendJson(int $status, array $data): void
{
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    header('X-Proxy-Cache: BYPASS');
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
}

/**
 * Оставляет только разрешённые пути: /json/* и /site/*.
 * Если путь уже начинается с /2025, не добавляем префикс второй раз.
 */
function targetPath(string $path, string $prefix): ?string
{
    if ($prefix !== '' && ($path === $prefix || strpos($path, $prefix . '/') === 0)) {
        return $path;
    }
    if (strpos($path, '/json/') === 0 || strpos($path, '/site/') === 0) {
        return $prefix . $path;
    }

    return null;
}

function clientIp(): string
{
    // На обычном shared-хостинге REMOTE_ADDR — это IP посетителя.
    return (string) ($_SERVER['REMOTE_ADDR'] ?? 'unknown');
}

/**
 * Не больше N запросов в минуту с одного IP. Файл счётчика живёт в temp.
 */
function isRateLimited(string $ip, int $limit): bool
{
    if ($limit <= 0) {
        return false;
    }
    $dir = cacheDir();
    if ($dir === null) {
        return false;
    }
    $file = $dir . '/rl_' . md5($ip);
    $handle = @fopen($file, 'c+');
    if ($handle === false) {
        return false;
    }
    flock($handle, LOCK_EX);
    $raw = stream_get_contents($handle);
    $data = $raw !== false && $raw !== '' ? json_decode($raw, true) : null;
    $now = time();
    if (!is_array($data) || (int) ($data['reset'] ?? 0) <= $now) {
        $data = ['count' => 1, 'reset' => $now + 60];
    } else {
        $data['count'] = (int) $data['count'] + 1;
    }
    ftruncate($handle, 0);
    rewind($handle);
    fwrite($handle, (string) json_encode($data));
    flock($handle, LOCK_UN);
    fclose($handle);

    return (int) $data['count'] > $limit;
}

function cacheGet(string $key): ?array
{
    $dir = cacheDir();
    if ($dir === null) {
        return null;
    }
    $file = $dir . '/c_' . md5($key) . '.json';
    if (!is_file($file)) {
        return null;
    }
    $raw = @file_get_contents($file);
    if ($raw === false) {
        return null;
    }
    $data = json_decode($raw, true);
    if (!is_array($data)) {
        return null;
    }
    $ttl = envInt('CACHE_TTL', DEFAULT_CACHE_TTL);
    if ($ttl <= 0 || time() - (int) ($data['at'] ?? 0) > $ttl) {
        @unlink($file);
        return null;
    }

    return $data;
}

function cachePut(string $key, int $status, string $contentType, string $body): void
{
    if (envInt('CACHE_TTL', DEFAULT_CACHE_TTL) <= 0 || strlen($body) > CACHE_MAX_BYTES) {
        return;
    }
    $dir = cacheDir();
    if ($dir === null) {
        return;
    }
    $payload = [
        'at' => time(),
        'status' => $status,
        'type' => $contentType,
        'body' => base64_encode($body),
    ];
    @file_put_contents(
        $dir . '/c_' . md5($key) . '.json',
        json_encode($payload),
        LOCK_EX
    );
}

/**
 * Запрос к сайту колледжа по HTTP.
 * Возвращает [status, contentType, body] или null при сетевой ошибке.
 * Сначала curl, при его отсутствии — поток через allow_url_fopen.
 */
function requestUpstream(string $url, string $method, array $headers, string $body): ?array
{
    if (function_exists('curl_init')) {
        $handle = curl_init($url);
        $options = [
            CURLOPT_CUSTOMREQUEST => $method,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_HEADER => false,
            // Никаких редиректов: иначе сайт может увести на HTTPS,
            // который на бесплатном тарифе SprintHost не работает.
            CURLOPT_FOLLOWLOCATION => false,
            CURLOPT_CONNECTTIMEOUT => 10,
            CURLOPT_TIMEOUT => 20,
            CURLOPT_HTTP_VERSION => CURL_HTTP_VERSION_1_1,
            CURLOPT_HTTPHEADER => $headers,
        ];
        if ($method === 'POST') {
            $options[CURLOPT_POSTFIELDS] = $body;
        }
        if ($method === 'HEAD') {
            $options[CURLOPT_NOBODY] = true;
        }
        curl_setopt_array($handle, $options);
        $response = curl_exec($handle);
        if ($response === false) {
            curl_close($handle);
            return null;
        }
        $status = (int) curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
        $type = (string) curl_getinfo($handle, CURLINFO_CONTENT_TYPE);
        curl_close($handle);

        return [$status, $type, (string) $response];
    }

    $context = stream_context_create([
        'http' => [
            'method' => $method,
            'header' => implode("\r\n", $headers),
            'content' => $method === 'POST' ? $body : '',
            'timeout' => 20,
            'ignore_errors' => true,
            'follow_location' => 0,
            'protocol_version' => 1.1,
        ],
    ]);
    $response = @file_get_contents($url, false, $context);
    if ($response === false) {
        return null;
    }
    $status = 0;
    $type = '';
    foreach ($http_response_header ?? [] as $line) {
        if (preg_match('#^HTTP/\S+\s+(\d{3})#', $line, $match)) {
            $status = (int) $match[1];
        } elseif (stripos($line, 'Content-Type:') === 0) {
            $type = trim(substr($line, strlen('Content-Type:')));
        }
    }

    return [$status, $type, $response];
}

/**
 * Достаёт путь запроса и поддерживает три варианта:
 *   1. /proxy.php/json/... — как ходит приложение;
 *   2. /json/...           — если настроен .htaccess;
 *   3. ?route=/json/...    — ручная проверка.
 */
function requestPath(): string
{
    $route = isset($_GET['route']) ? (string) $_GET['route'] : '';
    if ($route !== '') {
        return '/' . ltrim($route, '/');
    }

    if (!empty($_SERVER['PATH_INFO'])) {
        return '/' . ltrim((string) $_SERVER['PATH_INFO'], '/');
    }

    $path = (string) parse_url((string) ($_SERVER['REQUEST_URI'] ?? '/'), PHP_URL_PATH);
    $script = (string) ($_SERVER['SCRIPT_NAME'] ?? '');

    // На Apache SCRIPT_NAME — это /proxy.php, а на встроенном сервере
    // с router-скриптом он может быть /proxy.php/json/... Поэтому срезаем
    // его только тогда, когда он действительно похож на имя PHP-файла.
    if ($script !== '' && substr($script, -4) === '.php' && strpos($path, $script) === 0) {
        $path = substr($path, strlen($script));
    }

    // Apache иногда не выставляет PATH_INFO, но REQUEST_URI содержит
    // /proxy.php/json/... — убираем имя скрипта вручную.
    if (strpos($path, '/proxy.php') === 0) {
        $path = substr($path, strlen('/proxy.php'));
    }

    return '/' . ltrim($path, '/');
}

// --------------------------------------------------------------------------

cors();

$method = strtoupper((string) ($_SERVER['REQUEST_METHOD'] ?? 'GET'));

if ($method === 'OPTIONS') {
    http_response_code(204);
    exit;
}

if (!in_array($method, ['GET', 'POST', 'HEAD'], true)) {
    sendJson(405, ['error' => 'method_not_allowed']);
    exit;
}

$path = requestPath();

$prefix = normalizePrefix(envString('UPSTREAM_PREFIX', DEFAULT_UPSTREAM_PREFIX));

if ($path === '/healthz' || $path === '/health') {
    sendJson(200, [
        'ok' => true,
        'upstream' => 'http://' . envString('UPSTREAM_HOST', DEFAULT_UPSTREAM_HOST)
            . ':' . envInt('UPSTREAM_PORT', DEFAULT_UPSTREAM_PORT) . $prefix,
        'cacheTtl' => envInt('CACHE_TTL', DEFAULT_CACHE_TTL),
        'php' => PHP_VERSION,
        'curl' => function_exists('curl_init'),
    ]);
    exit;
}

if ($path === '/' || $path === '') {
    sendJson(200, [
        'name' => 'zvonok-proxy',
        'usage' => 'GET/POST /proxy.php/json/* and /proxy.php/site/*',
        'health' => '/proxy.php/healthz',
        'upstream' => 'http://' . envString('UPSTREAM_HOST', DEFAULT_UPSTREAM_HOST)
            . ':' . envInt('UPSTREAM_PORT', DEFAULT_UPSTREAM_PORT) . $prefix,
    ]);
    exit;
}

if (strpos($path, '..') !== false || strpos($path, "\0") !== false) {
    sendJson(400, ['error' => 'bad_path']);
    exit;
}

$target = targetPath($path, $prefix);
if ($target === null) {
    sendJson(404, [
        'error' => 'not_allowed',
        'message' => 'Разрешены только /json/* и /site/*',
    ]);
    exit;
}

if (isRateLimited(clientIp(), envInt('RATE_LIMIT_PER_MIN', DEFAULT_RATE_LIMIT))) {
    sendJson(429, [
        'error' => 'too_many_requests',
        'message' => 'Слишком много запросов, попробуй через минуту',
    ]);
    exit;
}

$params = $_GET;
unset($params['route'], $params['path']);
$query = http_build_query($params);
$upstreamHost = envString('UPSTREAM_HOST', DEFAULT_UPSTREAM_HOST);
$upstreamPort = envInt('UPSTREAM_PORT', DEFAULT_UPSTREAM_PORT);
$url = 'http://' . $upstreamHost . ':' . $upstreamPort . $target
    . ($query !== '' ? '?' . $query : '');

$headers = ['Accept: ' . ($_SERVER['HTTP_ACCEPT'] ?? 'text/html')];
if (!empty($_SERVER['HTTP_X_REQUESTED_WITH'])) {
    $headers[] = 'X-Requested-With: ' . $_SERVER['HTTP_X_REQUESTED_WITH'];
}
if (!empty($_SERVER['CONTENT_TYPE'])) {
    $headers[] = 'Content-Type: ' . $_SERVER['CONTENT_TYPE'];
}
// Свой стабильный User-Agent: сервер сайта иногда режет «неизвестные»
// клиенты (Dart/http), а обычный браузерный пропускает.
$headers[] = 'User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
    . 'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36 '
    . 'ZvonokProxy/1.0';

$cacheKey = $method === 'GET' ? $target . ($query !== '' ? '?' . $query : '') : '';
if ($cacheKey !== '') {
    $cached = cacheGet($cacheKey);
    if ($cached !== null) {
        http_response_code((int) $cached['status']);
        header('Content-Type: ' . ($cached['type'] ?: 'text/html; charset=utf-8'));
        header('X-Proxy-Cache: HIT');
        echo base64_decode((string) $cached['body']);
        exit;
    }
}

$body = file_get_contents('php://input');
$result = requestUpstream($url, $method, $headers, is_string($body) ? $body : '');

if ($result === null) {
    sendJson(502, [
        'error' => 'upstream_unreachable',
        'message' => 'Сайт колледжа не отвечает',
        'upstream' => 'http://' . $upstreamHost . ':' . $upstreamPort . $prefix,
    ]);
    exit;
}

[$status, $contentType, $responseBody] = $result;

// Не даём заголовку ответа уехать в другую строку.
$contentType = str_replace(["\r", "\n"], '', $contentType);

// Если поток не смог разобрать строку статуса — считаем это ошибкой шлюза.
if ($status < 100) {
    $status = 502;
}

if ($cacheKey !== '' && $status === 200) {
    cachePut($cacheKey, $status, $contentType, $responseBody);
}

http_response_code($status);
header('Content-Type: ' . ($contentType !== '' ? $contentType : 'text/html; charset=utf-8'));
header('X-Proxy-Cache: MISS');

if ($method !== 'HEAD') {
    echo $responseBody;
}
