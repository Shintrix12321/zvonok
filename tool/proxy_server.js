'use strict';

/**
 * Прокси «Звонка» для размещения на российском IP.
 *
 * Зачем: сайт колледжа http://www.ishnk.ru доступен не у всех провайдеров,
 * а зарубежные облачные прокси (Cloudflare Worker и подобные) не помогают:
 * нужен именно российский IP. Этот сервер стоит на российском IP, ходит
 * к сайту по HTTP и отдаёт приложению HTTPS.
 *
 * Где запускать (бесплатно):
 *   - дома на ПК/ноутбуке/старом Android (Termux) и опубликовать порт
 *     через CloudPub: `clo publish http 8787` — получится HTTPS-адрес;
 *   - либо на российском VPS с Nginx и Let's Encrypt.
 * Подробно — в tool/PROXY.md.
 *
 * Запуск:
 *   node tool/proxy_server.js
 *   PORT=8787 UPSTREAM_PREFIX=/2025 node tool/proxy_server.js
 *
 * Переменные окружения:
 *   PORT                 — порт (по умолчанию 8787)
 *   HOST                 — адрес прослушивания (по умолчанию 0.0.0.0)
 *   UPSTREAM_HOST        — сайт колледжа (по умолчанию www.ishnk.ru)
 *   UPSTREAM_PORT        — порт сайта (по умолчанию 80)
 *   UPSTREAM_PREFIX      — префикс путей на сайте (по умолчанию /2025)
 *   UPSTREAM_TIMEOUT_MS  — таймаут запроса к сайту (20 000)
 *   CACHE_TTL_MS         — кэш GET-ответов в мс (15 000, 0 — выключить)
 *   CACHE_MAX_BYTES      — максимальный размер кэшируемого ответа (3 МБ)
 *   RATE_LIMIT_PER_MIN   — лимит запросов с одного IP в минуту (240)
 *   LOG_REQUESTS         — 1, чтобы писать каждый запрос в stdout
 *
 * Проверка:
 *   curl http://127.0.0.1:8787/healthz
 *   curl http://127.0.0.1:8787/json/groups -X POST
 *
 * Подробная инструкция по хостингу и HTTPS — в tool/PROXY.md.
 */

const http = require('http');
const { URL } = require('url');

function normalizePrefix(value) {
  const prefix = `/${String(value || '').replace(/^\/+|\/+$/g, '')}`;
  return prefix === '/' ? '' : prefix;
}

const config = {
  port: Number(process.env.PORT || 8787),
  host: process.env.HOST || '0.0.0.0',
  upstreamHost: process.env.UPSTREAM_HOST || 'www.ishnk.ru',
  upstreamPort: Number(process.env.UPSTREAM_PORT || 80),
  upstreamPrefix: normalizePrefix(process.env.UPSTREAM_PREFIX || '/2025'),
  timeoutMs: Number(process.env.UPSTREAM_TIMEOUT_MS || 20000),
  cacheTtlMs: Number(process.env.CACHE_TTL_MS || 15000),
  cacheMaxBytes: Number(process.env.CACHE_MAX_BYTES || 3 * 1024 * 1024),
  cacheMaxEntries: Number(process.env.CACHE_MAX_ENTRIES || 300),
  rateLimitPerMin: Number(process.env.RATE_LIMIT_PER_MIN || 240),
  logRequests: /^(1|true|yes)$/i.test(process.env.LOG_REQUESTS || ''),
};

const HOP_BY_HOP = new Set([
  'connection',
  'keep-alive',
  'proxy-authenticate',
  'proxy-authorization',
  'te',
  'trailer',
  'transfer-encoding',
  'upgrade',
]);

const cache = new Map();
const buckets = new Map();

function corsHeaders() {
  return {
    'access-control-allow-origin': '*',
    'access-control-allow-methods': 'GET, POST, HEAD, OPTIONS',
    'access-control-allow-headers': 'Content-Type, X-Requested-With, Accept',
    'access-control-max-age': '86400',
  };
}

function sendJson(res, status, data) {
  if (res.headersSent) {
    res.end();
    return;
  }
  res.writeHead(status, {
    ...corsHeaders(),
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  });
  res.end(JSON.stringify(data));
}

function sanitizeHeaders(headers) {
  const result = {};
  for (const [key, value] of Object.entries(headers)) {
    if (!HOP_BY_HOP.has(key.toLowerCase())) result[key] = value;
  }
  return result;
}

/**
 * Приводит путь приложения к пути на сайте колледжа:
 *   /json/groups                         -> /2025/json/groups
 *   /site/schedule/group/549/2026-12-07  -> /2025/site/schedule/group/549/...
 *   /2025/json/groups                    -> /2025/json/groups
 */
function targetPathFor(pathname) {
  if (config.upstreamPrefix && pathname.startsWith(`${config.upstreamPrefix}/`)) {
    return pathname;
  }
  if (pathname.startsWith('/json/') || pathname.startsWith('/site/')) {
    return `${config.upstreamPrefix}${pathname}`;
  }
  return null;
}

function clientIp(req) {
  const forwarded = req.headers['x-forwarded-for'];
  if (typeof forwarded === 'string' && forwarded.length > 0) {
    return forwarded.split(',')[0].trim();
  }
  return req.socket.remoteAddress || 'unknown';
}

function isRateLimited(ip) {
  if (!config.rateLimitPerMin || config.rateLimitPerMin <= 0) return false;
  const now = Date.now();
  const bucket = buckets.get(ip);
  if (!bucket || now >= bucket.resetAt) {
    buckets.set(ip, { count: 1, resetAt: now + 60000 });
    return false;
  }
  bucket.count += 1;
  return bucket.count > config.rateLimitPerMin;
}

function remember(key, entry) {
  if (config.cacheTtlMs <= 0) return;
  if (cache.size >= config.cacheMaxEntries) {
    const oldest = cache.keys().next().value;
    if (oldest !== undefined) cache.delete(oldest);
  }
  cache.set(key, entry);
}

function handleProxy(req, res, targetPath, search) {
  const cacheKey = req.method === 'GET' ? `${targetPath}${search}` : null;

  if (cacheKey) {
    const hit = cache.get(cacheKey);
    if (hit && Date.now() - hit.at <= config.cacheTtlMs) {
      res.writeHead(hit.status, {
        ...hit.headers,
        ...corsHeaders(),
        'x-proxy-cache': 'HIT',
        'content-length': hit.body.length,
      });
      res.end(hit.body);
      return;
    }
    if (hit) cache.delete(cacheKey);
  }

  const headers = { ...req.headers, host: config.upstreamHost };
  delete headers.connection;
  const ip = clientIp(req);
  const forwarded = headers['x-forwarded-for'];
  headers['x-forwarded-for'] = forwarded ? `${forwarded}, ${ip}` : ip;

  const upstreamReq = http.request(
    {
      hostname: config.upstreamHost,
      port: config.upstreamPort,
      path: `${targetPath}${search}`,
      method: req.method,
      headers,
    },
    (upstreamRes) => {
      const status = upstreamRes.statusCode || 502;
      const responseHeaders = sanitizeHeaders(upstreamRes.headers);
      responseHeaders['access-control-allow-origin'] = '*';
      responseHeaders['x-proxy-cache'] = 'MISS';

      res.writeHead(status, responseHeaders);

      if (!cacheKey || status !== 200) {
        upstreamRes.pipe(res);
        return;
      }

      const chunks = [];
      let size = 0;
      let tooBig = false;

      upstreamRes.on('data', (chunk) => {
        if (tooBig) return;
        size += chunk.length;
        if (size > config.cacheMaxBytes) {
          tooBig = true;
          chunks.length = 0;
          return;
        }
        chunks.push(chunk);
      });

      upstreamRes.on('end', () => {
        if (tooBig || chunks.length === 0) return;
        remember(cacheKey, {
          at: Date.now(),
          status,
          headers: responseHeaders,
          body: Buffer.concat(chunks),
        });
      });

      // Отдаём ответ сразу, параллельно складывая копию в кэш.
      upstreamRes.pipe(res);
    },
  );

  upstreamReq.setTimeout(config.timeoutMs, () => {
    upstreamReq.destroy(new Error('upstream timeout'));
  });

  upstreamReq.on('error', (error) => {
    if (res.headersSent) {
      res.destroy();
      return;
    }
    sendJson(res, 502, {
      error: 'upstream_unreachable',
      message: error.message,
      upstream: `http://${config.upstreamHost}:${config.upstreamPort}`,
    });
  });

  req.on('aborted', () => upstreamReq.destroy());
  req.pipe(upstreamReq);
}

const server = http.createServer((req, res) => {
  const startedAt = Date.now();
  const method = req.method || 'GET';

  let parsed;
  try {
    parsed = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  } catch (error) {
    sendJson(res, 400, { error: 'bad_request', message: error.message });
    return;
  }

  const pathname = parsed.pathname;

  if (config.logRequests) {
    res.on('finish', () => {
      const ms = Date.now() - startedAt;
      console.log(`${method} ${pathname}${parsed.search} -> ${res.statusCode} ${ms}ms`);
    });
  }

  if (method === 'OPTIONS') {
    res.writeHead(204, corsHeaders());
    res.end();
    return;
  }

  if (pathname === '/healthz' || pathname === '/health') {
    sendJson(res, 200, {
      ok: true,
      upstream: `http://${config.upstreamHost}:${config.upstreamPort}${config.upstreamPrefix}`,
      cacheEntries: cache.size,
      uptimeSeconds: Math.round(process.uptime()),
    });
    return;
  }

  if (pathname === '/') {
    sendJson(res, 200, {
      name: 'zvonok-proxy',
      usage: 'GET/POST /json/* and /site/*',
      health: '/healthz',
      upstream: `http://${config.upstreamHost}:${config.upstreamPort}${config.upstreamPrefix}`,
    });
    return;
  }

  let decoded;
  try {
    decoded = decodeURIComponent(pathname);
  } catch (error) {
    sendJson(res, 400, { error: 'bad_path' });
    return;
  }
  if (decoded.includes('..') || decoded.includes('\0')) {
    sendJson(res, 400, { error: 'bad_path' });
    return;
  }

  const targetPath = targetPathFor(pathname);
  if (!targetPath) {
    sendJson(res, 404, {
      error: 'not_allowed',
      message: 'Разрешены только /json/* и /site/*',
    });
    return;
  }

  if (!['GET', 'POST', 'HEAD'].includes(method)) {
    sendJson(res, 405, { error: 'method_not_allowed' });
    return;
  }

  const ip = clientIp(req);
  if (isRateLimited(ip)) {
    sendJson(res, 429, {
      error: 'too_many_requests',
      message: `Не больше ${config.rateLimitPerMin} запросов в минуту`,
    });
    return;
  }

  handleProxy(req, res, targetPath, parsed.search);
});

setInterval(() => {
  const now = Date.now();
  for (const [ip, bucket] of buckets) {
    if (now >= bucket.resetAt) buckets.delete(ip);
  }
  for (const [key, entry] of cache) {
    if (now - entry.at > Math.max(config.cacheTtlMs * 4, 60000)) cache.delete(key);
  }
}, 60000).unref();

server.keepAliveTimeout = 65000;
server.headersTimeout = 70000;

server.listen(config.port, config.host, () => {
  console.log(`Звонок-прокси слушает http://${config.host}:${config.port}`);
  console.log(
    `Источник: http://${config.upstreamHost}:${config.upstreamPort}${config.upstreamPrefix}`,
  );
  console.log(`Кэш GET: ${config.cacheTtlMs} мс, лимит: ${config.rateLimitPerMin}/мин на IP`);
  console.log('Проверка: curl http://127.0.0.1:' + config.port + '/healthz');
});

let shuttingDown = false;
function shutdown(signal) {
  if (shuttingDown) return;
  shuttingDown = true;
  console.log(`\n${signal}: останавливаю прокси…`);
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(0), 5000).unref();
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
